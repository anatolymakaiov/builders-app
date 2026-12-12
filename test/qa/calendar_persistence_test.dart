import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/web_app/pages/calendar/web_calendar_page.dart';
import 'package:test_app/web_app/pages/calendar/web_personal_event_dialog.dart';

import 'qa_client.dart';

const _readback = bool.fromEnvironment('STROYKA_QA_CALENDAR_READBACK');

Future<void> _wait(WidgetTester tester, Finder target) async {
  for (var attempt = 0; attempt < 120 && target.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 70)),
    );
  }
  if (target.evaluate().isEmpty) {
    final labels = tester
        .widgetList<Text>(find.byType(Text))
        .map((widget) => widget.data)
        .whereType<String>()
        .take(40);
    throw StateError(
      'Calendar did not show $target. Labels: ${labels.join(' / ')}',
    );
  }
  expect(target, findsWidgets);
}

void main() {
  setUpAll(() async {
    if (qaEnabled) await initQaClient();
  });
  testWidgets(
    _readback
        ? 'QA02-X02 Web reads the Worker event edited on iOS'
        : 'QA02-W01 Worker Web calendar validates and persists a new event',
    (tester) async {
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        debugPrintSynchronously(details.exceptionAsString());
        previous?.call(details);
      };
      try {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 960);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = FirebaseAuth.instance;
        const password = 'Local-emulator-only-7';
        Future<void> signIn() async {
          await auth.signInWithEmailAndPassword(
            email: 'worker-a@example.invalid',
            password: password,
          );
        }

        await tester.runAsync(signIn);
        final day = DateTime(2030, 1, 7);
        Widget page() => MaterialApp(
          home: Scaffold(
            body: WebCalendarPage(
              uid: 'worker-a',
              employer: false,
              initialDate: day,
            ),
          ),
        );
        await tester.pumpWidget(page());
        await _wait(tester, find.text('Day'));
        await tester.tap(find.text('Day'));
        await tester.pump(const Duration(milliseconds: 350));
        if (_readback) {
          await _wait(tester, find.textContaining('QA calendar edited on iOS'));
          await tester.runAsync(() async {
            final rows = await FirebaseFirestore.instance
                .collection('users/worker-a/calendar_events')
                .get(const GetOptions(source: Source.server));
            expect(
              rows.docs.where(
                (doc) => doc.get('title') == 'QA calendar edited on iOS',
              ),
              hasLength(1),
            );
            expect(
              rows.docs.where(
                (doc) => doc.get('title') == 'QA calendar persistence',
              ),
              isEmpty,
            );
          });
          expect(tester.takeException(), isNull);
          return;
        }
        await _wait(tester, find.text('Add event'));
        await tester.tap(find.text('Add event'));
        await tester.pump(const Duration(milliseconds: 350));
        final dialog = find.byType(WebPersonalEventDialog);
        await _wait(tester, dialog);
        expect(dialog, findsOneWidget);
        await tester.tap(find.text('Save'));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Enter a title'), findsOneWidget);
        final title = find
            .descendant(of: dialog, matching: find.byType(TextFormField))
            .first;
        await tester.enterText(title, 'QA calendar persistence');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.runAsync(() async {
          final collection = FirebaseFirestore.instance.collection(
            'users/worker-a/calendar_events',
          );
          final deadline = DateTime.now().add(const Duration(seconds: 12));
          while (DateTime.now().isBefore(deadline)) {
            final rows = await collection
                .where('title', isEqualTo: 'QA calendar persistence')
                .get(const GetOptions(source: Source.server));
            if (rows.docs.isNotEmpty) return;
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          throw StateError(
            'No server record after the Web calendar form was saved.',
          );
        });
        expect(tester.takeException(), isNull);
        await _wait(
          tester,
          find.descendant(
            of: find.byType(ListTile),
            matching: find.textContaining('QA calendar persistence'),
          ),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await auth.signOut();
          await signIn();
          final db = FirebaseFirestore.instance;
          final rows = await db
              .collection('users/worker-a/calendar_events')
              .where('title', isEqualTo: 'QA calendar persistence')
              .get(const GetOptions(source: Source.server));
          expect(rows.docs, hasLength(1));
          final event = rows.docs.single;
          expect(event.get('workerId'), 'worker-a');
          expect(
            (event.get('startDateTime') as Timestamp).toDate().toLocal(),
            DateTime(2030, 1, 7, 9),
          );
          expect(
            (event.get('endDateTime') as Timestamp).toDate().toLocal(),
            DateTime(2030, 1, 7, 10),
          );
          await auth.signOut();
          final second = await auth.signInWithEmailAndPassword(
            email: 'worker-b@example.invalid',
            password: password,
          );
          expect(second.user?.uid, 'worker-b');
          await expectLater(
            event.reference.get(const GetOptions(source: Source.server)),
            throwsA(
              isA<FirebaseException>().having(
                (e) => e.code,
                'code',
                'permission-denied',
              ),
            ),
          );
          await signIn();
        });
        await tester.pumpWidget(page());
        await _wait(tester, find.text('Day'));
        await tester.tap(find.text('Day'));
        await tester.pump(const Duration(milliseconds: 350));
        await _wait(tester, find.textContaining('QA calendar persistence'));
        expect(tester.takeException(), isNull);
      } catch (error) {
        debugPrintSynchronously('QA calendar failure: $error');
        rethrow;
      } finally {
        FlutterError.onError = previous;
      }
    },
    skip: !qaEnabled,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
