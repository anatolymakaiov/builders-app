import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/services/service_review_repository.dart';
import 'package:test_app/web_app/theme/web_theme.dart';
import 'package:test_app/widgets/service_review_views.dart';

Widget app(Widget body, {String locale = 'en'}) => MaterialApp(
  locale: Locale(locale),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: WebTheme.light,
  home: Scaffold(body: body),
);

const publicProfile = {
  'providerId': 'provider',
  'displayName': 'Example Provider',
  'services': [
    {'id': 'cis_tax_refunds', 'name': 'CIS Tax Refunds'},
  ],
  'reviews': [],
};

void main() {
  for (final choice in ['Publish', 'Decline']) {
    testWidgets('pending provider review: $choice and refresh', (tester) async {
      var decided = false;
      final repo = ServiceReviewRepository(call: (name, data) async {
        if (name == 'decideServiceReview') {
          expect(data, {'reviewId': 'review', 'revision': 2, 'decision': choice.toLowerCase()});
          decided = true;
          return {};
        }
        expect(name, 'listProviderServiceReviews');
        return {'count': 0, 'items': [
          if (!decided) {'reviewId':'review', 'revision':2, 'canDecide':true,
            'rating':4, 'serviceName':'Tax Refund', 'text':'Helpful advice.'},
        ]};
      });
      await tester.pumpWidget(app(SingleChildScrollView(
        child: ServiceProviderReviewsPanel(repository: repo))));
      await tester.pumpAndSettle();
      expect(find.text('Helpful advice.'), findsOneWidget);
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      expect(decided, isTrue);
      expect(find.text('Helpful advice.'), findsNothing);
    });
  }
  testWidgets('linked account cannot open the review form', (tester) async {
    final repo = ServiceReviewRepository(
      verify: () => Future.value(true),
      call: (name, data) async {
        expect(name, 'getOwnServiceReview');
        return {'relatedAccount': true};
      },
    );
    await tester.pumpWidget(
      app(
        SingleChildScrollView(
          child: ServicePublicReviews(
            repository: repo,
            profile: publicProfile,
            onChanged: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Write a review'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('linked to your account'), findsOneWidget);
  });
  testWidgets(
    'form demands service, rating and both declarations, submits unchanged text',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      final repository = ServiceReviewRepository(
        verify: () async => true,
        call: (name, data) async {
          if (name == 'submitServiceReview') calls.add(data);
          return {};
        },
      );
      await tester.pumpWidget(
        app(
          SingleChildScrollView(
            child: ServicePublicReviews(
              repository: repository,
              profile: publicProfile,
              onChanged: () {},
            ),
          ),
        ),
      );
      await tester.tap(find.text('Write a review'));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      final save = find.descendant(
        of: dialog,
        matching: find.widgetWithText(OutlinedButton, 'Save'),
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.textContaining('15–1200'), findsOneWidget);
      expect(calls,isEmpty);
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CIS Tax Refunds').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('1/5'));
      await tester.enterText(
        find.byType(TextField),
        'The course did not match the description.',
      );
      final confirmations = find.byType(CheckboxListTile);
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(confirmations.at(i));
        await tester.tap(confirmations.at(i));
        await tester.pumpAndSettle();
      }
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(calls.single, {
        'providerId': 'provider',
        'serviceId': 'cis_tax_refunds',
        'rating': 1,
        'confirmed': true,
        'noIncentive': true,
        'text': 'The course did not match the description.',
      });
    },
  );

  testWidgets(
    'provider can respond to a published review but cannot edit its rating',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      final repo = ServiceReviewRepository(
        call: (name, data) async {
          if (name == 'respondToServiceReview') {
            calls.add(data);
            return {};
          }
          return {
            'rating': 1.0,
            'count': 1,
            'items': [
              {
                'reviewId': 'review',
                'rating': 1,
                'text': 'Not as described.',
                'serviceName': 'Course',
              },
            ],
          };
        },
      );
      await tester.pumpWidget(
        app(
          SingleChildScrollView(
            child: ServiceProviderReviewsPanel(repository: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Respond to review'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Thank you for your feedback.',
      );
      await tester.pumpAndSettle();
      final submit = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(OutlinedButton, 'Respond to review'),
      );
      expect(tester.widget<OutlinedButton>(submit).onPressed, isNotNull);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(calls.single, {
        'reviewId': 'review',
        'revision': 0,
        'text': 'Thank you for your feedback.',
      });
      expect(find.text('Not as described.'), findsOneWidget);
    },
  );

  testWidgets('statistics hidden for Basic', (tester) async {
    await tester.pumpWidget(
      app(
        ServiceProviderStatsPanel(
          repository: ServiceReviewRepository(
            call: (_, __) async => {'enabled': false},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profile statistics'), findsNothing);
  });

  for (final locale in ['en', 'ru', 'uk', 'pl']) {
    testWidgets(
      'aggregate periods and review status fit a 320px screen in $locale',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 780);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final periods = <String>[];
        final repository = ServiceReviewRepository(
          call: (_, fields) async {
            periods.add(fields['period'] as String);
            return {
              'enabled': true,
              'counts': {'view': 27, 'telephone': 1},
            };
          },
        );
        await tester.pumpWidget(
          app(
            SingleChildScrollView(
              child: Column(
                children: [
                  ServiceProviderStatsPanel(repository: repository),
                  ServicePublicReviews(
                    profile: publicProfile,
                    onChanged: () {},
                  ),
                ],
              ),
            ),
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();
        final s = AppLocalizations.of(
          tester.element(find.byType(ServiceProviderStatsPanel)),
        );
        expect(find.text(s.serviceReviewViews), findsOneWidget);
        await tester.tap(find.text(s.serviceReviewMonth));
        await tester.pumpAndSettle();
        await tester.tap(find.text(s.serviceReviewAllTime));
        await tester.pumpAndSettle();
        expect(periods, ['7', '30', 'all']);
        expect(find.text(s.servicesReviewsEmpty), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
