import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const qaProject = 'demo-stroyka-qa';

Future<void> connectQaFirebase() async {
  if (!kDebugMode ||
      !const bool.fromEnvironment('STROYKA_QA') ||
      const String.fromEnvironment('STROYKA_QA_PROJECT') != qaProject ||
      !(Platform.isAndroid || Platform.isIOS)) {
    throw StateError('Native QA requires an explicitly isolated debug build.');
  }
  final host = Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
  final client = http.Client();
  try {
    final response = await client
        .post(
          Uri.http(
            '$host:15001',
            '/$qaProject/us-central1/serviceProviderRegistrationAvailable',
          ),
          headers: {'Content-Type': 'application/json'},
          body: '{"data":{}}',
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200 ||
        !response.body.contains('"enabled":true')) {
      throw StateError('Isolated Functions emulator did not respond.');
    }
    for (final port in [19099, 18080, 19199]) {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 4),
      );
      socket.destroy();
    }
  } finally {
    client.close();
  }
  // Calling initializeApp with explicit synthetic options raises duplicate-app
  // if native startup has already loaded a different default project.
  final platform = Platform.isAndroid ? 'android' : 'ios';
  final app = await Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: 'AIza00000000000000000000000000000000000',
      appId: '1:123456789:$platform:0123456789abc',
      messagingSenderId: '123456789',
      projectId: qaProject,
      storageBucket: '$qaProject.appspot.com',
    ),
  );
  if (app.options.projectId != qaProject ||
      Firebase.apps.any((app) => app.options.projectId != qaProject)) {
    throw StateError('A non-QA Firebase app is registered.');
  }
  final firestore = FirebaseFirestore.instance;
  firestore.settings = const Settings(persistenceEnabled: false);
  firestore.useFirestoreEmulator(host, 18080, automaticHostMapping: false);
  FirebaseFunctions.instance.useFunctionsEmulator(
    host,
    15001,
    automaticHostMapping: false,
  );
  await FirebaseStorage.instance.useStorageEmulator(
    host,
    19199,
    automaticHostMapping: false,
  );
  await FirebaseAuth.instance.useAuthEmulator(
    host,
    19099,
    automaticHostMapping: false,
  );
  try {
    final result = await FirebaseFunctions.instance
        .httpsCallable(
          'serviceProviderRegistrationAvailable',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 8)),
        )
        .call<Map<String, dynamic>>(<String, dynamic>{});
    if (result.data['enabled'] != true) {
      throw StateError('Native Firebase Functions SDK did not reach QA.');
    }
  } on FirebaseFunctionsException catch (error) {
    throw StateError(
      'Native Functions emulator probe: ${error.code}: ${error.message}',
    );
  }
}
