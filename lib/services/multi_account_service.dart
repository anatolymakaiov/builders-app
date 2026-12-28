import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import 'notification_service.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/service_provider.dart';

class LinkedAccountIdentity {
  const LinkedAccountIdentity({
    required this.uid,
    required this.role,
    required this.displayName,
    required this.avatarUrl,
    required this.username,
    this.avatarBytes,
  });

  final String uid;
  final String role;
  final String displayName;
  final String avatarUrl;
  final String username;
  final Uint8List? avatarBytes;

  bool get isEmployer => role == 'employer' || role == 'company';
  bool get isServiceProvider => role == serviceProviderRole;

  factory LinkedAccountIdentity.fromMap(Map<String, dynamic> data) {
    Uint8List? avatarBytes;
    final encoded = data['avatarBase64'];
    if (encoded is String && encoded.length <= 100000) {
      try {
        avatarBytes = base64Decode(encoded);
      } on FormatException {
        /* Use fallback. */
      }
    }
    return LinkedAccountIdentity(
      uid: (data['uid'] ?? '').toString(),
      role: (data['role'] ?? 'worker').toString().toLowerCase(),
      displayName: (data['displayName'] ?? 'STROYKA account').toString(),
      avatarUrl: (data['avatarUrl'] ?? '').toString(),
      username: (data['username'] ?? '').toString(),
      avatarBytes: avatarBytes,
    );
  }
}

List<LinkedAccountIdentity> mergeLinkedAccountIdentity(
  List<LinkedAccountIdentity> current,
  LinkedAccountIdentity linked,
) {
  final merged = <LinkedAccountIdentity>[
    for (final account in current)
      if (account.uid != linked.uid) account,
    linked,
  ];
  return List<LinkedAccountIdentity>.unmodifiable(merged);
}

@visibleForTesting
void verifyLinkedAccountSwitchTarget({
  required String expectedUid,
  required String? authenticatedUid,
}) {
  if (authenticatedUid != expectedUid) {
    throw FirebaseAuthException(
      code: 'account-switch-target-mismatch',
      message: 'The requested account could not be activated.',
    );
  }
}

bool isCurrentLinkedAccount(String? currentUid, String accountUid) {
  return currentUid != null && currentUid == accountUid;
}

bool isAuthenticatedOwnProfile(String? authenticatedUid, String profileUid) {
  return authenticatedUid != null && authenticatedUid == profileUid;
}

String rebaseOwnProfileUidAfterAuthChange({
  required String previousAuthenticatedUid,
  required String authenticatedUid,
  required String viewedProfileUid,
}) {
  return viewedProfileUid == previousAuthenticatedUid
      ? authenticatedUid
      : viewedProfileUid;
}

class MultiAccountState {
  MultiAccountState._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static final ValueNotifier<String?> switchTargetUid = ValueNotifier<String?>(
    null,
  );
  static Completer<void>? _shellQuiesced;

  static String? get pendingSwitchTargetUid => switchTargetUid.value;

  static void invalidate() {
    revision.value++;
  }

  static void beginSwitch(String targetUid) {
    _shellQuiesced = Completer<void>();
    switchTargetUid.value = targetUid;
  }

  static void cancelSwitch(String targetUid) {
    if (pendingSwitchTargetUid != targetUid) return;
    final completer = _shellQuiesced;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _shellQuiesced = null;
    switchTargetUid.value = null;
  }

  static Future<void> waitForShellQuiesced(String targetUid) {
    if (pendingSwitchTargetUid != targetUid) return Future<void>.value();
    return _shellQuiesced?.future ?? Future<void>.value();
  }

  static void markShellQuiesced(String targetUid) {
    if (pendingSwitchTargetUid != targetUid) return;
    final completer = _shellQuiesced;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  static void markShellRefreshed(String authenticatedUid) {
    if (pendingSwitchTargetUid != authenticatedUid) return;
    if (kDebugMode) {
      debugPrint(
        'MULTI_ACCOUNT_SWITCH_SHELL_REFRESH authenticatedUid=$authenticatedUid',
      );
    }
    _shellQuiesced = null;
    switchTargetUid.value = null;
  }

  @visibleForTesting
  static void resetForTesting() {
    final targetUid = pendingSwitchTargetUid;
    if (targetUid != null) cancelSwitch(targetUid);
  }
}

class MultiAccountService {
  MultiAccountService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    FlutterSecureStorage? secureStorage,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _functions = functions ?? FirebaseFunctions.instance,
       _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final FlutterSecureStorage _secureStorage;

  static const _pendingLinkSessionKey =
      'stroyka.multi_account.pending_link_session';
  static final Set<String> _pendingCompletionInFlight = <String>{};

  static final _linkedCache = <String, Future<List<LinkedAccountIdentity>>>{};
  static DateTime? _linkedUntil;
  static int _linkedRevision = -1;

  Future<List<LinkedAccountIdentity>> linkedAccounts() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Sign in required');
    final revision = MultiAccountState.revision.value;
    final now = DateTime.now();
    if (_linkedRevision != revision ||
        _linkedUntil == null ||
        !now.isBefore(_linkedUntil!) ||
        !_linkedCache.containsKey(uid)) {
      _linkedCache.clear();
      _linkedRevision = revision;
      _linkedUntil = now.add(const Duration(seconds: 45));
    }
    final read = _linkedCache.putIfAbsent(uid, _fetchLinked);
    try {
      final result = await read;
      if (_auth.currentUser?.uid != uid ||
          revision != MultiAccountState.revision.value) {
        throw StateError('Session changed');
      }
      return result;
    } catch (_) {
      if (identical(_linkedCache[uid], read)) _linkedCache.remove(uid);
      rethrow;
    }
  }

  Future<List<LinkedAccountIdentity>> _fetchLinked() async {
    final result = await _functions.httpsCallable('listLinkedAccounts').call();
    final payload = Map<String, dynamic>.from(result.data as Map);
    final raw = payload['accounts'];
    if (raw is! Iterable) return const <LinkedAccountIdentity>[];
    return raw
        .whereType<Map>()
        .map(
          (item) =>
              LinkedAccountIdentity.fromMap(Map<String, dynamic>.from(item)),
        )
        .where((account) => account.uid.isNotEmpty)
        .toList(growable: false);
  }

  Future<LinkedAccountIdentity> linkExistingAccount({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      throw FirebaseAuthException(
        code: 'missing-credentials',
        message: 'Enter the email and password for the account.',
      );
    }

    final secondaryApp = await Firebase.initializeApp(
      name: 'stroyka-account-link-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
    try {
      if (kIsWeb) {
        await secondaryAuth.setPersistence(Persistence.NONE);
      }
      final credential = await secondaryAuth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final idToken = await credential.user?.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        throw FirebaseAuthException(
          code: 'missing-id-token',
          message: 'Could not verify the account.',
        );
      }
      final result = await _functions
          .httpsCallable('linkAuthenticatedAccount')
          .call({'secondaryIdToken': idToken});
      final payload = Map<String, dynamic>.from(result.data as Map);
      final target = payload['target'];
      if (target is! Map) {
        throw FirebaseAuthException(
          code: 'missing-linked-account',
          message: 'The linked account could not be loaded.',
        );
      }
      final linked = LinkedAccountIdentity.fromMap(
        Map<String, dynamic>.from(target),
      );
      if (linked.uid.isEmpty) {
        throw FirebaseAuthException(
          code: 'missing-linked-account',
          message: 'The linked account could not be loaded.',
        );
      }
      MultiAccountState.invalidate();
      return linked;
    } finally {
      try {
        await secondaryAuth.signOut();
      } catch (error) {
        if (kDebugMode) {
          debugPrint('MULTI_ACCOUNT_SECONDARY_SIGN_OUT_FAILED: $error');
        }
      }
      try {
        await secondaryApp.delete();
      } catch (error) {
        if (kDebugMode) {
          debugPrint('MULTI_ACCOUNT_SECONDARY_APP_DELETE_FAILED: $error');
        }
      }
    }
  }

  Future<User> switchTo(String targetUid) async {
    final currentUid = _auth.currentUser?.uid;
    if (currentUid == null) {
      throw FirebaseAuthException(
        code: 'unauthenticated',
        message: 'Sign in before switching accounts.',
      );
    }
    if (currentUid == targetUid) return _auth.currentUser!;

    if (kDebugMode) {
      debugPrint(
        'MULTI_ACCOUNT_SWITCH_START sourceUid=$currentUid '
        'targetUid=$targetUid platform=${kIsWeb ? 'web' : 'mobile'}',
      );
    }

    MultiAccountState.beginSwitch(targetUid);
    HttpsCallableResult<dynamic> result;
    try {
      result = await _functions
          .httpsCallable('createLinkedAccountSwitchToken')
          .call({'targetUid': targetUid});
    } catch (error) {
      _logSwitchFailure(
        sourceUid: currentUid,
        targetUid: targetUid,
        stage: 'callable',
        error: error,
      );
      MultiAccountState.cancelSwitch(targetUid);
      rethrow;
    }
    final payload = Map<String, dynamic>.from(result.data as Map);
    final token = (payload['token'] ?? '').toString();
    final authorizedTargetUid = (payload['targetUid'] ?? '').toString();
    if (token.isEmpty ||
        (authorizedTargetUid.isNotEmpty && authorizedTargetUid != targetUid)) {
      final error = FirebaseAuthException(
        code: token.isEmpty
            ? 'missing-custom-token'
            : 'account-switch-target-mismatch',
        message: 'Could not authorize the account switch.',
      );
      _logSwitchFailure(
        sourceUid: currentUid,
        targetUid: targetUid,
        stage: 'callable',
        error: error,
      );
      MultiAccountState.cancelSwitch(targetUid);
      throw error;
    }
    if (kDebugMode) debugPrint('MULTI_ACCOUNT_SWITCH_TOKEN_OK');

    if (!kIsWeb) {
      await Future.wait([
        MultiAccountState.waitForShellQuiesced(targetUid),
        NotificationService.releaseServiceConversationDevice(currentUid),
      ]);
    }

    UserCredential credential;
    try {
      credential = await _auth.signInWithCustomToken(token);
    } catch (error) {
      _logSwitchFailure(
        sourceUid: currentUid,
        targetUid: targetUid,
        stage: 'custom-token-auth',
        error: error,
      );
      MultiAccountState.cancelSwitch(targetUid);
      if (!kIsWeb && _auth.currentUser?.uid == currentUid) {
        unawaited(NotificationService().saveToken(currentUid));
      }
      rethrow;
    }
    final switchedUser = credential.user ?? _auth.currentUser;
    if (kDebugMode) {
      debugPrint(
        'MULTI_ACCOUNT_SWITCH_AUTH_OK authenticatedUid=${switchedUser?.uid}',
      );
    }
    try {
      verifyLinkedAccountSwitchTarget(
        expectedUid: targetUid,
        authenticatedUid: switchedUser?.uid,
      );
    } catch (error) {
      _logSwitchFailure(
        sourceUid: currentUid,
        targetUid: targetUid,
        stage: 'target-validation',
        error: error,
      );
      MultiAccountState.cancelSwitch(targetUid);
      rethrow;
    }
    MultiAccountState.invalidate();
    if (kDebugMode) debugPrint('MULTI_ACCOUNT_SWITCH_SUCCESS');
    return switchedUser!;
  }

  void _logSwitchFailure({
    required String sourceUid,
    required String targetUid,
    required String stage,
    required Object error,
  }) {
    if (!kDebugMode) return;
    final code = error is FirebaseFunctionsException
        ? error.code
        : error is FirebaseAuthException
        ? error.code
        : error.runtimeType.toString();
    debugPrint(
      'MULTI_ACCOUNT_SWITCH_FAILED sourceUid=$sourceUid targetUid=$targetUid '
      'stage=$stage code=$code',
    );
  }

  Future<void> unlinkAccount(String targetUid) async {
    await _functions.httpsCallable('unlinkAccount').call({
      'targetUid': targetUid,
    });
    MultiAccountState.invalidate();
  }

  Future<void> prepareCreateNewAccount() async {
    final result = await _functions
        .httpsCallable('createAccountLinkSession')
        .call();
    final payload = Map<String, dynamic>.from(result.data as Map);
    final token = (payload['sessionToken'] ?? '').toString();
    if (token.isEmpty) {
      throw StateError('Account link session was not created.');
    }
    await _secureStorage.write(key: _pendingLinkSessionKey, value: token);
  }

  Future<void> completePendingNewAccountLink() async {
    final user = _auth.currentUser;
    if (user == null || _pendingCompletionInFlight.contains(user.uid)) return;
    final token = await _secureStorage.read(key: _pendingLinkSessionKey);
    if (token == null || token.isEmpty) return;

    _pendingCompletionInFlight.add(user.uid);
    try {
      await _functions.httpsCallable('redeemAccountLinkSession').call({
        'sessionToken': token,
      });
      await _secureStorage.delete(key: _pendingLinkSessionKey);
      MultiAccountState.invalidate();
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'invalid-argument' ||
          error.code == 'not-found' ||
          error.code == 'deadline-exceeded' ||
          error.code == 'failed-precondition') {
        await _secureStorage.delete(key: _pendingLinkSessionKey);
      }
      rethrow;
    } finally {
      _pendingCompletionInFlight.remove(user.uid);
    }
  }
}
