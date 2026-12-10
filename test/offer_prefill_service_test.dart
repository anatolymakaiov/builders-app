import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/services/offer_prefill_service.dart';

void main() {
  test('vacancy and site fields become an editable offer draft snapshot', () {
    final vacancy = <String, dynamic>{
      'canonicalRoleName': 'Dryliner',
      'jobType': 'hourly',
      'rate': 25,
      'duration': '2 weeks',
      'weeklyHours': '40',
      'workingDays': ['Monday', 'Tuesday'],
      'shiftPattern': 'Day shift',
      'workStartTime': '07:00',
      'workEndTime': '17:00',
      'startDateMillis': DateTime(2026, 11, 12).millisecondsSinceEpoch,
      'siteStreet': '12 High Street',
      'addressLine2': 'Gate 2',
      'siteCity': 'Manchester',
      'sitePostcode': 'M1 1AA',
      'candidateRequirements': 'Bring PPE',
      'requiredDocuments': 'CSCS card',
      'requiredQualifications': 'NVQ Level 2',
      'additionalInformation': 'Report to reception',
      'companyName': 'Example Construction',
    };
    final offer = OfferPrefillService.fromSources(vacancy: vacancy, site: {
      'inductionTime': '06:45',
      'addressLine1': 'Other street',
      'expectedEndDate': DateTime(2027, 4, 5),
    });
    expect(offer.trade, 'Dryliner');
    expect(offer.rate, '25');
    expect(offer.workPeriod, '2 weeks');
    expect(offer.weeklyHours, '40');
    expect(offer.workStart, const TimeOfDay(hour: 7, minute: 0));
    expect(offer.workEnd, const TimeOfDay(hour: 17, minute: 0));
    expect(offer.startDate, DateTime(2026, 11, 12));
    expect(offer.address['siteCity'], 'Manchester');
    expect(offer.address['siteAddress'], contains('M1 1AA'));
    expect(offer.firstDayRequirements, contains('Bring PPE'));
    expect(offer.firstDayRequirements, contains('CSCS card'));
    expect(offer.firstDayRequirements, contains('NVQ Level 2'));
    expect(offer.firstDayRequirements, contains('Induction time: 06:45'));
    expect(offer.schedule, contains('Monday, Tuesday'));
    expect(offer.schedule, contains('Day shift'));
    expect(offer.description, contains('Site expected finish: 05/04/2027'));
    expect(offer.description, contains('Report to reception'));
    expect(offer.address['siteAddress'], contains('12 High Street, Gate 2'));
    expect(offer.companyName, 'Example Construction');
    vacancy['rate'] = 50;
    expect(offer.rate, '25');
  });

  test('legacy and incomplete vacancy fields remain safe', () {
    final offer = OfferPrefillService.fromSources(
      vacancy: {'title': 'Electrician', 'siteId': 'site-1'},
      site: {
        'addressLine1': 'Site Lane',
        'city': 'Leeds',
        'startDate': DateTime(2026, 12, 1),
      },
    );
    expect(offer.trade, isNotEmpty);
    expect(offer.address['siteStreet'], 'Site Lane');
    expect(offer.startDate, DateTime(2026, 12, 1));
    expect(offer.workStart, isNull);
    expect(offer.workEnd, isNull);
    expect(offer.firstDayRequirements, isEmpty);
  });

  test('site name or city-only location does not override a full site address',
      () {
    final offer = OfferPrefillService.fromSources(
      vacancy: {
        'site': 'Tower',
        'location': 'Manchester',
        'jobType': 'price',
        'rate': 3250
      },
      site: {
        'addressLine1': '1 Site Road',
        'city': 'Manchester',
        'postcode': 'M1 1AA'
      },
      application: {'siteAddress': 'Old Street', 'jobTrade': 'Dryliner'},
    );
    expect(offer.address['siteAddress'], '1 Site Road, Manchester, M1 1AA');
    expect(offer.trade, 'Dryliner');
    expect(offer.jobType, 'price');
    expect(offer.rate, '3250');
  });
}
