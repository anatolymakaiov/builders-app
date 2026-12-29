import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:test_app/widgets/private_chat_media.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Private photos: tap through to render, zoom controls, page swipe and return',
    (tester) async {
      final local = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      const name = 'Open';
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChatPhotoViewer(
                        photos: [
                          (_) => Future.value(local),
                          (_) => Future.value(local),
                        ],
                        start: 0,
                        save: (_) {},
                        forward: (_) {},
                      ),
                    ),
                  ),
                  child: const Text(name),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (int i = 0; i < 4; i++) {
        final sw = Stopwatch()..start();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsWidgets);
        debugPrint(
          'PROFILE40 local-gallery-to-first-photo-us ${sw.elapsedMicroseconds}',
        );
        await tester.fling(find.byType(PageView), const Offset(-380, 0), 900);
        await tester.pumpAndSettle();
        expect(find.text('2 / 2'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text(name), findsOneWidget);
      }
    },
  );
}
