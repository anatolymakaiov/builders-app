import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/services/address_lookup_service.dart';
import 'package:test_app/services/offer_prefill_service.dart';
import 'package:test_app/widgets/make_offer_dialog.dart';

void main() {
  testWidgets('offer shows and submits editable vacancy terms', (tester) async {
    Map<String, dynamic>? sent;
    final prefill = OfferPrefill(
      trade: 'Dryliner',
      rate: '25',
      workPeriod: '2 weeks',
      weeklyHours: '40',
      startDate: DateTime.now().add(const Duration(days: 7)),
      workStart: const TimeOfDay(hour: 7, minute: 0),
      workEnd: const TimeOfDay(hour: 17, minute: 0),
      firstDayRequirements: 'Bring CSCS card',
      address: const {
        'siteStreet': '12 High Street',
        'siteCity': 'Manchester',
        'sitePostcode': 'M1 1AA',
        'siteCountry': 'United Kingdom',
      },
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) {
          return TextButton(
            onPressed: () async {
              sent = await showDialog<Map<String, dynamic>>(
                context: context,
                builder: (_) => MakeOfferDialog(
                  prefill: prefill,
                  addressLookupService: _Lookup(),
                ),
              );
            },
            child: const Text('Open offer'),
          );
        }),
      ),
    ));
    await tester.tap(find.text('Open offer'));
    await tester.pumpAndSettle();
    final fields =
        tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields.any((field) => field.controller?.text == 'Dryliner'), isTrue);
    expect(fields.any((field) => field.controller?.text == '25'), isTrue);
    expect(find.text('07:00'), findsWidgets);
    expect(find.text('17:00'), findsWidgets);
    final rateField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.controller?.text == '25',
    );
    await tester.ensureVisible(rateField);
    await tester.enterText(rateField, '30');
    await tester.tap(find.text('Send offer'));
    await tester.pumpAndSettle();
    expect(sent, isNotNull);
    expect(sent!['trade'], 'Dryliner');
    expect(sent!['workStartTime'], '07:00');
    expect(sent!['workEndTime'], '17:00');
    expect(sent!['rate'], '30');
    expect(sent!['siteAddress'], contains('Manchester'));
    expect(sent!['firstDayRequirements'], 'Bring CSCS card');
  });

  testWidgets('vacancy date alone is enough, even with no pay or address',
      (tester) async {
    final date =
        DateUtils.dateOnly(DateTime.now().add(const Duration(days: 7)));
    final pending = await openOffer(
        tester,
        OfferPrefillService.fromSources(
          vacancy: {'startDate': date},
        ));
    final send = find.text('Send offer');
    await tester.tap(send);
    await tester.tap(send, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(pending.results, hasLength(1));
    final terms = pending.results.single!;
    expect(terms['startDateTimestamp'], date);
    for (final key in [
      'jobType',
      'rate',
      'siteAddress',
      'siteCountry',
      'workStartTime',
      'workEndTime',
      'schedule',
      'weeklyHours',
      'description'
    ]) {
      expect(terms[key], '', reason: key);
    }
  });

  testWidgets('missing date blocks send, then choosing a date is sufficient',
      (tester) async {
    final pending = await openOffer(
        tester,
        OfferPrefillService.fromSources(
          site: {'startDate': DateTime(2000)},
        ));
    await tester.tap(find.text('Send offer'));
    await tester.pumpAndSettle();
    expect(find.text('Select a start date.'), findsOneWidget);
    expect(pending.results, isEmpty);
    await tester.tap(find.text('Date').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send offer'));
    await tester.pumpAndSettle();
    expect(pending.results.single!['startDateTimestamp'], isA<DateTime>());
    expect(pending.results.single!['workStartTime'], '');
  });

  testWidgets('same-day work end before start blocks sending', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) {
        return TextButton(
          onPressed: () => showDialog<Map<String, dynamic>>(
            context: context,
            builder: (_) => MakeOfferDialog(
              prefill: OfferPrefill(
                address: const {
                  'siteStreet': '12 High Street',
                  'siteCity': 'Manchester',
                  'siteCountry': 'United Kingdom',
                },
                startDate: DateTime.now().add(const Duration(days: 7)),
                workStart: const TimeOfDay(hour: 17, minute: 0),
                workEnd: const TimeOfDay(hour: 7, minute: 0),
              ),
              addressLookupService: _Lookup(),
            ),
          ),
          child: const Text('Open offer'),
        );
      })),
    ));
    await tester.tap(find.text('Open offer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send offer'));
    await tester.pumpAndSettle();
    expect(find.text('Work end must be after work start.'), findsOneWidget);
    expect(find.text('Make offer'), findsOneWidget);
  });
}

Future<({List<Map<String, dynamic>?> results})> openOffer(
    WidgetTester tester, OfferPrefill prefill) async {
  final results = <Map<String, dynamic>?>[];
  await tester
      .pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) {
    return TextButton(
        onPressed: () async {
          results.add(await showDialog<Map<String, dynamic>>(
            context: context,
            builder: (_) => MakeOfferDialog(
                prefill: prefill, addressLookupService: _Lookup()),
          ));
        },
        child: const Text('Open offer'));
  }))));
  await tester.tap(find.text('Open offer'));
  await tester.pumpAndSettle();
  return (results: results);
}

class _Lookup extends AddressLookupService {
  @override
  String normalizePostcode(String postcode) => postcode;

  @override
  bool isValidPostcode(String postcode) => true;

  @override
  Future<List<PostalAddress>> lookupAddresses(String postcode) async => [];
}
