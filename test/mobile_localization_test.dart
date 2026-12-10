import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/l10n/mobile_locale.dart';
import 'package:test_app/l10n/mobile_strings.dart';
import 'package:test_app/models/job.dart';
import 'package:test_app/screens/job_list_screen.dart';
import 'package:test_app/screens/notifications_screen.dart';
import 'package:test_app/screens/post_job_screen.dart';
import 'package:test_app/services/address_lookup_service.dart';
import 'package:test_app/services/offer_prefill_service.dart';
import 'package:test_app/theme/app_profile_widgets.dart';
import 'package:test_app/widgets/make_offer_dialog.dart';
import 'package:test_app/widgets/mobile_language_menu.dart';

const labels = {
  'en': ('Jobs', 'Send offer', 'Make offer'),
  'ru': ('Вакансии', 'Отправить предложение', 'Предложить работу'),
  'uk': ('Вакансії', 'Надіслати пропозицію', 'Запропонувати роботу'),
  'pl': ('Oferty pracy', 'Wyślij ofertę', 'Złóż ofertę'),
};

void main() {
  test('all four catalogs have identical non-empty keys', () {
    Set<String>? expected;
    for (final code in labels.keys) {
      final arb = jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
          as Map<String, dynamic>;
      final keys = arb.keys.where((key) => !key.startsWith('@')).toSet();
      expected ??= keys;
      expect(keys, expected);
      for (final key in keys) {
        expect(
            arb[key], isA<String>().having((s) => s.trim(), key, isNotEmpty));
      }
    }
  });

  test(
      'local choice is restored, isolated by account, and beats legacy settings',
      () async {
    FlutterSecureStorage.setMockInitialValues({});
    final accounts = StreamController<String?>();
    final locale =
        MobileLocale(accounts: accounts.stream, initialAccount: 'worker');
    await locale.ready;
    expect(locale.value, const Locale('en'));
    await locale.select(const Locale('pl'));
    locale.migrateLegacyChoice('worker', 'ru');
    expect(locale.value, const Locale('pl'));
    accounts.add('employer');
    await Future<void>.delayed(Duration.zero);
    expect(locale.value, const Locale('en'));
    locale.migrateLegacyChoice('employer', 'uk');
    expect(locale.value, const Locale('uk'));
    accounts.add('worker');
    await Future<void>.delayed(Duration.zero);
    expect(locale.value, const Locale('pl'));
    locale.dispose();
    await accounts.close();
    final restored =
        MobileLocale(accounts: const Stream.empty(), initialAccount: 'worker');
    await restored.ready;
    expect(restored.value, const Locale('pl'));
    restored.dispose();
  });

  testWidgets(
      'flag mirrors the pencil; all four choices apply to the active route',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final locale = MobileLocale(accounts: const Stream.empty());
    await locale.ready;
    addTearDown(locale.dispose);
    final text = TextEditingController(text: 'unsaved draft');
    addTearDown(text.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MobileLocaleScope(
      controller: locale,
      child: ValueListenableBuilder<Locale>(
        valueListenable: locale,
        child: Scaffold(
            body: Column(children: [
          StroykaProfileHeader(
            title: 'ABC Construction Ltd',
            fallbackIcon: Icons.person,
            leadingHeaderAction: const MobileLanguageMenu(),
            headerControls: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                    icon: const Icon(Icons.edit_outlined), onPressed: () {})),
          ),
          TextField(controller: text),
          Builder(builder: (context) => Text(mobileStrings(context).jobs)),
        ])),
        builder: (_, value, child) => MaterialApp(
          locale: value,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: child,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final flag = find.byType(PopupMenuButton<String>);
    final pencil = find.ancestor(
        of: find.byIcon(Icons.edit_outlined),
        matching: find.byType(IconButton));
    expect(tester.getRect(flag).top, tester.getRect(pencil).top);
    expect(tester.getRect(flag).left,
        closeTo(320 - tester.getRect(pencil).right, 1));
    expect(tester.getRect(flag).height, tester.getRect(pencil).height);
    for (final code in ['ru', 'uk', 'pl', 'en']) {
      await tester.tap(flag);
      await tester.pumpAndSettle();
      for (final name in MobileLanguageMenu.languages.values) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.byIcon(Icons.check), findsOneWidget);
      await tester.tap(find.text(MobileLanguageMenu.languages[code]!));
      await tester.pumpAndSettle();
      expect(locale.value.languageCode, code);
      expect(find.text(labels[code]!.$1), findsOneWidget);
      expect(find.text('unsaved draft'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  for (final (i, code) in labels.keys.indexed) {
    testWidgets('$code: vacancy data and Smart Offer payload are unchanged',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size([320.0, 360.0, 390.0, 430.0][i], 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final date =
          DateUtils.dateOnly(DateTime.now().add(const Duration(days: 10)));
      final vacancy = Job.fromFirestore('job', {
        'title': 'Dryliner',
        'trade': 'Dryliner',
        'companyName': 'ABC Construction Ltd',
        'location': 'Manchester',
        'city': 'Manchester',
        'rate': 23,
        'jobType': 'hourly',
        'weeklyHours': '40',
        'moderationStatus': 'approved',
        'startDate': date,
      });
      await tester.pumpWidget(_app(
          code,
          JobListScreen(
            jobsStream: Stream.value([vacancy]),
            savedJobsStream: Stream.value({}),
            appliedJobsStream: Stream.value({}),
            userIdProvider: () => 'worker',
            lookupLocation: false,
          )));
      await tester.pumpAndSettle();
      for (final value in [
        labels[code]!.$1,
        'Dryliner',
        'ABC Construction Ltd',
        'Manchester',
        '£23/hour'
      ]) {
        expect(find.text(value), findsWidgets);
      }
      expect(tester.takeException(), isNull);
      Map<String, dynamic>? result;
      await tester.pumpWidget(_app(
          code,
          Scaffold(
              body: Builder(
                  builder: (context) => TextButton(
                        onPressed: () async {
                          result = await showDialog<Map<String, dynamic>>(
                              context: context,
                              builder: (_) => MakeOfferDialog(
                                    prefill: OfferPrefillService.fromSources(
                                        vacancy: {
                                          'trade': 'Dryliner',
                                          'companyName': 'ABC Construction Ltd',
                                          'rate': 23,
                                          'jobType': 'hourly',
                                          'startDate': date,
                                          'siteCity': 'Manchester',
                                          'workStartTime': '07:00',
                                          'workEndTime': '17:00',
                                          'firstDayRequirements': 'CSCS, PPE',
                                        }),
                                    addressLookupService: _Lookup(),
                                  ));
                        },
                        child: const Text('Open'),
                      )))));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text(labels[code]!.$3), findsOneWidget);
      await tester.tap(find.text(labels[code]!.$2));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result!['trade'], 'Dryliner');
      expect(result!['companyName'], 'ABC Construction Ltd');
      expect(result!['siteAddress'], 'Manchester');
      expect(result!['jobType'], 'hourly');
      expect(result!['rate'], '23');
      expect(result!['workStartTime'], '07:00');
      expect(result!['workEndTime'], '17:00');
      expect(result!['firstDayRequirements'], 'CSCS, PPE');
      expect(result!['schedule'], '');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('employer create form fits the longest labels on a 320px phone',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const titles = {
      'en': 'Post Job',
      'ru': 'Создать вакансию',
      'uk': 'Створити вакансію',
      'pl': 'Dodaj ofertę',
    };
    for (final code in titles.keys) {
      await tester.pumpWidget(_app(
          code,
          PostJobScreen(
            onJobCreated: (_) {},
            postingAccessCheck: () async {},
            addressLookupService: _Lookup(),
          )));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.text(titles[code]!)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
      'known notification titles localize, custom content stays unchanged',
      (tester) async {
    await tester.pumpWidget(_app('pl', Builder(builder: (context) {
      return Column(children: [
        Text(mobileNotificationTitle(context, {
          'type': 'offer',
          'title': 'New offer received',
        })),
        Text(mobileNotificationTitle(context, {
          'type': 'offer',
          'title': 'ABC Construction Ltd: Dryliner',
        })),
      ]);
    })));
    expect(find.text('Otrzymano nową ofertę'), findsOneWidget);
    expect(find.text('ABC Construction Ltd: Dryliner'), findsOneWidget);
  });
}

Widget _app(String code, Widget child) => MaterialApp(
      locale: Locale(code),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: child,
    );

class _Lookup extends AddressLookupService {
  @override
  String normalizePostcode(String postcode) => postcode;
  @override
  bool isValidPostcode(String postcode) => true;
  @override
  Future<List<PostalAddress>> lookupAddresses(String postcode) async => [];
}
