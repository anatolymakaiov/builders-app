import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/web_app/pages/chats/web_chats_page.dart';

import 'qa_client.dart';

void main() {
  setUpAll(() async {
    if (qaEnabled) await initQaClient();
  });
  testWidgets(
    'QA02-X03 Chrome renders both native messages',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 960);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final auth = FirebaseAuth.instance;
      const password = 'Local-emulator-only-7';
      Future<void> signIn(String uid) => auth.signInWithEmailAndPassword(
        email: '$uid@example.invalid',
        password: password,
      );
      await tester.runAsync(() => signIn('worker-a'));
      expect(auth.currentUser?.uid, 'worker-a');
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: WebChatsPage(
              userId: 'worker-a',
              role: 'worker',
              initialChatId: 'qa-chat',
            ),
          ),
        ),
      );
      for (final message in ['QA Android message', 'QA iOS reply']) {
        final content = find.text(message);
        for (
          var attempt = 0;
          attempt < 120 && content.evaluate().isEmpty;
          attempt++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
        }
        expect(content, findsWidgets);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        final messages = FirebaseFirestore.instance.collection(
          'chats/qa-chat/messages',
        );
        final snapshot = await messages.get(
          const GetOptions(source: Source.server),
        );
        expect(snapshot.docs, hasLength(3));
        await auth.signOut();
        await signIn('worker-b');
        await expectLater(
          messages.get(const GetOptions(source: Source.server)),
          throwsA(
            isA<FirebaseException>().having(
              (e) => e.code,
              'code',
              'permission-denied',
            ),
          ),
        );
      });
      expect(tester.takeException(), isNull);
    },
    skip:
        !qaEnabled ||
        !const bool.fromEnvironment('STROYKA_QA_CALENDAR_READBACK'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
