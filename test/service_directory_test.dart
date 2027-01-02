import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/services/service_directory_repository.dart';
import 'package:test_app/services/service_taxonomy_repository.dart';
import 'package:test_app/web_app/theme/web_theme.dart';
import 'package:test_app/widgets/service_directory_page.dart';

final testCatalogue = ServiceTaxonomyRepository(
  accountId: () => 'customer',
  call: (_, data) async => {
    'items': [
      {
        'id': 'training_certification',
        'type': 'category',
        'parentId': null,
        'rootId': 'training_certification',
        'name': 'Training & Certification',
        'aliases': <String>[],
        'active': true,
        'displayOrder': 1,
      },
    ],
  },
);

Widget app(Widget home, {String locale = 'en', bool web = false}) =>
    MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: web ? WebTheme.light : null,
      home: home,
    );

const card = {
  'providerId': 'provider',
  'displayName': 'Midlands Training',
  'sponsored': true,
  'townCity': 'Birmingham',
  'distanceMiles': 4.0,
  'online': true,
  'spokenLanguages': 'English',
  'services': [
    {'id': 'ipaf_3a', 'name': 'Mobile Vertical', 'code': 'IPAF 3a'},
  ],
};

class _Repo extends ServiceDirectoryRepository {
  _Repo({this.allowed = true}) : super(call: (_, __) async => {});
  final bool allowed;
  final searches = <Map<String, dynamic>>[];
  final reports = <(String, String, String)>[];
  LatLng? current;
  String? lastPostcode;

  @override
  Future<bool> available() async => allowed;

  @override
  Future<LatLng?> position({bool requestPermission = true}) async => current;

  @override
  Future<List<DirectoryPlace>> places(String text) async => const [
    DirectoryPlace('Birmingham, West Midlands', LatLng(52.48, -1.9)),
    DirectoryPlace('Birmingham, Other Area', LatLng(52, -2)),
  ];

  @override
  Future<DirectoryPlace?> postcode(String text) async {
    lastPostcode = text;
    return const DirectoryPlace('B1 1AA', LatLng(52.47, -1.91));
  }

  @override
  Future<Map<String, dynamic>> search(
    Map<String, dynamic> filters, {
    String? cursor,
  }) async {
    searches.add({...filters, if (cursor != null) 'cursor': cursor});
    return {
      'items': [card],
      'nextCursor': cursor == null ? 'next' : null,
    };
  }

  @override
  Future<Uint8List> image(String provider, String id) async {
    expect(provider, 'provider');
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
  }

  @override
  Future<Map<String, dynamic>> profile(String id) async => {
    ...card,
    'media': {
      'logo': 'avatar',
      'cover': 'header',
      'gallery': ['photo'],
    },
    'contacts': {
      'telephone': '+44 121 123 4567',
      'businessEmail': 'contact@example.test',
      'website': 'https://example.test',
      'businessAddress': '12 High St, London',
    },
    'bio': 'Provider description.',
    'reviews': [],
  };

  @override
  Future<void> report(String provider, String reason, String note) async {
    reports.add((provider, reason, note));
  }
}

void size(WidgetTester tester, double width) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1150);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  for (final width in [320.0, 390.0]) {
    testWidgets('public header and approved gallery at $width', (tester) async {
      size(tester, width);
      await tester.pumpWidget(
        app(
          ServiceDirectoryProfilePage(
            repository: _Repo(),
            providerId: 'provider',
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['Message', 'Report provider']) {
        final action = find.byTooltip(label);
        expect(action, findsOneWidget);
        expect(tester.getSize(action).shortestSide, greaterThanOrEqualTo(44));
      }
      expect(
        tester
            .widget<CircleAvatar>(find.byType(CircleAvatar).first)
            .backgroundImage,
        isA<MemoryImage>(),
      );
      expect(find.byType(Image), findsWidgets);
      await tester.ensureVisible(find.text('Photos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Image).last);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'mobile catalogue searches automatically and prefills Advanced Search',
    (tester) async {
      size(tester, 390);
      final repo = _Repo();
      await tester.pumpWidget(
        app(
          ServiceDirectoryPage(
            repository: repo,
            catalogue: testCatalogue,
            mobileCatalogue: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Training & Certification'));
      await tester.pumpAndSettle();
      expect(repo.searches.single['categoryId'], 'training_certification');
      expect(repo.searches.single['mode'], 'online');
      expect(repo.searches.single['sort'], 'rating');
      expect(find.text('Midlands Training'), findsOneWidget);
      await tester.tap(find.byTooltip('Advanced search'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsWidgets);
      expect(
        find.widgetWithText(InputChip, 'Training & Certification'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test('only supported, non-injectable contact URIs are built', () {
    final contacts = directoryContacts({
      'telephone': '+44 (121) 123-4567',
      'businessEmail': 'contact+services@example.test',
      'website': 'https://example.test/contact',
    });
    expect(contacts[DirectoryContact.call].toString(), 'tel:+441211234567');
    expect(contacts[DirectoryContact.email]!.scheme, 'mailto');
    expect(contacts[DirectoryContact.website]!.host, 'example.test');
    expect(
      directoryContacts({
        'telephone': '1111111;123',
        'businessEmail': 'test@example.test?bcc=evil@example.test',
        'website': 'https://example.test@external.test',
      }),
      isEmpty,
    );
    for (final url in [
      'javascript:alert(1)',
      'http://example.test',
      '//example.test',
    ]) {
      expect(directoryContacts({'website': url}), isEmpty);
    }
  });

  testWidgets(
    'profile action opens an in-app route and hides it after UID changes',
    (tester) async {
      final ids = StreamController<String?>.broadcast();
      addTearDown(ids.close);
      await tester.pumpWidget(
        app(
          Scaffold(
            body: ServiceDirectoryEntry(
              uid: 'worker',
              repository: _Repo(),
              catalogue: testCatalogue,
              authIds: ids.stream,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Services'));
      await tester.pumpAndSettle();
      expect(find.byType(ServiceDirectoryPage), findsOneWidget);
      ids.add('employer');
      await tester.pumpAndSettle();
      expect(find.byType(ServiceDirectoryPage), findsNothing);
    },
  );

  testWidgets('compact profile toolbar opens Services for the current UID', (
    tester,
  ) async {
    size(tester, 320);
    final ids = StreamController<String?>.broadcast();
    addTearDown(ids.close);
    await tester.pumpWidget(
      app(
        Scaffold(
          appBar: AppBar(
            actions: [
              ServiceDirectoryEntry(
                uid: 'worker',
                iconOnly: true,
                mobileCatalogue: true,
                repository: _Repo(),
                catalogue: testCatalogue,
                authIds: ids.stream,
              ),
              for (final icon in [Icons.support, Icons.edit, Icons.logout])
                IconButton(onPressed: () {}, icon: Icon(icon)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final services = find.byTooltip('Services');
    expect(
      tester.getRect(find.byType(AppBar)).contains(tester.getCenter(services)),
      isTrue,
    );
    await tester.tap(services);
    await tester.pumpAndSettle();
    expect(find.byType(ServiceDirectoryPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    ids.add('employer');
    await tester.pumpAndSettle();
    expect(find.byType(ServiceDirectoryPage), findsNothing);
  });

  testWidgets('closed feature has no entry action', (tester) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ServiceDirectoryEntry(
            uid: 'worker',
            repository: _Repo(allowed: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Services'), findsNothing);
  });

  testWidgets(
    'denied current location allows town and postcode; origin is replaced',
    (tester) async {
      final repo = _Repo();
      size(tester, 390);
      await tester.pumpWidget(
        app(
          ServiceDirectoryPage(
            repository: repo,
            catalogue: testCatalogue,
            advancedSearch: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('In person'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use current location'));
      await tester.pumpAndSettle();
      expect(
        find.text('Location is unavailable. Enter a town or postcode.'),
        findsOneWidget,
      );
      final field = find.byType(TextField).at(1);
      await tester.enterText(field, 'Birmingham');
      await tester.tap(find.text('Find location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Birmingham, West Midlands'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find providers'));
      await tester.pumpAndSettle();
      expect(repo.searches.single['origin'], {'lat': 52.48, 'lng': -1.9});
      expect(repo.searches.single['radius'], 25);
      await tester.enterText(field, 'B1 1AA');
      tester.widget<TextField>(field).onChanged!('B1 1AA');
      await tester.tap(find.text('Find location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find providers'));
      await tester.pumpAndSettle();
      expect(repo.lastPostcode, 'B1 1AA');
      expect(repo.searches.last['origin'], {'lat': 52.47, 'lng': -1.91});
      repo.current = const LatLng(53.48, -2.24);
      await tester.tap(find.text('Use current location').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find providers'));
      await tester.pumpAndSettle();
      expect(repo.searches.last['origin'], {'lat': 53.48, 'lng': -2.24});
      await tester.ensureVisible(find.text('Load more'));
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(repo.searches.last['cursor'], 'next');
      expect(find.text('Midlands Training'), findsOneWidget);
    },
  );

  testWidgets(
    'profile opens only validated contacts and reports with a selected reason',
    (tester) async {
      final repo = _Repo();
      final opened = <Uri>[];
      final actions = <DirectoryContact>[];
      await tester.pumpWidget(
        app(
          ServiceDirectoryProfilePage(
            repository: repo,
            providerId: 'provider',
            openUrl: (uri) async {
              opened.add(uri);
              return true;
            },
            contactOpened: (id, action) {
              expect(id, 'provider');
              actions.add(action);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contacts'));
      await tester.pumpAndSettle();
      for (final label in [
        '+44 121 123 4567',
        'contact@example.test',
        'https://example.test',
        '12 High St, London',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(opened.map((uri) => uri.scheme), [
        'tel',
        'mailto',
        'https',
        'https',
      ]);
      expect(opened.last.queryParameters['query'], '12 High St, London');
      expect(actions, DirectoryContact.values);
      await tester.ensureVisible(find.byTooltip('Report provider'));
      await tester.tap(find.byTooltip('Report provider'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Incorrect contacts').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(repo.reports, [('provider', 'contacts', '')]);
    },
  );

  for (final width in [320.0, 390.0, 430.0, 768.0, 1440.0]) {
    for (final locale in ['en', 'ru', 'uk', 'pl']) {
      testWidgets('directory and sponsored results fit $width in $locale', (
        tester,
      ) async {
        size(tester, width);
        final repo = _Repo();
        await tester.pumpWidget(
          app(
            ServiceDirectoryPage(
              repository: repo,
              catalogue: testCatalogue,
              advancedSearch: true,
            ),
            locale: locale,
            web: width >= 390,
          ),
        );
        await tester.pumpAndSettle();
        final s = AppLocalizations.of(
          tester.element(find.byType(ServiceDirectoryPage)),
        );
        await tester.tap(find.text(s.servicesDirectoryFind));
        await tester.pumpAndSettle();
        expect(repo.searches.single, {'mode': 'online'});
        expect(find.text(s.servicesDirectorySponsored), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
