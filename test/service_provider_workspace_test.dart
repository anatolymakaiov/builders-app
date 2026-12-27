import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:image_picker/image_picker.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/l10n/mobile_locale.dart';
import 'package:test_app/services/service_provider_workspace.dart';
import 'package:test_app/services/service_billing_repository.dart';
import 'package:test_app/services/service_taxonomy_repository.dart';
import 'package:test_app/web_app/theme/web_theme.dart';
import 'package:test_app/web_app/shell/web_top_navigation.dart';
import 'package:test_app/widgets/mobile_language_menu.dart';
import 'package:test_app/widgets/service_provider_picker.dart';
import 'package:test_app/widgets/service_provider_workspace_view.dart';

Map<String, dynamic> entry(
  String id,
  String name,
  String root,
  String? parent, [
  String type = 'service',
]) => {
  'id': id,
  'name': name,
  'rootId': root,
  'parentId': parent,
  'type': type,
  'aliases': <String>[],
  'active': true,
  'displayOrder': 0,
};

final tax = entry('tax', 'Accounting', 'tax', null, 'category');
final self = entry('self', 'Self-employed', 'tax', 'tax', 'subcategory');
final accounts = entry('returns', 'Self Assessment', 'tax', 'self');
final ipaf = {
  ...entry('ipaf_3a', 'Mobile Vertical', 'training', 'ipaf'),
  'officialCode': 'IPAF 3a',
};

class _PhotoWorkspace extends ServiceProviderWorkspaceRepository {
  _PhotoWorkspace({required super.call, required this.photos});

  final List<Uint8List> photos;

  @override
  Future<List<XFile>> selectPhotos() async =>
      photos.map(XFile.fromData).toList();

  @override
  Future<Uint8List> preparePhoto(XFile file) => file.readAsBytes();
}

void main() {
  testWidgets(
    'editing across Info and Contacts saves only changed fields once',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var data = <String, dynamic>{
        'completed': true,
        'displayName': 'Provider',
        'providerType': 'sole_trader',
        'bio': 'Original biography',
        'townCity': 'Manchester',
        'address': '10 Example St',
        'postcode': 'M1 1AA',
        'businessEmail': 'example@example.test',
        'professionalInfo': 'Keep this text',
      };
      final writes = <Map<String, dynamic>>[];
      final repo = ServiceProviderWorkspaceRepository(
        call: (name, payload) async {
          if (name == 'listServiceProviderMedia') return {'items': []};
          if (name == 'saveServiceProviderWorkspace') {
            final fields = Map<String, dynamic>.from(payload['fields'] as Map);
            writes.add(fields);
            data = {...data, ...fields};
          }
          return data;
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ServiceProviderWorkspaceView(
            uid: 'provider',
            repository: repo,
            onSignOut: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final s = AppLocalizations.of(
        tester.element(find.byType(ServiceProviderWorkspaceView)),
      );
      await tester.tap(find.text(s.profile).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(s.editProfile));
      await tester.pumpAndSettle();
      final name = find.widgetWithText(TextField, s.servicesPublicName);
      await tester.ensureVisible(name);
      await tester.enterText(name, 'Updated Provider');
      await tester.ensureVisible(find.widgetWithText(Tab, s.contacts));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(Tab, s.contacts));
      await tester.pumpAndSettle();
      final address = find.widgetWithText(TextField, s.servicesContactAddress);
      await tester.ensureVisible(address);
      await tester.enterText(address, '20 Example St');
      expect(writes, isEmpty);
      await tester.ensureVisible(find.text(s.servicesSaveChanges));
      await tester.tap(find.text(s.servicesSaveChanges));
      await tester.pumpAndSettle();
      expect(writes.single, {
        'displayName': 'Updated Provider',
        'address': '20 Example St',
      });
      expect(data['professionalInfo'], 'Keep this text');
      expect(data['businessEmail'], 'example@example.test');
    },
  );
  testWidgets('Inactive Provider opens Billing without submitting for review', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final calls = <String>[];
    final repo = ServiceProviderWorkspaceRepository(
      call: (name, data) async {
        calls.add(name);
        if (name == 'listServiceProviderMedia') return {'items': []};
        return {
          'completed': true,
          'displayName': 'Test provider',
          'providerType': 'sole_trader',
          'publicationState': 'published',
          'publication': {'status': 'expired', 'entitled': false},
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ServiceProviderWorkspaceView(
          uid: 'provider',
          repository: repo,
          onSignOut: () async {},
          billingRepository: ServiceBillingRepository(
            call: (_, __) async => {
              'status': 'expired',
              'entitled': false,
              'plans': [],
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final s = AppLocalizations.of(
      tester.element(find.byType(ServiceProviderWorkspaceView)),
    );
    await tester.tap(find.text(s.profile).last);
    await tester.pumpAndSettle();
    expect(find.textContaining(s.servicesPublicationExpired), findsOneWidget);
    expect(find.textContaining(s.servicesPublicationActive), findsNothing);
    expect(find.text(s.servicesShowListing), findsNothing);
    expect(find.text(s.servicesGoBilling), findsNothing);
    final billing = find.text(s.billing).last;
    await tester.ensureVisible(billing);
    await tester.tap(billing);
    await tester.pumpAndSettle();
    expect(find.text(s.subscriptionStatus), findsOneWidget);
    expect(find.text(s.servicesContinueGoCardless), findsNothing);
    expect(find.textContaining(s.servicesPublicationActive), findsNothing);
    expect(calls, isNot(contains('saveServiceProviderWorkspace')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('gallery draft deduplicates and only retries failed uploads', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 950);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Uint8List photo(int red) => image.encodePng(
      image.Image(width: 1, height: 1)..setPixelRgb(0, 0, red, 0, 0),
    );
    final first = photo(100);
    final second = photo(200);
    final attempts = <String>[];
    final repo = _PhotoWorkspace(
      photos: [first, second, first],
      call: (name, data) async {
        if (name == 'listServiceProviderMedia') return {'items': []};
        if (name == 'addServiceProviderMedia') {
          final bytes = data['jpegBase64'] as String;
          attempts.add(bytes);
          if (attempts.length == 2) throw StateError('Test upload failure');
          return {'id': bytes};
        }
        expect(name, 'getServiceProviderWorkspace');
        return {'completed': true, 'providerType': 'sole_trader'};
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ServiceProviderWorkspaceView(
          uid: 'provider',
          repository: repo,
          onSignOut: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final s = AppLocalizations.of(
      tester.element(find.byType(ServiceProviderWorkspaceView)),
    );
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> choosePhotos() async {
      await tap(find.byTooltip(s.editProfile));
      await tap(find.widgetWithText(Tab, s.photos));
      await tap(find.text(s.servicesAddPhoto));
      expect(find.byTooltip(s.removePhoto), findsNWidgets(2));
      expect(attempts, isEmpty);
    }

    await tap(find.text(s.profile).last);
    await choosePhotos();
    await tap(find.text(s.cancel));
    expect(find.text(s.servicesDiscardEdits), findsOneWidget);
    await tap(find.widgetWithText(TextButton, s.cancel));
    expect(find.byTooltip(s.editProfile), findsOneWidget);
    await choosePhotos();
    await tap(find.text(s.servicesSaveChanges));
    expect(attempts, [base64Encode(first), base64Encode(second)]);
    final retry = find.widgetWithText(TextButton, s.retry);
    expect(retry, findsOneWidget);
    await tap(retry);
    expect(attempts, [
      base64Encode(first),
      base64Encode(second),
      base64Encode(second),
    ]);
    await tap(find.text(s.servicesSaveChanges));
    expect(find.byTooltip(s.editProfile), findsOneWidget);
  });

  testWidgets('Finish reports the actual missing field, not a public contact', (
    tester,
  ) async {
    var finishAttempts = 0;
    final repo = ServiceProviderWorkspaceRepository(
      call: (name, data) async {
        if (name == 'saveServiceProviderWorkspace') {
          expect(data['action'], 'complete');
          finishAttempts++;
          throw FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'Complete the profile first.',
            details: const {
              'missing': ['townCity'],
            },
          );
        }
        return {
          'step': 6,
          'revision': 4,
          'providerType': 'sole_trader',
          'completed': false,
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ServiceProviderWorkspaceView(
          uid: 'provider',
          onSignOut: () async {},
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final s = AppLocalizations.of(
      tester.element(find.byType(ServiceProviderWorkspaceView)),
    );
    await tester.tap(find.text(s.completeRegistration));
    await tester.pumpAndSettle();
    expect(finishAttempts, 1);
    expect(find.text(s.townCity), findsOneWidget);
    expect(find.text(s.servicesEditLocation), findsOneWidget);
    expect(find.text(s.servicesEnablePublicContact), findsNothing);
  });

  testWidgets('picker persists across paths, global search and removal', (
    tester,
  ) async {
    final basket = ProviderServiceBasket([]);
    final edits = <List<String>>[];
    final catalogue = ServiceTaxonomyRepository(
      accountId: () => 'provider',
      call: (_, data) async => {
        'items': switch ((data['parentId'], data['query'])) {
          (_, '3a') => [ipaf],
          ('tax', _) => [self],
          ('self', _) => [accounts],
          _ => [tax],
        },
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ServiceProviderPicker(
            catalogue: catalogue,
            basket: basket,
            save: () async {
              edits.add(basket.ids);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('catalogue-tax')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('catalogue-self')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('catalogue-returns')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3a');
    // Chrome can update the editing controller without a platform text event.
    tester.widget<TextField>(find.byType(TextField)).onChanged!('3a');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('catalogue-ipaf_3a')));
    await tester.pumpAndSettle();
    expect(basket.ids, ['returns', 'ipaf_3a']);
    expect(basket.count('tax'), 1);
    expect(basket.count('ipaf'), 1);
    final clearSearch = find.byTooltip('Clear search');
    expect(clearSearch, findsOneWidget, reason: 'search can be cleared');
    await tester.tap(clearSearch);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('catalogue-returns')),
          )
          .value,
      isTrue,
    );
    await tester.tap(find.text('View selected services (2)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selected-ipaf_3a')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('selected-returns')),
        matching: find.byTooltip('Remove service'),
      ),
    );
    await tester.pumpAndSettle();
    expect(edits, [
      ['returns'],
      ['returns', 'ipaf_3a'],
      ['ipaf_3a'],
    ]);
    basket.add(basket.values.single);
    expect(basket.ids, ['ipaf_3a']);
  });

  for (final width in [320.0, 360.0, 390.0, 430.0, 768.0, 1440.0]) {
    for (final code in ['en', 'ru', 'uk', 'pl']) {
      testWidgets('provider profile and navigation fit $width px in $code', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 860);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final repo = ServiceProviderWorkspaceRepository(
          call: (name, data) async {
            if (name == 'listServiceProviderMedia') return {'items': []};
            expect(name, 'getServiceProviderWorkspace');
            return {
              'completed': true,
              'displayName': 'Manchester Construction Training',
              'providerType': 'training_organisation',
              'publicationState': 'published',
              'publication': {
                'status': 'published',
                'entitled': true,
                'directoryVisible': true,
              },
            };
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(code),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: width >= 390 ? WebTheme.light : null,
            home: ServiceProviderWorkspaceView(
              uid: 'provider',
              onSignOut: () async {},
              repository: repo,
              webPresentation: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final s = AppLocalizations.of(
          tester.element(find.byType(ServiceProviderWorkspaceView)),
        );
        expect(find.byType(NavigationRail), findsNothing);
        expect(
          find.byType(WebTopNavigation),
          width == 1440 ? findsOneWidget : findsNothing,
        );
        expect(
          find.byType(NavigationBar),
          width == 1440 ? findsNothing : findsOneWidget,
        );
        await tester.tap(find.text(s.profile).last);
        await tester.pumpAndSettle();
        expect(
          find.textContaining(s.servicesPublicationActive),
          findsOneWidget,
        );
        expect(find.text(s.servicesHide), findsOneWidget);
        expect(find.text(s.servicesShowListing), findsNothing);
        expect(find.text(s.servicesEditContacts), findsNothing);
        expect(find.byTooltip(s.editProfile), findsOneWidget);
        await tester.tap(find.byTooltip(s.editProfile));
        await tester.pumpAndSettle();
        final contactEditor = find.widgetWithText(Tab, s.contacts);
        await tester.ensureVisible(contactEditor);
        await tester.tap(contactEditor);
        await tester.pumpAndSettle();
        expect(find.text(s.servicesShowWebsite), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('saved step resumes and profile flag changes locale', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final controller = MobileLocale(accounts: const Stream.empty());
    addTearDown(controller.dispose);
    await controller.ready;
    var stored = <String, dynamic>{
      'completed': false,
      'step': 3,
      'revision': 0,
      'providerType': 'sole_trader',
      'townCity': 'Manchester',
    };
    final repo = ServiceProviderWorkspaceRepository(
      call: (name, data) async {
        if (name == 'saveServiceProviderWorkspace') {
          expect(data['revision'], stored['revision']);
          stored = {
            ...stored,
            ...(data['fields'] as Map<String, dynamic>),
            'revision': (stored['revision'] as int) + 1,
            'step': data['step'],
          };
        }
        return stored;
      },
    );
    Widget app(String key) => MobileLocaleScope(
      controller: controller,
      child: ValueListenableBuilder<Locale>(
        valueListenable: controller,
        builder: (_, locale, __) => MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ServiceProviderWorkspaceView(
            key: ValueKey(key),
            uid: 'provider',
            repository: repo,
            onSignOut: () async {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(app('first'));
    await tester.pumpAndSettle();
    expect(find.text('Manchester'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(app('after-restart'));
    await tester.pumpAndSettle();
    expect(find.text('Business email'), findsOneWidget);
    await tester.tap(find.byType(MobileLanguageMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Polski'));
    await tester.pumpAndSettle();
    expect(controller.value, const Locale('pl'));
    final s = AppLocalizations.of(
      tester.element(find.byType(ServiceProviderWorkspaceView)),
    );
    expect(find.text(s.servicesBusinessEmail), findsOneWidget);
  });
}
