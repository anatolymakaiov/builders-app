import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/web_app/app/web_auth_gate.dart';
import 'package:test_app/widgets/service_provider_workspace_view.dart';

import 'qa_client.dart';

Finder field(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      (widget.decoration?.labelText == label ||
          widget.decoration?.hintText == label),
);

Future<void> wait(WidgetTester tester, Finder target) async {
  for (var attempt = 0; attempt < 120 && target.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
  }
  expect(target, findsWidgets);
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await wait(tester, target);
  await tester.ensureVisible(target.first);
  await tester.tap(target.first);
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  setUpAll(() async {
    if (qaEnabled) await initQaClient();
  });
  testWidgets(
    'QA02-X01 Web Provider edits shared workspace for native clients',
    (tester) async {
      try {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 960);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WebAuthGate(),
          ),
        );
        await wait(tester, field('Email'));
        await tester.enterText(
          field('Email'),
          'provider-basic@example.invalid',
        );
        await tester.enterText(field('Password'), 'Local-emulator-only-7');
        await tap(tester, find.text('Sign in'));
        await wait(tester, find.byType(ServiceProviderWorkspaceView));
        await tap(tester, find.text('Continue'));
        await wait(tester, find.text('Select services'));
        await tester.pump(const Duration(milliseconds: 350));
        await tap(tester, find.text('Continue'));
        final publicName = field('Individual or business name');
        await wait(tester, publicName);
        await tester.ensureVisible(publicName);
        await tester.enterText(publicName, 'QA cross-platform profile');
        await tap(tester, find.text('Save'));
        await wait(tester, find.text('Draft saved'));
        await tester.runAsync(() async {
          final user = FirebaseAuth.instance.currentUser!;
          expect(user.uid, 'provider-basic');
          final snapshot = await FirebaseFirestore.instance
              .doc('service_provider_accounts/${user.uid}')
              .get(const GetOptions(source: Source.server));
          expect(snapshot.get('displayName'), 'QA cross-platform profile');
          expect(snapshot.get('step'), 2);
        });
        expect(tester.takeException(), isNull);
      } catch (error) {
        debugPrintSynchronously('QA Provider handoff failure: $error');
        rethrow;
      }
    },
    skip: !qaEnabled,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
