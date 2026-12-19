import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/services/social_auth_service.dart';

void main() {
  test('Facebook limited login uses an ID token and nonce, not generic OAuth sign-in', () {
    final credential = SocialAuthService.facebookCredential('test-token', limited: true, nonce: 'test-nonce') as OAuthCredential;
    expect(credential.providerId, 'facebook.com');
    expect(credential.idToken, 'test-token');
    expect(credential.rawNonce, 'test-nonce');
    final classic = SocialAuthService.facebookCredential('test-access', limited: false, nonce: 'unused');
    expect(classic.providerId, 'facebook.com');
    expect(classic.accessToken, 'test-access');
  });
  test('provider cancellation does not become a login error', () {
    expect(SocialAuthService.isCancellation('popup-closed-by-user'), isTrue);
    expect(SocialAuthService.isCancellation('cancelled'), isTrue);
    expect(SocialAuthService.isCancellation('web-context-canceled'), isTrue);
    expect(SocialAuthService.isCancellation('web-context-cancelled'), isTrue);
    expect(SocialAuthService.isCancellation('wrong-password'), isFalse);
  });

  test('email collision presents existing-account guidance', () {
    final error = FirebaseAuthException(
      code: 'account-exists-with-different-credential',
    );
    expect(SocialAuthService.errorMessage(error),
        contains('already has an account'));
    expect(SocialAuthService.rememberLinkFromCollision(error), isFalse);
  });

  test('Firebase provider refusal names the provider and setup action', () {
    expect(
      SocialAuthService.errorMessage(
        FirebaseAuthException(code: 'operation-not-allowed'),
        provider: SocialProvider.google,
      ),
      allOf(contains('Google'), contains('Firebase Console')),
    );
    expect(
      SocialAuthService.errorMessage(
        FirebaseAuthException(code: 'operation-not-allowed'),
        provider: SocialProvider.apple,
      ),
      contains('Apple'),
    );
    expect(
      SocialAuthService.errorMessage(
        FirebaseAuthException(code: 'operation-not-allowed'),
        provider: SocialProvider.facebook,
      ),
      contains('Facebook'),
    );
  });

  test('linking requires the same verified email', () {
    expect(
      SocialAuthService.matchesVerifiedEmail(
        userEmail: 'USER@example.com',
        verified: true,
        pendingEmail: 'user@example.com',
      ),
      isTrue,
    );
    expect(
      SocialAuthService.matchesVerifiedEmail(
        userEmail: 'user@example.com',
        verified: false,
        pendingEmail: 'user@example.com',
      ),
      isFalse,
    );
    expect(
      SocialAuthService.matchesVerifiedEmail(
        userEmail: 'other@example.com',
        verified: true,
        pendingEmail: 'user@example.com',
      ),
      isFalse,
    );
  });

  test('provider-link request requires credential and email', () {
    expect(
      SocialAuthService.rememberVerifiedProviderForLink(
        credential: null,
        email: 'user@example.com',
      ),
      isFalse,
    );
    expect(
      SocialAuthService.rememberVerifiedProviderForLink(
        credential: GoogleAuthProvider.credential(idToken: 'test-id-token'),
        email: '',
      ),
      isFalse,
    );
    expect(
      SocialAuthService.rememberVerifiedProviderForLink(
        credential: GoogleAuthProvider.credential(idToken: 'test-id-token'),
        email: 'user@example.com',
      ),
      isTrue,
    );
  });
}
