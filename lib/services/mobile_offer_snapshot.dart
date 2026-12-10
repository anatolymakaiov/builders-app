import 'package:cloud_firestore/cloud_firestore.dart';

import '../widgets/stroyka_date_time_field.dart';

List<MapEntry<String, String>> mobileOfferSnapshotRows(
    Map<String, dynamic> offer) {
  String value(List<String> keys) {
    for (final key in keys) {
      final text = switch (offer[key]) {
        Timestamp timestamp =>
          StroykaDateTimeFormat.formatDate(timestamp.toDate()),
        List items => items.whereType<String>().join(', '),
        final Object item => item.toString().trim(),
        null => '',
      };
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  final address = value(['siteAddress', 'fullAddress']);
  final rate = value(['rate']);
  final payUnit = switch (offer['jobType']) {
    'hourly' => '/hour',
    'price' => ' total',
    _ => '',
  };
  final rows = <String, String>{
    'Company': value(['companyName']),
    'Recipient': value(['recipientName', 'selectedWorkerNames']),
    'Vacancy': value(['vacancyTitle']),
    'Trade / role': value(['trade']),
    'Work format': value(['workFormat', 'jobType']),
    'Rate / price': rate.isEmpty ? '' : '\u00a3$rate$payUnit',
    'Work period': value(['workPeriod', 'duration']),
    'Hours per week': value(['weeklyHours']),
    'Schedule': value(['schedule']),
    'Start date': value(['startDateTime', 'startDate', 'startDateTimestamp']),
    'Work starts': value(['workStartTime']),
    'Work ends': value(['workEndTime']),
    'Site address': address.isNotEmpty
        ? address
        : [
            value(['siteStreet', 'siteAddressLine1']),
            value(['siteAddressLine2']),
            value(['siteAddressLine3']),
            value(['siteCity']),
            value(['siteCounty']),
            value(['sitePostcode']),
            value(['siteCountry']),
          ].where((part) => part.isNotEmpty).join(', '),
    'End date': value(['endDate', 'endDateTime']),
    'Tools / equipment': value(['tools', 'toolsRequired', 'requiredTools']),
    'PPE': value(['ppe', 'ppeRequired', 'requiredPpe']),
    'Certificates': value(['certificates', 'requiredCertificates']),
    'Qualifications': value(['qualifications', 'requiredQualifications']),
    'Licences': value(['licences']),
    'Permits': value(['permits']),
    'Induction': value(['induction', 'inductionInformation']),
    'Induction time': value(['inductionTime']),
    'Required on first day': value(['firstDayRequirements']),
    'Description': value(['description', 'message']),
    'Valid until': value(['validUntil', 'validUntilTimestamp']),
  };
  return rows.entries
      .where((row) => row.value.isNotEmpty)
      .toList(growable: false);
}
