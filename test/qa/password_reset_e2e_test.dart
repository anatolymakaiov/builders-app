import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/screens/password_recovery_screen.dart';
import 'package:test_app/web_app/app/web_auth_gate.dart';
import 'package:test_app/widgets/service_provider_workspace_view.dart';

import 'qa_client.dart';

Future<void> _wait(WidgetTester tester, Finder target) async {
  for (var attempt = 0; attempt < 100 && target.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 150));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
  }
  expect(target, findsWidgets);
}

Finder _field(String label) => find.byWidgetPredicate(
  (w) =>
      w is TextField &&
      (w.decoration?.hintText == label || w.decoration?.labelText == label),
);

void main() {
  setUpAll(() async {
    if (qaEnabled) await initQaClient();
  });
  testWidgets(
    'QA02-W03 Web recovery issues an emulator code and accepts the new password',
    (tester) async {
      try {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 960);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        const email = 'provider-reset@example.invalid';
        const newPassword = 'Changed-local-password-7';
        await tester.runAsync(() => FirebaseAuth.instance.signOut());
        await tester.pumpWidget(
          const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WebAuthGate(),
          ),
        );
        await _wait(tester, find.text('Forgot password?'));
        final login = find.byType(WebLoginPage);
        Finder loginField(String label) => find
            .descendant(of: login, matching: _field(label))
            .hitTestable()
            .first;
        await tester.enterText(loginField('Email'), email);
        await tester.tap(find.text('Forgot password?'));
        await tester.pump(const Duration(milliseconds: 350));
        final request = find.text('Send reset email');
        await _wait(tester, request);
        await tester.ensureVisible(request);
        await tester.tap(request);
        await tester.pump(const Duration(milliseconds: 350));
        await _wait(tester, find.textContaining('Password reset email sent'));
        for (
          var attempt = 0;
          attempt < 30 &&
              find.byType(PasswordRecoveryScreen).evaluate().isNotEmpty;
          attempt++
        ) {
          await tester.pump(const Duration(milliseconds: 150));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
        }
        await _wait(tester, loginField('Email'));
        await tester.runAsync(() async {
          final response = await http
              .get(
                Uri.http(
                  '127.0.0.1:19099',
                  '/emulator/v1/projects/$qaProject/oobCodes',
                ),
              )
              .timeout(const Duration(seconds: 10));
          expect(response.statusCode, 200);
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final records = (decoded['oobCodes'] as List)
              .cast<Map<String, dynamic>>();
          final matches = records.where(
            (r) => r['email'] == email && r['requestType'] == 'PASSWORD_RESET',
          );
          // Do not print email actions or codes in the report.
          if (matches.length != 1) {
            throw StateError('Expected one local reset email.');
          }
          final code = matches.single['oobCode'] as String;
          await FirebaseAuth.instance.confirmPasswordReset(
            code: code,
            newPassword: newPassword,
          );
          await expectLater(
            FirebaseAuth.instance.signInWithEmailAndPassword(
              email: email,
              password: 'Local-emulator-only-7',
            ),
            throwsA(isA<FirebaseAuthException>()),
          );
        });
        await tester.enterText(loginField('Email'), email);
        await tester.enterText(loginField('Password'), newPassword);
        await tester.tap(
          find
              .descendant(of: login, matching: find.text('Sign in'))
              .hitTestable()
              .first,
        );
        await _wait(tester, find.byType(ServiceProviderWorkspaceView));
        expect(FirebaseAuth.instance.currentUser?.uid, 'provider-reset');
      } catch (error) {
        debugPrintSynchronously('QA Web recovery failed: ${error.runtimeType}');
        if (error is StateError) debugPrintSynchronously(error.message);
        if (error is TestFailure) debugPrintSynchronously(error.message);
        rethrow;
      }
    },
    skip: !qaEnabled,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
