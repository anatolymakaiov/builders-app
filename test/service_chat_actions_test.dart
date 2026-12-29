import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/services/service_conversation_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/widgets/service_conversation_views.dart';
import 'package:test_app/services/service_forward_targets.dart';

typedef Row = Map<String, dynamic>;

class Meta extends Fake implements SnapshotMetadata {
  @override
  bool get isFromCache => false;
}

// The test only provides the three read-only snapshot properties the inbox uses.
// ignore: subtype_of_sealed_class
class Thread extends Fake implements QueryDocumentSnapshot<Row> {
  Thread(this.row);
  final Row row;
  @override
  String get id => 'demo';
  @override
  Row data() => row;
  @override
  SnapshotMetadata get metadata => Meta();
}

class Page extends Fake implements QuerySnapshot<Row> {
  Page(Row row) : docs = [Thread(row)];
  @override
  final List<QueryDocumentSnapshot<Row>> docs;
  @override
  SnapshotMetadata get metadata => Meta();
}

class Inbox extends ServiceConversationRepository {
  Inbox() : super('provider');
  Row row = {
    'peerName': 'Alice',
    'classification': 'request',
    'isProvider': true,
    'peerId': 'customer',
    'unread': 2,
  };
  final updates = StreamController<QuerySnapshot<Row>>.broadcast();
  final commands = <String>[];
  @override
  Stream<QuerySnapshot<Row>> allThreads() => updates.stream;
  @override
  Stream<DocumentSnapshot<Row>> preview(String id) => Stream.value(Thread(row));
  @override
  Future<void> manage(
    String id,
    String operation, {
    String? messageId,
    String? text,
    String? seenMessageId,
    String? reason,
  }) async {
    expect(id, 'demo');
    commands.add(operation);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    row = projectConversation(row, operation);
    updates.add(Page(row));
  }
}

void main() {
  testWidgets(
    'provider inbox routes real actions and counts through the callable repository',
    (t) async {
      final repo = Inbox();
      addTearDown(repo.updates.close);
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ServiceConversationInbox(
              uid: 'provider',
              provider: true,
              repository: repo,
            ),
          ),
        ),
      );
      repo.updates.add(Page(repo.row));
      await t.pumpAndSettle();
      expect(find.text('Requests (1)'), findsOneWidget);
      await t.drag(find.text('Alice'), const Offset(-180, 0));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.person_add_alt));
      await t.pump();
      expect(find.text('Clients (1)'), findsOneWidget);
      expect(find.text('Requests (0)'), findsOneWidget);
      await t.pumpAndSettle();
      await t.tap(find.text('Clients (1)'));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.more_vert));
      await t.pumpAndSettle();
      await t.tap(find.text('Archive').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Archive (1)'));
      await t.pumpAndSettle();
      await t.drag(find.text('Alice'), const Offset(-170, 0));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.unarchive_outlined));
      await t.pumpAndSettle();
      await t.tap(find.text('Clients (1)'));
      await t.pumpAndSettle();
      await t.longPress(find.text('Alice'));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.delete_outline));
      await t.pumpAndSettle();
      await t.tap(find.byType(FilledButton));
      await t.pumpAndSettle();
      expect(find.text('Clients (0)'), findsOneWidget);
      expect(repo.commands, ['client', 'archive', 'restore', 'hide']);
    },
  );
  test(
    'active employment members only, including legacy roles and nameless chats',
    () {
      for (final key in [
        'participants',
        'participantIds',
        'members',
        'userIds',
      ]) {
        final row = {
          key: ['a', 'b'],
        };
        expect(ServiceForwardTargets.available(row, 'a'), isTrue);
        expect(ServiceForwardTargets.available(row, 'c'), isFalse);
        for (final bad in [
          {
            'blockedBy': ['b'],
          },
          {
            'hiddenFor': ['a'],
          },
          {'canSendMessages': false},
          {'active': false},
          {'chatStatus': 'inactive'},
        ]) {
          expect(
            ServiceForwardTargets.available({...row, ...bad}, 'a'),
            isFalse,
          );
        }
      }
      expect(
        ServiceForwardTargets.available({
          'employerId': 'a',
          'workerId': 'b',
        }, 'b'),
        isTrue,
      );
      expect(
        ServiceForwardTargets.available({
          'participants': ['a'],
        }, 'a'),
        isFalse,
      );
    },
  );
  testWidgets(
    'card gestures take precedence over tabs and invoke the correct management actions',
    (tester) async {
      var parent = 0;
      final calls = <String>[];
      var row = <String, dynamic>{'classification': 'request'};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GestureDetector(
              onHorizontalDragEnd: (_) => parent++,
              child: StatefulBuilder(
                builder: (context, update) => Column(
                  children: [
                    if (row['hidden'] != true)
                      ConversationSwipeCard(
                        actions: conversationActions(context, row, true),
                        onAction: (op) {
                          calls.add(op);
                          update(() => row = projectConversation(row, op));
                        },
                        child: const SizedBox(
                          height: 92,
                          width: 340,
                          child: Card(child: ListTile(title: Text('Thread'))),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      for (final op in [
        'client',
        'archive',
        'restore',
        'request',
        'archive',
        'restore',
        'hide',
      ]) {
        await tester.drag(find.text('Thread'), const Offset(-160, 0));
        await tester.pumpAndSettle();
        final icon = switch (op) {
          'client' => Icons.person_add_alt,
          'request' => Icons.person_remove_outlined,
          'archive' => Icons.archive_outlined,
          'restore' => Icons.unarchive_outlined,
          _ => Icons.delete_outline,
        };
        await tester.tap(find.byIcon(icon));
        await tester.pumpAndSettle();
        expect(calls.last, op);
        expect(parent, 0);
        if (op == 'restore')
          expect(
            row['classification'],
            calls.length == 3 ? 'client' : 'request',
          );
      }
      expect(find.text('Thread'), findsNothing);
    },
  );
}
