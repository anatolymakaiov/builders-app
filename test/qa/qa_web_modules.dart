import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:cloud_functions_web/cloud_functions_web.dart';
import 'package:firebase_auth_web/firebase_auth_web.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:firebase_storage_web/firebase_storage_web.dart';
import 'package:flutter_secure_storage_web/flutter_secure_storage_web.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';

@JS('eval')
external JSAny? _eval(JSString code);

Future<void> preloadQaWebModules(
  Map<String, String> options,
  String? name,
) async {
  const modules = {
    'firebase_core': 'app',
    'firebase_auth': 'auth',
    'firebase_firestore': 'firestore-pipelines',
    'firebase_functions': 'functions',
    'firebase_storage': 'storage',
  };
  for (final module in modules.entries) {
    if (globalContext.getProperty<JSAny?>(module.key.toJS) != null) continue;
    final url = 'http://127.0.0.1:14557/firebase-${module.value}.js';
    final pending = _eval('import("$url")'.toJS) as JSPromise<JSObject>;
    globalContext.setProperty(module.key.toJS, await pending.toDart);
  }
  final registrar = Registrar();
  FirebaseCoreWeb.registerWith(registrar);
  FirebaseAuthWeb.registerWith(registrar);
  FirebaseFirestoreWeb.registerWith(registrar);
  FirebaseFunctionsWeb.registerWith(registrar);
  FirebaseStorageWeb.registerWith(registrar);
  FlutterSecureStorageWeb.registerWith(registrar);
  final core = globalContext.getProperty<JSObject>('firebase_core'.toJS);
  final auth = globalContext.getProperty<JSObject>('firebase_auth'.toJS);
  final app = core.callMethod<JSObject>(
    'initializeApp'.toJS,
    options.jsify(),
    name?.toJS,
  );
  final authOptions = JSObject()
    ..setProperty(
      'persistence'.toJS,
      <JSAny>[
        for (final persistence in [
          'indexedDBLocalPersistence',
          'browserLocalPersistence',
          'browserSessionPersistence',
        ])
          auth.getProperty<JSAny>(persistence.toJS),
      ].toJS,
    )
    ..setProperty(
      'errorMap'.toJS,
      auth.getProperty<JSAny>('debugErrorMap'.toJS),
    )
    ..setProperty(
      'popupRedirectResolver'.toJS,
      auth.getProperty<JSAny>('browserPopupRedirectResolver'.toJS),
    );
  final instance = auth.callMethod<JSObject>(
    'initializeAuth'.toJS,
    app,
    authOptions,
  );
  auth.callMethod<JSAny?>(
    'connectAuthEmulator'.toJS,
    instance,
    'http://127.0.0.1:19099'.toJS,
    <String, bool>{'disableWarnings': true}.jsify(),
  );
}
