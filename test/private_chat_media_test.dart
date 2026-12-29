import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/widgets/private_chat_media.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';

void main() {
  test('native voice recordings contain playable PCM metadata and payload', () {
    final bytes = Uint8List.fromList([0, 1, 2, 3, 4, 5]);
    final file = voiceWave(bytes);
    expect(ascii.decode(file.take(4).toList()), 'RIFF');
    expect(ascii.decode(file.sublist(8, 16)), 'WAVEfmt ');
    expect(
      ByteData.sublistView(file).getUint32(40, Endian.little),
      bytes.length,
    );
    expect(file.sublist(44), bytes);
  });
  testWidgets(
    'private photo preview: retry, swipe, save and forward current item, close',
    (tester) async {
      final photo = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      var attempts = 0;
      int? saved, shared;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatPhotoViewer(
                      photos: [
                        (retry) async {
                          attempts++;
                          if (!retry) throw StateError('Read interrupted');
                          return photo;
                        },
                        (retry) async => photo,
                      ],
                      start: 0,
                      save: (i) => saved = i,
                      forward: (i) => shared = i,
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      await tester.fling(find.byType(PageView), const Offset(-420, 0), 900);
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, 1);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forward'));
      await tester.pumpAndSettle();
      expect(shared, 1);
      expect(find.text('Open'), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    },
  );
}
