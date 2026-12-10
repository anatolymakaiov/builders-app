import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/services/mobile_offer_service.dart';
import 'package:test_app/services/mobile_offer_snapshot.dart';
import 'package:test_app/services/offer_acceptance_service.dart';
import 'package:test_app/web_app/pages/applications/web_offer_snapshot.dart';

void main() {
  final application = {
    'employerId': 'employer',
    'jobId': 'job',
    'workerId': 'worker',
    'status': 'pending',
  };
  final vacancy = {'ownerId': 'employer', 'moderationStatus': 'approved'};

  List<String> recipients(
          {String? uid = 'employer',
          String? role = 'employer',
          Map<String, dynamic> app = const {},
          Map<String, dynamic> job = const {},
          List<String> selected = const []}) =>
      MobileOfferService.recipientsFor(
          uid: uid,
          role: role,
          application: {...application, ...app},
          vacancy: {...vacancy, ...job},
          jobId: 'job',
          selectedWorkerIds: selected);

  test('only the linked vacancy owner with the employer role can send', () {
    expect(recipients(), ['worker']);
    expect(recipients(role: 'company'), ['worker']);
    for (final attempt in <void Function()>[
      () => recipients(uid: null),
      () => recipients(uid: 'worker'),
      () => recipients(role: 'worker'),
      () => recipients(app: {'jobId': 'other'}),
      () => recipients(job: {'ownerId': 'other'}),
      () => recipients(app: {'workerId': ''}),
    ]) {
      expect(attempt, throwsA(isA<MobileOfferException>()));
    }
  });

  test('stale/duplicate sends, closed jobs and insufficient slots are blocked',
      () {
    for (final status in ['offer_sent', 'offer_accepted', 'withdrawn']) {
      expect(() => recipients(app: {'status': status}),
          throwsA(isA<MobileOfferException>()));
    }
    expect(() => recipients(job: {'status': 'closed'}),
        throwsA(isA<MobileOfferException>()));
    final team = {
      'teamId': 'team',
      'members': ['one', 'two']
    };
    expect(() => recipients(app: team), throwsA(isA<MobileOfferException>()));
    expect(() => recipients(app: team, selected: ['outsider']),
        throwsA(isA<MobileOfferException>()));
    expect(() => recipients(app: team, selected: ['one', 'two']),
        throwsA(isA<MobileOfferException>()));
    expect(recipients(app: team, selected: ['one', 'one']), ['one']);
  });

  test('date-only snapshot is readable and has the existing acceptance shape',
      () {
    final date = DateTime(2027, 1, 12);
    final terms = {
      'startDateTime': '12/01/2027',
      'startDateTimestamp': date,
      'rate': '',
      'workStartTime': ''
    };
    final offer = MobileOfferService.snapshot(
        terms: terms, applicationId: 'app', application: application);
    terms['startDateTime'] = 'changed';
    expect(offer['startDateTimestamp'], Timestamp.fromDate(date));
    expect(offer['startDate'], '12/01/2027');
    expect(mobileOfferSnapshotRows(offer).single.value, '12/01/2027');
    expect(webOfferSnapshotRows(offer).single.value, '12/01/2027');
    expect(
        OfferAcceptanceService.applicationSlotCount(
            {...application, 'offer': offer}),
        1);
    expect(
        () => MobileOfferService.snapshot(
            terms: {}, applicationId: 'app', application: application),
        throwsA(isA<MobileOfferException>()));
  });

  test(
      'saved terms show consistently, and no vacancy is needed at display time',
      () {
    final rows = Map.fromEntries(mobileOfferSnapshotRows({
      'recipientName': 'Worker',
      'companyName': 'Company',
      'jobType': 'hourly',
      'rate': '31.50',
      'weeklyHours': '38',
      'siteStreet': '1 Site Road',
      'siteAddressLine2': 'Gate 3',
      'sitePostcode': 'M1 1AA',
      'workStartTime': '07:00',
      'workEndTime': '16:00',
      'firstDayRequirements': 'Induction: Sign in at gate',
      'description': 'Use the north entrance',
    }));
    expect(rows['Rate / price'], '\u00a331.50/hour');
    expect(rows['Hours per week'], '38');
    expect(rows['Work starts'], '07:00');
    expect(rows['Work ends'], '16:00');
    expect(rows['Site address'], '1 Site Road, Gate 3, M1 1AA');
    expect(rows['Required on first day'], contains('Sign in at gate'));
    expect(rows['Description'], 'Use the north entrance');
  });
}
