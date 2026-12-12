import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/main.dart' show AuthGate;
import 'package:test_app/screens/chat_screen.dart';
import 'package:test_app/screens/worker_calendar_screen.dart';
import 'package:test_app/theme/app_theme.dart';
import 'package:test_app/widgets/service_provider_workspace_view.dart';

import 'qa_native_firebase.dart';

const hostFixture = 'provider-basic@example.invalid';
const password = 'Local-emulator-only-7';
const phase = String.fromEnvironment('STROYKA_QA_PHASE', defaultValue: 'solo');

Finder field(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      (widget.decoration?.labelText == label ||
          widget.decoration?.hintText == label),
);

Future<void> wait(WidgetTester tester, Finder target) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (target.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 80));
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
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await connectQaFirebase().timeout(const Duration(seconds: 30));
  });
  testWidgets('QA02-N01 Provider UI login and private workspace persistence', (
    tester,
  ) async {
    final started = DateTime.now();
    try {
      final auth = FirebaseAuth.instance;
      if (Platform.isIOS) {
        // Separate simulator SDK/keychain failures from UI navigation failures.
        try {
          final result = await auth.signInWithEmailAndPassword(
            email: hostFixture,
            password: password,
          );
          expect(result.user?.uid, 'provider-basic');
        } on FirebaseAuthException catch (error) {
          throw StateError('iOS emulator Auth SDK probe: ${error.code}');
        }
      }
      await auth.signOut();
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AuthGate(),
        ),
      );
      await tap(tester, find.text('Enter'));
      final fallback = find.text('Sign in with email and password');
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (fallback.evaluate().isEmpty &&
          field('Email').evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }
      if (fallback.evaluate().isNotEmpty) await tap(tester, fallback);
      await wait(tester, field('Email'));
      await tester.enterText(field('Email').first, hostFixture);
      await tester.enterText(field('Password').first, password);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tap(
        tester,
        find
            .descendant(
              of: find.byType(StroykaButton),
              matching: find.byWidgetPredicate(
                (widget) => widget is InkWell && widget.onTap != null,
              ),
            )
            .hitTestable()
            .last,
      );
      await wait(tester, find.byType(ServiceProviderWorkspaceView));
      expect(FirebaseAuth.instance.currentUser?.uid, 'provider-basic');
      final profile = await FirebaseFirestore.instance
          .doc('service_provider_accounts/provider-basic')
          .get(const GetOptions(source: Source.server));
      expect(profile.get('providerId'), 'provider-basic');
      expect(
        profile.get('displayName'),
        phase == 'solo' ? 'QA provider-basic' : 'QA cross-platform profile',
      );
      binding.reportData = {
        'scenario': 'QA02-N01',
        'passed': true,
        'phase': phase,
        'durationMs': DateTime.now().difference(started).inMilliseconds,
        'checks': [
          'UI sign-in',
          'Provider destination',
          'server owner profile',
        ],
      };
    } catch (_) {
      debugPrint(
        'Native QA: authenticated=${FirebaseAuth.instance.currentUser != null}, '
        'signInError=${find.text("Could not sign in. Please try again.").evaluate().isNotEmpty}',
      );
      try {
        if (Platform.isAndroid) {
          await binding.convertFlutterSurfaceToImage();
          await tester.pump();
        }
        await binding.takeScreenshot('provider-failure');
      } catch (_) {
        // The host also captures a screen if the Flutter VM is unavailable.
      }
      rethrow;
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
  if (phase != 'solo') {
    testWidgets('QA02-X02 Native calendar receives the event created on Web', (
      tester,
    ) async {
      final auth = FirebaseAuth.instance;
      await auth.signOut();
      await auth.signInWithEmailAndPassword(
        email: 'worker-a@example.invalid',
        password: password,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkerCalendarScreen(
            workerId: 'worker-a',
            initialDate: DateTime(2030, 1, 7),
          ),
        ),
      );
      final eventTile = find.widgetWithText(
        ListTile,
        'QA calendar persistence',
      );
      final viewport = find.descendant(
        of: find.byType(WorkerCalendarScreen),
        matching: find.byType(Scrollable),
      );
      await wait(tester, find.text('QA calendar persistence'));
      await tester.scrollUntilVisible(
        eventTile,
        100,
        scrollable: viewport.first,
      );
      await tap(tester, eventTile);
      await wait(
        tester,
        find.widgetWithText(AlertDialog, 'QA calendar persistence'),
      );
      if (phase == 'edit') {
        await tap(tester, find.text('Edit').hitTestable());
        final title = find.byKey(const Key('calendar-title'));
        await wait(tester, title);
        await tester.enterText(title, 'QA calendar edited on iOS');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump(const Duration(milliseconds: 300));
        await tap(tester, find.text('Save').hitTestable());
        await wait(tester, find.text('QA calendar edited on iOS'));
        final rows = await FirebaseFirestore.instance
            .collection('users/worker-a/calendar_events')
            .where('title', isEqualTo: 'QA calendar edited on iOS')
            .get(const GetOptions(source: Source.server));
        expect(rows.docs, hasLength(1));
      }
      binding.reportData!['calendarPassed'] = true;
    }, timeout: const Timeout(Duration(minutes: 2)));
    testWidgets('QA02-X03 Android and iOS exchange chat messages', (
      tester,
    ) async {
      const sendingFromAndroid = phase == 'read';
      const uid = sendingFromAndroid ? 'worker-a' : 'employer-a';
      final auth = FirebaseAuth.instance;
      await auth.signOut();
      await auth.signInWithEmailAndPassword(
        email: '$uid@example.invalid',
        password: password,
      );
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChatScreen(chatId: 'qa-chat'),
        ),
      );
      await wait(
        tester,
        find.text(sendingFromAndroid ? 'QA hello' : 'QA Android message'),
      );
      if (!sendingFromAndroid) {
        final original = find.text('QA Android message').hitTestable();
        await tester.longPress(original.first);
        await tester.pump(const Duration(milliseconds: 350));
        await tap(tester, find.text('Reply').hitTestable());
      }
      final composer = field('Type a message').hitTestable();
      const message = sendingFromAndroid
          ? 'QA Android message'
          : 'QA iOS reply';
      await wait(tester, composer);
      await tester.enterText(composer.first, message);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 350));
      await tap(tester, find.byIcon(Icons.send).hitTestable());
      final chat = FirebaseFirestore.instance.doc('chats/qa-chat');
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      List<QueryDocumentSnapshot<Map<String, dynamic>>> sent = [];
      do {
        sent =
            (await chat
                    .collection('messages')
                    .where('text', isEqualTo: message)
                    .get(const GetOptions(source: Source.server)))
                .docs;
        await tester.pump(const Duration(milliseconds: 100));
      } while (sent.isEmpty && DateTime.now().isBefore(deadline));
      expect(sent, hasLength(1));
      expect(sent.single.get('senderId'), uid);
      expect(sent.single.get('createdAt'), isA<Timestamp>());
      if (!sendingFromAndroid) {
        expect(sent.single.get('replyToTextPreview'), 'QA Android message');
      }
      await wait(tester, find.text(message));
      binding.reportData!['chatPassed'] = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
