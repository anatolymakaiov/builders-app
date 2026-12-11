import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';

FirebaseOptions webFirebaseOptions({
  bool staging = const bool.fromEnvironment('STROYKA_SERVICES_STAGING'),
  String projectId =
      const String.fromEnvironment('STROYKA_STAGING_FIREBASE_PROJECT_ID'),
  String apiKey =
      const String.fromEnvironment('STROYKA_STAGING_FIREBASE_API_KEY'),
  String appId =
      const String.fromEnvironment('STROYKA_STAGING_FIREBASE_APP_ID'),
  String senderId =
      const String.fromEnvironment('STROYKA_STAGING_FIREBASE_SENDER_ID'),
  String authDomain =
      const String.fromEnvironment('STROYKA_STAGING_FIREBASE_AUTH_DOMAIN'),
  String bucket =
      const String.fromEnvironment('STROYKA_STAGING_FIREBASE_STORAGE_BUCKET'),
}) {
  if (!staging) return DefaultFirebaseOptions.web;
  if (projectId == DefaultFirebaseOptions.web.projectId ||
      authDomain == DefaultFirebaseOptions.web.authDomain ||
      bucket == DefaultFirebaseOptions.web.storageBucket ||
      [projectId, apiKey, appId, senderId, authDomain, bucket]
          .any((entry) => entry.trim().isEmpty)) {
    throw StateError(
        'A separate Firebase Web app is required for Services Sandbox.');
  }
  return FirebaseOptions(
    projectId: projectId,
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: senderId,
    authDomain: authDomain,
    storageBucket: bucket,
  );
}
