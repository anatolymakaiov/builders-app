import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'qa_web_modules_stub.dart'
    if (dart.library.js_interop) 'qa_web_modules.dart';

const qaProject = 'demo-stroyka-qa';
const qaEnabled = bool.fromEnvironment('STROYKA_QA');

Future<FirebaseApp> initQaClient([String? name]) async {
  const project = String.fromEnvironment('STROYKA_QA_PROJECT');
  if (!qaEnabled || project != qaProject || !kIsWeb) {
    throw StateError(
      'An isolated QA browser and explicit demo project are required.',
    );
  }
  const host = '127.0.0.1';
  final health = await http
      .post(
        Uri.http(
          '$host:15001',
          '/$qaProject/us-central1/serviceProviderRegistrationAvailable',
        ),
        headers: {'Content-Type': 'application/json'},
        body: '{"data":{}}',
      )
      .timeout(const Duration(seconds: 15));
  if (health.statusCode != 200 || !health.body.contains('"enabled":true')) {
    throw StateError('The isolated Functions emulator is not available.');
  }
  const options = FirebaseOptions(
    apiKey: 'local-stroyka-qa-only',
    appId: '1:123456789:web:0123456789abc',
    messagingSenderId: '123456789',
    projectId: qaProject,
    authDomain: 'localhost',
    storageBucket: '$qaProject.appspot.com',
  );
  await preloadQaWebModules({
    'apiKey': options.apiKey,
    'appId': options.appId,
    'messagingSenderId': options.messagingSenderId,
    'projectId': options.projectId,
    'authDomain': options.authDomain!,
    'storageBucket': options.storageBucket!,
  }, name).timeout(const Duration(seconds: 20));
  final app = name == null ? Firebase.app() : Firebase.app(name);
  if (app.options.projectId != qaProject) {
    throw StateError('Unsafe Firebase project.');
  }
  final auth = FirebaseAuth.instanceFor(app: app);
  if (auth.app.options.projectId != qaProject) {
    throw StateError('Unsafe Firebase Auth project.');
  }
  await auth
      .setPersistence(Persistence.NONE)
      .timeout(const Duration(seconds: 10));
  FirebaseFirestore.instanceFor(app: app).useFirestoreEmulator(host, 18080);
  FirebaseFunctions.instanceFor(app: app).useFunctionsEmulator(host, 15001);
  await FirebaseStorage.instanceFor(app: app)
      .useStorageEmulator(host, 19199)
      .timeout(const Duration(seconds: 15));
  return app;
}
