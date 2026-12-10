import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/screens/post_job_screen.dart';
import 'package:test_app/services/address_lookup_service.dart';
import 'package:test_app/services/ask_stroyka_voice.dart';
import 'package:test_app/services/employer_vacancy_voice.dart';
import 'package:test_app/widgets/employer_vacancy_voice_sheet.dart';
import 'package:test_app/widgets/smart_job_search.dart';

const set = VacancyVoiceOperation.set;
const append = VacancyVoiceOperation.append;
const clear = VacancyVoiceOperation.clear;

class _Lookup extends AddressLookupService {
  @override
  bool isValidPostcode(String value) => isValidUkPostcode(value);
  @override
  String normalizePostcode(String value) => normalizeUkPostcode(value);
  @override
  Future<List<PostalAddress>> lookupAddresses(String postcode) async => [];
}

class _Capture implements VoiceCaptureService {
  int starts = 0;
  int stops = 0;
  int disposals = 0;
  VoicePermission allowed = VoicePermission.granted;
  Duration duration = const Duration(seconds: 3);

  @override
  Future<void> cancel() async {}
  @override
  Future<void> dispose() async => disposals++;
  @override
  Future<VoicePermission> permission({bool request = false}) async => allowed;
  @override
  Future<void> start() async => starts++;
  @override
  Future<VoiceClip?> stop() async {
    stops++;
    return VoiceClip(Uint8List(200), duration);
  }
}

class _Service implements VacancyVoiceService {
  int transcriptions = 0;
  int extractions = 0;
  bool failOnce = false;

  @override
  Future<VacancyVoicePatch> extract(String draftId, String audioId,
      VacancyTranscript transcript, String? payContext) async {
    extractions++;
    expect(transcript.text, 'Нужны драйлайнеры');
    expect(transcript.proof, 'test');
    if (failOnce && extractions == 1) throw StateError('test failure');
    return const VacancyVoicePatch(
        [VacancyVoiceChange('trade', set, 'Dryliner')], {});
  }

  @override
  Future<VacancyTranscript> transcribe(
      String draftId, String audioId, VoiceClip clip) async {
    transcriptions++;
    return (text: 'Нужны драйлайнеры', proof: 'test');
  }
}

Widget _app(Widget home, [String locale = 'en']) => MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );

Future<void> _sheet(WidgetTester tester, _Capture capture, _Service service,
    {String locale = 'en'}) async {
  await tester.pumpWidget(_app(Scaffold(body: Builder(builder: (context) {
    return TextButton(
      onPressed: () => showModalBottomSheet<VacancyVoicePatch>(
        context: context,
        isScrollControlled: true,
        builder: (_) => EmployerVacancyVoiceSheet(
          draftId: 'test',
          isCorrection: false,
          payContext: null,
          capture: capture,
          service: service,
        ),
      ),
      child: const Text('open'),
    );
  })), locale));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  test('canonical draft fills only supplied values and exposes missing data',
      () {
    final review = mergeVacancyVoicePatch(
      {'country': 'United Kingdom', 'jobType': 'hourly'},
      const VacancyVoicePatch([
        VacancyVoiceChange('trade', set, 'drywall fixer'),
        VacancyVoiceChange('city', set, 'Manchester'),
      ], {}),
    );
    expect(review.values, {'trade': 'Dryliner', 'city': 'Manchester'});
    expect(review.missing,
        containsAll(['positions', 'startDate', 'street', 'postcode', 'rate']));
  });

  test('pay and IPAF correction leaves unmentioned terms intact', () {
    final review = mergeVacancyVoicePatch(
      {
        'trade': 'Dryliner',
        'positions': '6',
        'jobType': 'hourly',
        'rate': '24',
        'duration': '3 months',
        'requirements': 'CSCS',
        'additionalInformation': 'CIS\n\nWork schedule: 07:00–17:00',
      },
      const VacancyVoicePatch([
        VacancyVoiceChange('pay', set, '25', 'hourly'),
        VacancyVoiceChange('requirements', append, 'IPAF'),
      ], {}),
    );
    expect(review.values, {'rate': '25', 'requirements': 'CSCS\n\nIPAF'});
  });

  test('schedule correction and explicit clear never erase unrelated text', () {
    final review = mergeVacancyVoicePatch(
      {
        'additionalInformation': 'CIS\n\nWork schedule: 07:00–17:00',
        'documents': 'Old'
      },
      const VacancyVoicePatch([
        VacancyVoiceChange('schedule', set, '20:00–04:00 overnight'),
        VacancyVoiceChange('documents', clear),
        VacancyVoiceChange('payNote', append, 'GBP 200 per day'),
      ], {
        'pay'
      }),
    );
    expect(review.values, {
      'documents': '',
      'additionalInformation':
          'CIS\n\nWork schedule: 20:00–04:00 overnight\n\nStated pay: GBP 200 per day',
    });
    expect(review.issues, contains('pay'));
  });

  test('owned Site respects explicitly spoken address and replaces stale parts',
      () {
    final site = VacancyVoiceSite.fromData('A', {
      'name': 'Project A',
      'addressLine1': 'New street',
      'city': 'Manchester',
      'postcode': 'M1 1AA',
    });
    const patch = VacancyVoicePatch([
      VacancyVoiceChange('site', set, 'Project A'),
      VacancyVoiceChange('postcode', set, 'm11aa'),
    ], {});
    expect(site.matchesAddress(patch.changes), isTrue);
    expect(
        site.matchesAddress([const VacancyVoiceChange('city', set, 'London')]),
        isFalse);
    final result = mergeVacancyVoicePatch(
      {
        'street': 'Old street',
        'addressLine2': 'Stale flat',
        'country': 'United Kingdom'
      },
      patch,
      site: site,
    );
    expect(result.linkedSite?.id, 'A');
    expect(result.values['street'], 'New street');
    expect(result.values['addressLine2'], '');
    expect(result.values.containsKey('country'), isFalse);
  });

  testWidgets('extraction retry uses the same transient recording',
      (tester) async {
    final capture = _Capture();
    final service = _Service()..failOnce = true;
    await _sheet(tester, capture, service);
    await tester.tap(find.text('Start recording'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Stop recording'));
    await tester.pumpAndSettle();
    expect(service.transcriptions, 1);
    expect(service.extractions, 1);
    await tester.tap(find.text('Retry form filling'));
    await tester.pumpAndSettle();
    expect(service.transcriptions, 1);
    expect(service.extractions, 2);
    expect(capture.starts, 1);
    expect(capture.stops, 1);
    expect(capture.disposals, 1);
  });

  testWidgets('automatic stop at the 180-second limit submits once',
      (tester) async {
    final capture = _Capture()..duration = vacancyVoiceLimit;
    final service = _Service();
    await _sheet(tester, capture, service);
    await tester.tap(find.text('Start recording'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 179));
    expect(service.transcriptions, 0);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(capture.stops, 1);
    expect(service.transcriptions, 1);
  });

  for (final (locale, width) in [
    ('en', 320.0),
    ('ru', 360.0),
    ('uk', 390.0),
    ('pl', 430.0)
  ]) {
    testWidgets('$locale recording controls fit at $width pixels',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 680);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final capture = _Capture();
      await _sheet(tester, capture, _Service(), locale: locale);
      final context = tester.element(find.byType(EmployerVacancyVoiceSheet));
      final s = AppLocalizations.of(context);
      expect(find.text(s.vacancyAiRecordingLimit('3:00')), findsOneWidget);
      await tester.tap(find.text(s.vacancyAiStart));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text(s.vacancyAiStop), findsOneWidget);
      await tester.tap(find.text(s.vacancyAiCancel));
      await tester.pumpAndSettle();
      expect(capture.disposals, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Post Job review can reject or apply changes without publishing',
      (tester) async {
    var calls = 0;
    final draftIds = <String>[];
    await tester.pumpWidget(_app(PostJobScreen(
      onJobCreated: (_) => fail('Voice draft must not publish'),
      postingAccessCheck: () async {},
      addressLookupService: _Lookup(),
      vacancyVoiceLauncher: (context, id, isCorrection, payContext) async {
        calls++;
        draftIds.add(id);
        return const VacancyVoicePatch([
          VacancyVoiceChange('trade', set, 'Dryliner'),
          VacancyVoiceChange('positions', set, '6'),
          VacancyVoiceChange('city', set, 'Manchester'),
        ], {});
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fill with AI'));
    await tester.pumpAndSettle();
    expect(find.text('Review changes'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final trade = find.descendant(
        of: find.byType(SmartRolePickerField),
        matching: find.byType(TextField));
    expect(tester.widget<TextField>(trade).controller!.text, isEmpty);
    await tester.tap(find.text('Fill with AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply changes'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(trade).controller!.text, 'Dryliner');
    expect(find.text('Add details with AI'), findsOneWidget);
    expect(calls, 2);
    expect(draftIds.toSet(), hasLength(1));
  });
}
