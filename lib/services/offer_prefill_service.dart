import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'job_taxonomy_service.dart';

class OfferPrefill {
  const OfferPrefill({
    required this.address,
    this.trade = '',
    this.jobType = 'hourly',
    this.hasWorkFormat = true,
    this.rate = '',
    this.workPeriod = '',
    this.weeklyHours = '',
    this.schedule = '',
    this.startDate,
    this.workStart,
    this.workEnd,
    this.firstDayRequirements = '',
    this.description = '',
    this.companyName = '',
    this.vacancyTitle = '',
    this.usesSiteStartDate = false,
  });

  final Map<String, String> address;
  final String trade;
  final String jobType;
  final bool hasWorkFormat;
  final String rate;
  final String workPeriod;
  final String weeklyHours;
  final String schedule;
  final DateTime? startDate;
  final TimeOfDay? workStart;
  final TimeOfDay? workEnd;
  final String firstDayRequirements;
  final String description;
  final String companyName;
  final String vacancyTitle;
  final bool usesSiteStartDate;
}

class OfferPrefillService {
  OfferPrefillService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<OfferPrefill> load(Map<String, dynamic> application) async {
    Map<String, dynamic> vacancy = const {};
    Map<String, dynamic> site = const {};
    final jobId = (application['jobId'] ?? '').toString().trim();
    if (jobId.isNotEmpty) {
      try {
        final job = await _db.collection('jobs').doc(jobId).get();
        vacancy = job.data() ?? const {};
      } on FirebaseException {
        // Older applications can outlive a readable vacancy.
      }
    }
    final siteId = (vacancy['siteId'] ?? '').toString().trim();
    if (siteId.isNotEmpty) {
      try {
        final doc = await _db.collection('sites').doc(siteId).get();
        final data = doc.data();
        if (data != null &&
            data['employerContextId'] ==
                (vacancy['ownerId'] ?? application['employerId'])) {
          site = data;
        }
      } on FirebaseException {
        // The vacancy's own address still provides the offer default.
      }
    }
    return fromSources(vacancy: vacancy, site: site, application: application);
  }

  static OfferPrefill fromSources({
    Map<String, dynamic> vacancy = const {},
    Map<String, dynamic> site = const {},
    Map<String, dynamic> application = const {},
  }) {
    String pick(List<Object?> values) => values
        .map((value) => switch (value) {
              String text => text.trim(),
              num number => number.toString(),
              List items => items
                  .whereType<String>()
                  .map((text) => text.trim())
                  .where((text) => text.isNotEmpty)
                  .join(', '),
              _ => '',
            })
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');

    final street = pick([
      vacancy['siteStreet'],
      vacancy['siteAddressLine1'],
      vacancy['street'],
      vacancy['addressLine1'],
      site['addressLine1'],
      application['siteStreet'],
      application['siteAddressLine1'],
      application['street'],
    ]);
    final line2 = pick([
      vacancy['siteAddressLine2'],
      vacancy['addressLine2'],
      site['addressLine2'],
      application['siteAddressLine2'],
    ]);
    final line3 = pick([
      vacancy['siteAddressLine3'],
      vacancy['addressLine3'],
      site['addressLine3'],
      application['siteAddressLine3'],
    ]);
    final city = pick([
      vacancy['siteCity'],
      vacancy['city'],
      site['city'],
      application['siteCity'],
      application['city'],
    ]);
    final county = pick([
      vacancy['siteCounty'],
      vacancy['county'],
      site['region'],
      application['siteCounty'],
      application['county'],
    ]);
    final postcode = pick([
      vacancy['sitePostcode'],
      vacancy['postcode'],
      site['postcode'],
      application['sitePostcode'],
      application['postcode'],
    ]);
    final country = pick([
      vacancy['siteCountry'],
      vacancy['country'],
      site['country'],
      application['siteCountry'],
      application['country'],
    ]);
    final composed = [street, line2, line3, city, county, postcode, country]
        .where((part) => part.isNotEmpty)
        .join(', ');
    final siteNames = [vacancy['site'], site['name'], application['jobSite']]
        .map((value) => pick([value]).toLowerCase())
        .toSet();
    final vacancyAddress = [
      vacancy['siteAddress'],
      vacancy['fullAddress'],
    ].map((value) => pick([value])).firstWhere(
        (value) => value.isNotEmpty && !siteNames.contains(value.toLowerCase()),
        orElse: () => '');
    final legacyAddress = [
      application['siteAddress'],
      application['fullAddress'],
    ].map((value) => pick([value])).firstWhere(
        (value) => value.isNotEmpty && !siteNames.contains(value.toLowerCase()),
        orElse: () => '');
    final hasStructuredStreet = street.isNotEmpty;
    final location = pick([vacancy['location']]);
    final operationalLocation =
        siteNames.contains(location.toLowerCase()) ? '' : location;
    final fullAddress = pick(hasStructuredStreet
        ? [vacancyAddress, composed, operationalLocation, legacyAddress]
        : [vacancyAddress, operationalLocation, legacyAddress, composed]);

    final rawType = pick([vacancy['jobType'], application['jobType']]);
    final hasWorkFormat =
        const {'hourly', 'price', 'negotiable'}.contains(rawType);
    final jobType = hasWorkFormat ? rawType : 'hourly';
    final rawRate =
        vacancy['rate'] ?? application['rate'] ?? application['jobRate'];
    final amount = double.tryParse(pick([rawRate]));
    final rate =
        amount != null && amount.isFinite && amount > 0 ? pick([rawRate]) : '';
    final role = pick([
      vacancy['canonicalRoleName'],
      vacancy['roleCanonical'],
      vacancy['trade'],
      vacancy['title'],
      application['trade'],
      application['jobTrade'],
      application['jobTitle'],
    ]);
    String details(Map<String, String> entries) => entries.entries
        .where((entry) => entry.value.isNotEmpty)
        .map((entry) => '${entry.key}: ${entry.value}')
        .join('\n');
    String source(String key) =>
        pick([vacancy[key], site[key], application[key]]);
    String dateText(DateTime? date) => date == null
        ? ''
        : '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';
    final start =
        _date(vacancy['startDateMillis']) ?? _date(vacancy['startDate']);
    final siteStart = _date(site['startDate'], utcStorage: false);
    return OfferPrefill(
      address: {
        'siteStreet': street.isNotEmpty ? street : fullAddress,
        'siteAddressLine2': line2,
        'siteAddressLine3': line3,
        'siteCity': city,
        'siteCounty': county,
        'sitePostcode': postcode,
        'siteCountry': country,
        'siteAddress': fullAddress,
      },
      trade: JobTaxonomyService.canonicalFor(role),
      jobType: jobType,
      hasWorkFormat: hasWorkFormat,
      rate: jobType == 'negotiable' ? '' : rate,
      workPeriod: pick([
        vacancy['duration'],
        application['duration'],
        application['jobDuration']
      ]),
      weeklyHours: source('weeklyHours'),
      schedule: [
        source('schedule'),
        details({
          'Working days': source('workingDays'),
          'Hours per day': source('dailyHours'),
          'Shift pattern': source('shiftPattern'),
        })
      ].where((text) => text.isNotEmpty).join('\n'),
      startDate: start ?? siteStart,
      usesSiteStartDate: start == null && siteStart != null,
      workStart: _time(source('workStartTime')),
      workEnd: _time(source('workEndTime')),
      firstDayRequirements: [
        source('firstDayRequirements'),
        details({
          'Job requirements': source('candidateRequirements'),
          'Required documents': source('requiredDocuments'),
          'Tools': pick([
            source('tools'),
            source('toolsRequired'),
            source('requiredTools')
          ]),
          'Equipment': source('equipment'),
          'PPE': pick(
              [source('ppe'), source('ppeRequired'), source('requiredPpe')]),
          'CSCS requirements': source('cscsRequirements'),
          'Required certificates':
              pick([source('requiredCertificates'), source('certificates')]),
          'Required qualifications': pick(
              [source('requiredQualifications'), source('qualifications')]),
          'Licences': source('licences'),
          'Permits': source('permits'),
          'Induction':
              pick([source('inductionInformation'), source('induction')]),
          'Induction time': source('inductionTime'),
        })
      ].where((text) => text.isNotEmpty).join('\n'),
      description: details({
        'Vacancy description': pick([vacancy['description']]),
        'Responsibilities': source('responsibilities'),
        'Vacancy expected end': dateText(_date(vacancy['expectedEndDate'])),
        'Site expected finish':
            dateText(_date(site['expectedEndDate'], utcStorage: false)),
        'Additional information': source('additionalInformation'),
      }),
      companyName: pick([
        vacancy['companyName'],
        application['companyName'],
        application['employerName']
      ]),
      vacancyTitle: pick([vacancy['title'], application['jobTitle']]),
    );
  }

  static DateTime? _date(Object? value, {bool utcStorage = true}) {
    if (value is Timestamp) {
      return _date(value.millisecondsSinceEpoch, utcStorage: utcStorage);
    }
    if (value is DateTime) return DateTime(value.year, value.month, value.day);
    if (value is int && value > 0) {
      return _date(
          DateTime.fromMillisecondsSinceEpoch(value, isUtc: utcStorage));
    }
    return null;
  }

  static TimeOfDay? _time(Object? value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$')
        .firstMatch(value?.toString().trim() ?? '');
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }
}
