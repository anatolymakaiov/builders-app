import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/services/service_billing_repository.dart';
import 'package:test_app/web_app/app/service_billing_staging_options.dart';
import 'package:test_app/web_app/theme/web_theme.dart';
import 'package:test_app/widgets/service_billing_panel.dart';
import 'package:test_app/widgets/service_provider_profile_content.dart';

const basic = {
  'id': 'service_basic',
  'version': 1,
  'amountPence': 1900,
  'features': {'listing': true},
};
const professional = {
  'id': 'service_professional',
  'version': 1,
  'amountPence': 3900,
  'features': {'listing': true, 'gallery': true, 'statistics': true},
};
const featured = {
  'id': 'service_featured',
  'version': 1,
  'amountPence': 7900,
  'features': {
    'listing': true,
    'gallery': true,
    'statistics': true,
    'sponsored': true,
  },
};

Widget app(
  ServiceBillingRepository repo, {
  String locale = 'en',
  bool desktop = false,
}) => MaterialApp(
  theme: WebTheme.light,
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: SingleChildScrollView(
      child: ServiceBillingPanel(repository: repo, desktopLayout: desktop),
    ),
  ),
);

void main() {
  for (final current in [professional, featured]) {
    testWidgets('Active trial: plan actions for ' + current['id'].toString(), (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = ServiceBillingRepository(
        call: (name, payload) async {
          expect(name, 'getServiceProviderBilling');
          return {
            'status': 'trial',
            'entitled': true,
            'sandboxCheckout': true,
            'sandboxManagement': true,
            'directDebit': true,
            'canCancel': true,
            'canStart': false,
            'canChange': true,
            'currentPlan': current,
            'changeDate': '2027-02-01',
            'accessGrant': {'kind': 'trial', 'plan': current},
            'plans': [basic, professional, featured],
            'quotes': {
              for (final p in [basic, professional, featured])
                if (p['id'] != current['id'])
                  p['id']: {
                    'action': p == featured ? 'upgrade' : 'downgrade',
                    'amount': 0,
                    'review': 'quote',
                  },
            },
          };
        },
      );
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      expect(
        find.text('Upgrade'),
        current == professional ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Downgrade'),
        findsNWidgets(current == professional ? 1 : 2),
      );
      expect(find.text('Cancel subscription'), findsOneWidget);
      expect(find.text('Start free trial'), findsNothing);
      expect(find.text('Subscribe'), findsNothing);
      final action = find
          .text(current == professional ? 'Upgrade' : 'Downgrade')
          .first;
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  }
  test('only explicit checkout authorization enables Sandbox on any build', () {
    expect(ServiceBillingRepository.checkoutAvailable(null), isFalse);
    expect(
      ServiceBillingRepository.checkoutAvailable({'sandboxCheckout': true}),
      isTrue,
    );
    for (final value in [null, false, 'true']) {
      expect(
        ServiceBillingRepository.checkoutAvailable({
          'sandboxCheckout': value,
          'sandboxManagement': true,
          'sandbox': true,
        }),
        isFalse,
      );
    }
  });

  test('parallel status checks share one refresh and read status on lease conflict', () async {
    var refreshes = 0;
    final repo = ServiceBillingRepository(
      call: (name, data) async {
        if (name == 'refreshServiceProviderSandboxBilling') {
          refreshes++;
          throw FirebaseFunctionsException(code: 'aborted', message: 'busy');
        }
        expect(name, 'getServiceProviderBilling');
        return {'status': 'pending', 'mandateStatus': 'pending_submission'};
      },
    );
    final results = await Future.wait([repo.refresh(), repo.refresh()]);
    expect(refreshes, 1);
    expect(results.last['mandateStatus'], 'pending_submission');
    await repo.refresh();
    expect(refreshes, 2);
  });
  testWidgets(
    'fulfilled Direct Debit is neither cancellation nor another setup',
    (tester) async {
      final repo = ServiceBillingRepository(
        call: (_, __) async => {
          'status': 'pending',
          'sandboxManagement': true,
          'sandboxCheckout': true,
          'directDebit': true,
          'autoRenew': false,
          'canResume': true,
          'currentPlan': professional,
          'plans': [basic, professional, featured],
        },
      );
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      expect(find.textContaining('Waiting for Direct Debit'), findsOneWidget);
      expect(find.textContaining('Cancelled'), findsNothing);
      expect(find.textContaining('internal testing'), findsNothing);
      expect(find.text('Resume setup'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('Web shows all plans even when a grant prevents new checkout', (
    tester,
  ) async {
    final repo = ServiceBillingRepository(
      call: (name, data) async {
        expect(name, 'getServiceProviderBilling');
        return {
          'status': 'active',
          'entitled': true,
          'canStart': false,
          'sandboxCheckout': true,
          'plans': [basic, professional, featured],
        };
      },
    );
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    expect(find.text('Select plan'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Continue to GoCardless'), findsNothing);
  });

  testWidgets('all plan prices are visible without a dead end plan selector', (
    tester,
  ) async {
    final repo = ServiceBillingRepository(
      call: (name, data) async {
        expect(name, 'getServiceProviderBilling');
        return {
          'status': 'cancelled',
          'canStart': true,
          'sandboxCheckout': false,
          'plans': [basic, professional, featured],
        };
      },
    );
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    expect(find.text('Select plan'), findsNothing);
    for (final price in [19, 39, 79]) {
      expect(find.text('£$price / month'), findsOneWidget);
    }
  });

  testWidgets(
    'return keeps pending during a lease conflict until server confirmation',
    (tester) async {
      var refreshes = 0;
      final repo = ServiceBillingRepository(
        call: (name, data) async {
          if (name == 'refreshServiceProviderSandboxBilling') {
            if (++refreshes == 1) throw StateError('busy');
            return {
              'status': 'trial',
              'entitled': true,
              'currentPlan': basic,
              'sandboxManagement': true,
              'plans': [basic],
            };
          }
          return {
            'status': 'pending',
            'sandboxManagement': true,
            'sandboxCheckout': true,
            'plans': [basic],
            'currentPlan': basic,
          };
        },
      );
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pending'), findsOneWidget);
      expect(find.text('Trial active'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(refreshes, 2);
      expect(find.text('Trial active'), findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      expect(refreshes, 2);
    },
  );

  testWidgets(
    'authorized Web status without checkout Origin still calls hosted setup before refresh',
    (tester) async {
      final calls = <String>[];
      var started = false;
      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (
        call,
      ) async {
        expect(call.method, 'launch');
        expect(
          (call.arguments as Map)['url'],
          'https://pay-sandbox.gocardless.com/billing/test',
        );
        calls.add('launch');
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          launcher,
          null,
        ),
      );
      final repo = ServiceBillingRepository(
        call: (name, data) async {
          calls.add(name);
          if (name == 'startServiceProviderSandboxBilling') {
            expect(data['accepted'], true);
            expect(data['planId'], 'service_basic');
            started = true;
            return {
              'checkoutUrl': 'https://pay-sandbox.gocardless.com/billing/test',
            };
          }
          if (started) throw StateError('status unavailable');
          return {
            'status': 'inactive',
            'sandboxCheckout': true,
            'sandboxManagement': true,
            'sandbox': true,
            'sandboxTrialAvailable': true,
            'canStart': true,
            'plans': [basic, professional, featured],
          };
        },
      );
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start free trial').first);
      await tester.pumpAndSettle();
      expect(find.text('Confirm your subscription'), findsOneWidget);
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Continue to GoCardless'),
      );
      await tester.pumpAndSettle();
      expect(calls, [
        'getServiceProviderBilling',
        'startServiceProviderSandboxBilling',
        'launch',
        'getServiceProviderBilling',
      ]);
      expect(find.text('Open GoCardless'), findsOneWidget);
      expect(find.text('Start free trial'), findsNothing);
      expect(find.text('Trial active'), findsNothing);
    },
  );
  testWidgets('native Sandbox starts checkout and refreshes on return', (
    tester,
  ) async {
    final calls = <String>[];
    final launched = <String>[];
    var pending = false;
    final contexts = <Object?>[];
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (
      call,
    ) async {
      expect(call.method, 'launch');
      final args = call.arguments as Map;
      expect(args['useSafariVC'], false);
      expect(args['useWebView'], false);
      launched.add(args['url'] as String);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launcher,
        null,
      ),
    );
    final repo = ServiceBillingRepository(
      call: (name, data) async {
        contexts.add(data['nativeSandboxTest']);
        calls.add(name);
        if (name == 'startServiceProviderSandboxBilling') {
          expect(data['planId'], 'service_basic');
          expect(data['accepted'], true);
          pending = true;
          return {
            'checkoutUrl': 'https://pay-sandbox.gocardless.com/billing/test',
          };
        }
        final confirmed = name == 'refreshServiceProviderSandboxBilling';
        return {
          'status': confirmed
              ? 'trial'
              : pending
              ? 'pending'
              : 'inactive',
          'sandboxCheckout': true,
          'sandboxManagement': true,
          'sandboxTrialAvailable': !pending,
          'canStart': !pending,
          'entitled': confirmed,
          'plans': [basic, professional, featured],
          if (pending) 'currentPlan': basic,
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ServiceBillingPanel(repository: repo),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Start free trial'), findsNWidgets(3));
    await tester.tap(find.text('Start free trial').first);
    await tester.pumpAndSettle();
    expect(calls, ['getServiceProviderBilling']);
    expect(launched, isEmpty);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Continue to GoCardless'),
    );
    await tester.pumpAndSettle();
    expect(launched, ['https://pay-sandbox.gocardless.com/billing/test']);
    expect(find.textContaining('Pending'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(calls, [
      'getServiceProviderBilling',
      'startServiceProviderSandboxBilling',
      'getServiceProviderBilling', // Status after launching the external browser.
      // Reconcile immediately on resume without a redundant status read.
      'refreshServiceProviderSandboxBilling',
    ]);
    expect(find.text('Pending'), findsNothing);
    expect(contexts, [true, true, true, true]);
    expect(find.text('Trial active'), findsOneWidget);
  }, skip: kIsWeb);

  testWidgets(
    'missing permission shows real status and pricing, not a preference or checkout action',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final calls = <String>[];
      final repo = ServiceBillingRepository(
        call: (name, _) async {
          expect(name, 'getServiceProviderBilling');
          calls.add(name);
          return {
            'status': 'inactive',
            'canStartTrial': true,
            'plans': [basic, professional, featured],
          };
        },
      );
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      expect(find.text('Subscription status'), findsOneWidget);
      expect(find.text('No active subscription'), findsOneWidget);
      expect(find.text('Preferred plan'), findsNothing);
      expect(find.text('Start free trial'), findsNothing);
      expect(find.text('Subscribe'), findsNothing);
      expect(find.text('Directory listing'), findsNWidgets(3));
      expect(find.text('Customer reviews'), findsNWidgets(3));
      expect(find.byIcon(Icons.check), findsNWidgets(10));
      expect(calls, ['getServiceProviderBilling']);
      expect(find.text('Open GoCardless'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'active Professional fits its last benefit in aligned Web cards',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = ServiceBillingRepository(
        call: (_, __) async => {
          'status': 'active',
          'entitled': true,
          'canStart': false,
          'currentPlan': professional,
          'plans': [basic, professional, featured],
        },
      );
      for (final width in [850.0, 1302.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(app(repo, desktop: true));
        await tester.pumpAndSettle();
        final cards = find.byType(Card);
        final current = find.widgetWithText(Card, 'Current plan');
        expect(current, findsOneWidget);
        final last = find.descendant(
          of: current,
          matching: find.text('Profile statistics'),
        );
        expect(
          tester.getBottomLeft(last).dy,
          lessThan(tester.getRect(current).bottom),
        );
        expect(
          tester.getRect(current).height,
          tester.getRect(cards.first).height,
        );
        expect(
          tester.getRect(current).height,
          tester.getRect(cards.last).height,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('desktop plans and actions align horizontally', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repo = ServiceBillingRepository(
      call: (_, __) async => {
        'status': 'inactive',
        'sandboxCheckout': true,
        'canStart': true,
        'plans': [basic, professional, featured],
      },
    );
    await tester.pumpWidget(app(repo, desktop: true));
    await tester.pumpAndSettle();
    final cards = find.byType(Card);
    final actions = find.widgetWithText(FilledButton, 'Subscribe');
    expect(cards, findsNWidgets(3));
    expect(actions, findsNWidgets(3));
    expect(
      tester.getRect(cards.first).width,
      closeTo(tester.getRect(cards.last).width, 0.1),
    );
    expect(tester.getTopLeft(cards.first).dy, tester.getTopLeft(cards.last).dy);
    expect(
      tester.getBottomLeft(actions.first).dy,
      tester.getBottomLeft(actions.last).dy,
    );
    expect(tester.takeException(), isNull);
  });
  test(
    'staging Web options fail closed instead of using the production project',
    () {
      expect(webFirebaseOptions().projectId, 'builder-jobs-app');
      expect(() => webFirebaseOptions(staging: true), throwsStateError);
      expect(
        () => webFirebaseOptions(
          staging: true,
          projectId: 'builder-jobs-app',
          apiKey: 'test',
          appId: 'test',
          senderId: 'test',
          authDomain: 'demo.example',
          bucket: 'demo.example',
        ),
        throwsStateError,
      );
      const project = 'stroyka-staging';
      final fixtureKey = 'AIza${'x' * 35}';
      config({
        String? appId,
        String? senderId,
        String? authDomain,
        String? bucket,
      }) => webFirebaseOptions(
        staging: true,
        projectId: project,
        apiKey: fixtureKey,
        appId: appId ?? '1:123456789012:web:abcdef',
        senderId: senderId ?? '123456789012',
        authDomain: authDomain ?? '$project.firebaseapp.com',
        bucket: bucket ?? '$project.firebasestorage.app',
      );
      expect(config().projectId, project);
      expect(config(bucket: '$project.appspot.com').projectId, project);
      expect(
        () => config(senderId: webFirebaseOptions().messagingSenderId),
        throwsStateError,
      );
      expect(
        () => config(appId: '1:999999999999:web:abcdef'),
        throwsStateError,
      );
      expect(
        () => config(authDomain: 'other-staging.firebaseapp.com'),
        throwsStateError,
      );
      expect(
        () => config(bucket: 'other-staging.firebasestorage.app'),
        throwsStateError,
      );
    },
  );
  test('checkout URL is isolated to the GoCardless Sandbox host', () async {
    final repo = ServiceBillingRepository(
      call: (_, __) async => {
        'checkoutUrl': 'https://pay.gocardless.com/checkout',
      },
    );
    await expectLater(repo.start(basic), throwsFormatException);
  });
  testWidgets('Web setup requires acceptance and never implies activation', (
    tester,
  ) async {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launcher,
      (_) async => true,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launcher,
        null,
      ),
    );
    final submitted = <Map<String, dynamic>>[];
    final repo = ServiceBillingRepository(
      call: (name, data) async {
        if (name == 'startServiceProviderSandboxBilling') {
          submitted.add(data);
          return {'checkoutUrl': 'https://pay-sandbox.gocardless.com/billing'};
        }
        return {
          'status': submitted.isEmpty ? 'inactive' : 'pending',
          'canStart': submitted.isEmpty,
          'sandboxCheckout': true,
          'plans': [basic, professional, featured],
        };
      },
    );
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    expect(find.text('\u00a319 / month'), findsOneWidget);
    expect(find.text('\u00a339 / month'), findsOneWidget);
    expect(find.text('\u00a379 / month'), findsOneWidget);
    await tester.tap(find.text('Subscribe').first);
    await tester.pumpAndSettle();
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(OutlinedButton, 'Continue to GoCardless'),
    );
    expect(tester.widget<OutlinedButton>(confirm).onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(submitted.single, {
      if (!kIsWeb) 'nativeSandboxTest': true,
      'planId': 'service_basic',
      'version': 1,
      'accepted': true,
    });
    expect(find.textContaining('Pending'), findsOneWidget);
    expect(find.text('Open GoCardless'), findsOneWidget);
  });
  testWidgets(
    'server denial preserves pricing and cancellation without checkout or change',
    (tester) async {
      final calls = <String>[];
      final repo = ServiceBillingRepository(
        call: (name, data) async {
          calls.add(name);
          return {
            'status': name.startsWith('cancel') ? 'cancelled' : 'active',
            'sandboxCheckout': false,
            'sandboxManagement': true,
            'canStart': true,
            'canChange': true,
            'canCancel': !name.startsWith('cancel'),
            'currentPlan': basic,
            'plans': [basic, professional, featured],
          };
        },
      );
      await tester.pumpWidget(app(repo));
      await tester.pumpAndSettle();
      for (final action in [
        'Continue to GoCardless',
        'Open GoCardless',
        'Change next plan',
        'Check payment status',
      ]) {
        expect(find.text(action), findsNothing);
      }
      await tester.tap(find.text('Cancel subscription'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(OutlinedButton, 'Cancel subscription'),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, [
        'getServiceProviderBilling',
        'cancelServiceProviderSandboxBilling',
      ]);
    },
  );
  testWidgets('owner sees private saved address while public view does not', (
    tester,
  ) async {
    final data = <String, dynamic>{
      'location': {'townCity': 'Manchester'},
    };
    Widget contacts(Map<String, dynamic>? owner) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ServiceProviderContacts(data: data, owner: owner),
      ),
    );
    await tester.pumpWidget(
      contacts({
        'address': '10 Example Street',
        'townCity': 'Manchester',
        'postcode': 'M1 1AA',
      }),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('10 Example Street, Manchester, M1 1AA, United Kingdom'),
      findsOneWidget,
    );
    expect(find.text('Private — visible only to you'), findsOneWidget);
    await tester.pumpWidget(contacts(null));
    await tester.pumpAndSettle();
    expect(find.text('10 Example Street'), findsNothing);
    expect(find.text('Manchester'), findsOneWidget);
  });
  for (final locale in ['en', 'ru', 'uk', 'pl']) {
    testWidgets('billing fits 320 px in $locale', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 780);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repo = ServiceBillingRepository(
        call: (_, __) async => {
          'status': 'inactive',
          'canStart': true,
          'currentPlan': professional,
          'plans': [basic, professional, featured],
        },
      );
      await tester.pumpWidget(app(repo, locale: locale));
      await tester.pumpAndSettle();
      final s = AppLocalizations.of(
        tester.element(find.byType(ServiceBillingPanel)),
      );
      expect(find.text(s.servicesSelectPlan), findsNothing);
      expect(find.text(s.servicesStoreCheckoutUnavailable), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
