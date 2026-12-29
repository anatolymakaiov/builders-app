import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/services/service_conversation_repository.dart';
import 'package:test_app/web_app/services/web_chat_media_service.dart';
import 'package:test_app/widgets/service_conversation_views.dart';

class _Repository extends ServiceConversationRepository {
  _Repository() : super('customer');

  final sessions = StreamController<bool>();
  final sends = <Map<String, String?>>[];
  bool fail = true;

  @override
  Stream<bool> ownsSession() => sessions.stream;

  @override
  Future<String?> existingForProvider(String providerId) async => null;

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> thread(String id) =>
      const Stream.empty();
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> preview(String id) =>
      const Stream.empty();
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> messages(String id) =>
      const Stream.empty();

  @override
  Future<String> send({
    String? replyTo,
    String? id,
    String? providerId,
    String? serviceId,
    required String text,
    required String nonce,
    bool forwarded = false,
    List<WebPendingChatAttachment> attachments = const [],
  }) async {
    sends.add({
      'id': id,
      'providerId': providerId,
      'serviceId': serviceId,
      'text': text,
      'nonce': nonce,
    });
    if (fail) throw StateError('Simulated connection failure');
    return List.filled(64, 'a').join();
  }
}

void main() {
  for (final width in [360.0, 1280.0]) {
    for (final locale in ['en', 'ru', 'uk', 'pl']) {
      testWidgets(
        'Enquiry waits for Send, retries safely, and hides on account change ($width $locale)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 720);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final repo = _Repository();
          addTearDown(repo.sessions.close);
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(locale),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: ServiceConversationPage(
                uid: 'customer',
                providerId: 'provider',
                providerName: 'Training Partner',
                serviceId: 'forklift_training',
                serviceName: 'Forklift Training',
                repository: repo,
              ),
            ),
          );
          repo.sessions.add(true);
          await tester.pumpAndSettle();
          final s = AppLocalizations.of(
            tester.element(find.byType(ServiceConversationPage)),
          );
          expect(find.text('Training Partner'), findsOneWidget);
          expect(find.text('Forklift Training'), findsOneWidget);
          expect(repo.sends, isEmpty);
          await tester.tap(find.byTooltip(s.send));
          await tester.pumpAndSettle();
          expect(repo.sends, isEmpty);
          await tester.enterText(
            find.byType(TextField),
            'Hello from a customer',
          );
          await tester.tap(find.byTooltip(s.send));
          await tester.pumpAndSettle();
          expect(find.text(s.serviceChatError), findsOneWidget);
          expect(repo.sends.single['serviceId'], 'forklift_training');
          expect(repo.sends.single['providerId'], 'provider');
          repo.fail = false;
          await tester.tap(find.byTooltip(s.send));
          await tester.pump();
          expect(repo.sends.length, 2);
          expect(repo.sends[0]['nonce'], repo.sends[1]['nonce']);
          repo.sessions.add(false);
          await tester.pumpAndSettle();
          expect(find.text('Training Partner'), findsNothing);
          expect(find.byType(TextField), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
