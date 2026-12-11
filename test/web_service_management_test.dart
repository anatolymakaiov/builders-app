import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/web_app/admin/service_management_page.dart';

void main() {
  for (final width in [390.0, 430.0, 768.0, 1440.0]) {
    for (final locale in ['en', 'ru', 'uk', 'pl']) {
      testWidgets('Services management fits ${width}px in $locale',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 850));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final visits = <String>[];
        await tester.pumpWidget(MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ServiceManagementPage(call: (name, data) async {
            visits.add('${data['view'] ?? name}');
            return switch (data['view']) {
              'overview' => {
                  'totals': {'providers': 23, 'published': 4}
                },
              'providers' => {
                  'items': [
                    {
                      'id': 'provider_one',
                      'name': 'Example Services',
                      'status': 'pending',
                      'revision': 3,
                      'profile': {'bio': 'Example profile'},
                      'selected': [
                        {'id': 'tax_advice', 'name': 'Tax advice'}
                      ]
                    }
                  ]
                },
              _ => {'items': []},
            };
          })),
        ));
        await tester.pumpAndSettle();
        expect(find.text('23'), findsOneWidget);
        final provider = find.byKey(const ValueKey('service-admin-providers'));
        await tester.ensureVisible(provider);
        await tester.tap(provider);
        await tester.pumpAndSettle();
        expect(visits, ['overview', 'providers']);
        expect(find.text('Example Services'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
