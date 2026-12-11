import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';

FirebaseOptions webFirebaseOptions({
  bool staging = const bool.fromEnvironment('STROYKA_SERVICES_STAGING'),
  String projectId = const String.fromEnvironment(
    'STROYKA_STAGING_FIREBASE_PROJECT_ID',
  ),
  String apiKey = const String.fromEnvironment(
    'STROYKA_STAGING_FIREBASE_API_KEY',
  ),
  String appId = const String.fromEnvironment(
    'STROYKA_STAGING_FIREBASE_APP_ID',
  ),
  String senderId = const String.fromEnvironment(
    'STROYKA_STAGING_FIREBASE_SENDER_ID',
  ),
  String authDomain = const String.fromEnvironment(
    'STROYKA_STAGING_FIREBASE_AUTH_DOMAIN',
  ),
  String bucket = const String.fromEnvironment(
    'STROYKA_STAGING_FIREBASE_STORAGE_BUCKET',
  ),
}) {
  if (!staging) return DefaultFirebaseOptions.web;
  if (!RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$').hasMatch(projectId) ||
      !projectId.split('-').contains('staging') ||
      !RegExp(r'^[0-9]{6,20}$').hasMatch(senderId) ||
      senderId == DefaultFirebaseOptions.web.messagingSenderId ||
      !RegExp('^1:$senderId:web:[a-f0-9]+\$').hasMatch(appId) ||
      !RegExp(r'^AIza[A-Za-z0-9_-]{35}$').hasMatch(apiKey) ||
      apiKey == DefaultFirebaseOptions.web.apiKey ||
      authDomain != '$projectId.firebaseapp.com' ||
      ![
        '$projectId.firebasestorage.app',
        '$projectId.appspot.com',
      ].contains(bucket)) {
    throw StateError(
      'A separate Firebase Web app is required for Services Sandbox.',
    );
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
