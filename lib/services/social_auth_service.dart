import 'dart:io' show Platform;
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

enum SocialProvider { google, apple, facebook }

class SocialSignInResult {
  const SocialSignInResult({this.credential, this.cancelled = false});

  final UserCredential? credential;
  final bool cancelled;
}

class SocialAuthService {
  SocialAuthService({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  static Future<void>? _googleInitialization;
  static AuthCredential? _pendingLink;
  static String? _pendingEmail;

  static bool rememberLinkFromCollision(FirebaseAuthException error) {
    if (error.code != 'account-exists-with-different-credential' ||
        error.credential == null ||
        (error.email ?? '').trim().isEmpty) {
      return false;
    }
    _pendingLink = error.credential;
    _pendingEmail = error.email!.trim().toLowerCase();
    return true;
  }

  static bool rememberVerifiedProviderForLink({
    required AuthCredential? credential,
    required String? email,
  }) {
    if (credential == null || (email ?? '').trim().isEmpty) return false;
    _pendingLink = credential;
    _pendingEmail = email!.trim().toLowerCase();
    return true;
  }

  static Future<bool> linkAfterVerifiedPasswordSignIn(User user) async {
    final credential = _pendingLink;
    if (credential == null) {
      return false;
    }
    if (!matchesVerifiedEmail(
      userEmail: user.email,
      verified: user.emailVerified,
      pendingEmail: _pendingEmail,
    )) {
      _pendingLink = null;
      _pendingEmail = null;
      return false;
    }
    try {
      await user.linkWithCredential(credential);
      return true;
    } finally {
      _pendingLink = null;
      _pendingEmail = null;
    }
  }

  static bool matchesVerifiedEmail({
    required String? userEmail,
    required bool verified,
    required String? pendingEmail,
  }) =>
      verified &&
      pendingEmail != null &&
      userEmail?.trim().toLowerCase() == pendingEmail.trim().toLowerCase();

  static bool available(SocialProvider provider) =>
      provider != SocialProvider.apple ||
      kIsWeb ||
      Platform.isIOS ||
      Platform.isMacOS;

  static SocialProvider? providerFromIds(Iterable<String> providerIds) {
    if (providerIds.contains('google.com')) return SocialProvider.google;
    if (providerIds.contains('apple.com')) return SocialProvider.apple;
    if (providerIds.contains('facebook.com')) return SocialProvider.facebook;
    return null;
  }

  Future<SocialSignInResult> signIn(SocialProvider provider) async {
    _pendingLink = null;
    _pendingEmail = null;
    try {
      if (kIsWeb) {
        final oauthProvider = switch (provider) {
          SocialProvider.google =>
            GoogleAuthProvider()
              ..setCustomParameters({'prompt': 'select_account'}),
          SocialProvider.apple => AppleAuthProvider(),
          SocialProvider.facebook => FacebookAuthProvider(),
        };
        return SocialSignInResult(
          credential: await _auth.signInWithPopup(oauthProvider),
        );
      }

      switch (provider) {
        case SocialProvider.google:
          final google = GoogleSignIn.instance;
          try {
            await (_googleInitialization ??= google.initialize());
          } catch (_) {
            _googleInitialization = null;
            rethrow;
          }
          await google.signOut();
          final account = await google.authenticate();
          final idToken = account.authentication.idToken;
          if (idToken == null) {
            throw StateError('Google did not return an identity token.');
          }
          final result = await _auth.signInWithCredential(
            GoogleAuthProvider.credential(idToken: idToken),
          );
          if (result.user == null ||
              result.user?.uid != _auth.currentUser?.uid ||
              result.user!.email?.trim().toLowerCase() !=
                  account.email.trim().toLowerCase()) {
            if (result.user != null &&
                _auth.currentUser?.uid == result.user?.uid) {
              await _auth.signOut();
            }
            throw StateError('Account changed during Google sign-in.');
          }
          return SocialSignInResult(credential: result);
        case SocialProvider.apple:
          if (!available(provider)) {
            throw UnsupportedError(
              'Apple sign-in is not available on this device.',
            );
          }
          return SocialSignInResult(
            credential: await _auth.signInWithProvider(AppleAuthProvider()),
          );
        case SocialProvider.facebook:
          if (Platform.isIOS) {
            // Firebase's native generic OAuth provider traps on facebook.com.
            final random = Random.secure();
            final nonce = List.generate(
              32,
              (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
            ).join();
            final result = await const MethodChannel('stroyka/facebook_ios')
                .invokeMapMethod<String, dynamic>('login', {
                  'nonce': sha256.convert(utf8.encode(nonce)).toString(),
                });
            if (result?['cancelled'] == true) {
              return const SocialSignInResult(cancelled: true);
            }
            final token = result?['token'] as String?;
            if (token == null || token.isEmpty) {
              throw StateError('Facebook did not return a credential.');
            }
            return SocialSignInResult(
              credential: await _auth.signInWithCredential(
                facebookCredential(
                  token,
                  limited: result?['limited'] == true,
                  nonce: nonce,
                ),
              ),
            );
          }
          // Firebase's Android provider supports the hosted OAuth flow.
          if (Platform.isAndroid) {
            return SocialSignInResult(
              credential: await _auth.signInWithProvider(
                FacebookAuthProvider(),
              ),
            );
          }
          final result = await FacebookAuth.instance.login();
          if (result.status == LoginStatus.cancelled) {
            return const SocialSignInResult(cancelled: true);
          }
          if (result.status != LoginStatus.success ||
              result.accessToken == null) {
            throw StateError(result.message ?? 'Facebook sign-in failed.');
          }
          return SocialSignInResult(
            credential: await _auth.signInWithCredential(
              FacebookAuthProvider.credential(result.accessToken!.tokenString),
            ),
          );
      }
    } on FirebaseAuthException catch (error) {
      if (isCancellation(error.code)) {
        return const SocialSignInResult(cancelled: true);
      }
      rememberLinkFromCollision(error);
      rethrow;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return const SocialSignInResult(cancelled: true);
      }
      rethrow;
    }
  }

  static AuthCredential facebookCredential(
    String token, {
    required bool limited,
    required String nonce,
  }) => limited
      ? OAuthProvider('facebook.com')
            .credential(idToken: token, rawNonce: nonce)
      : FacebookAuthProvider.credential(token);

  static bool isCancellation(String code) =>
      code == 'popup-closed-by-user' ||
      code == 'cancelled-popup-request' ||
      code == 'web-context-canceled' ||
      code == 'web-context-cancelled' ||
      code == 'canceled' ||
      code == 'cancelled';

  static String errorMessage(Object error, {SocialProvider? provider}) {
    if (error is FirebaseAuthException) {
      if (error.code == 'account-exists-with-different-credential') {
        return 'This email already has an account. Sign in with its existing verified account to link this provider.';
      }
      if (error.code == 'operation-not-allowed') {
        final label = switch (provider) {
          SocialProvider.google => 'Google',
          SocialProvider.apple => 'Apple',
          SocialProvider.facebook => 'Facebook',
          null => 'This provider',
        };
        return '$label sign-in was rejected by Firebase Authentication '
            '(operation-not-allowed). Ask the administrator to enable the '
            'provider in Firebase Console and check its OAuth setup.';
      }
      return error.message ?? 'Could not sign in. Please try again.';
    }
    return 'Could not sign in. Check provider setup and try again.';
  }
}
