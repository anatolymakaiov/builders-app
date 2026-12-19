import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/web_app/theme/web_theme.dart';
import 'package:test_app/widgets/service_conversation_views.dart';

void main() {
  test(
    'unified chat rows retain distinct identities and newest-first ordering',
    () {
      final rows = [
        UnifiedChatRow(
          'same',
          Timestamp.fromMillisecondsSinceEpoch(1),
          service: false,
          index: 0,
        ),
        UnifiedChatRow(
          'same',
          Timestamp.fromMillisecondsSinceEpoch(3),
          service: true,
          index: 0,
        ),
        UnifiedChatRow(
          'other',
          Timestamp.fromMillisecondsSinceEpoch(2),
          service: false,
          index: 1,
        ),
      ]..sort(UnifiedChatRow.compare);
      expect(rows.map((row) => (row.id, row.service)), [
        ('same', true),
        ('other', false),
        ('same', false),
      ]);
    },
  );

  testWidgets('standard segmented control fills the reference height', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WebTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: WebToolbar.controlHeight,
              child: SegmentedButton<String>(
                style: WebToolbar.segmentStyle,
                segments: const [
                  ButtonSegment(value: 'request', label: Text('Requests')),
                  ButtonSegment(value: 'client', label: Text('Clients')),
                  ButtonSegment(value: 'archive', label: Text('Archive')),
                ],
                selected: const {'request'},
                onSelectionChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(SegmentedButton<String>)).height,
      WebToolbar.controlHeight,
    );
    expect(tester.takeException(), isNull);
  });
}
