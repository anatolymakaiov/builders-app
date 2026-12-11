import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'l10n/mobile_locale.dart';
import 'web_app/app/service_billing_staging_options.dart';
import 'web_app/app/web_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: webFirebaseOptions(),
  );
  final auth = FirebaseAuth.instance;
  final locale = MobileLocale(
    accounts: auth.authStateChanges().map((user) => user?.uid),
    initialAccount: auth.currentUser?.uid,
  );
  await locale.ready;
  runApp(MobileLocaleScope(controller: locale, child: const StroykaWebApp()));
}
