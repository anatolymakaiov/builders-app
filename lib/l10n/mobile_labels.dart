import 'package:flutter/widgets.dart';

import '../services/application_status_utils.dart';
import '../services/job_start_date.dart';
import '../services/worker_availability_service.dart';
import 'mobile_strings.dart';

String mobileApplicationStatus(
    BuildContext context, Object? status, String role) {
  final s = mobileStrings(context);
  final fallback = ApplicationStatusUtils.getStatusDisplayLabel(status, role);
  if (s.localeName == 'en') return fallback;
  return switch (ApplicationStatusUtils.normalizeStatus(status)) {
    'pending' => s.inReview,
    'negotiation' => s.negotiation,
    'offer_sent' => role == 'employer' ? s.offerSent : s.offerReceived,
    'offer_withdrawn' => s.offerWithdrawn,
    'offer_accepted' ||
    'accepted' =>
      role == 'employer' ? s.hired : s.offerAccepted,
    'offer_rejected' => s.offerRejected,
    'rejected' => s.rejected,
    'withdrawn' => s.withdrawn,
    'inactive' => s.inactive,
    _ => fallback,
  };
}

String mobileAvailability(BuildContext context, WorkerAvailability status,
    {DateTime? from}) {
  final s = mobileStrings(context);
  return switch (status) {
    WorkerAvailability.availableNow => s.availableNow,
    WorkerAvailability.availableFrom => from == null
        ? s.availabilityDateNeeded
        : s.availableFromDate(formatJobStartDate(from)),
    WorkerAvailability.busy => s.busy,
    WorkerAvailability.notLooking => s.notLooking,
    WorkerAvailability.unknown => s.availabilityUnconfirmed,
  };
}

String mobileProfileAvailability(
    BuildContext context, Map<String, dynamic> profile) {
  final s = mobileStrings(context);
  if (s.localeName == 'en') {
    return WorkerAvailabilityService.profileLabel(profile);
  }
  final from = WorkerAvailabilityService.availableFrom(profile);
  final until = from?.subtract(const Duration(days: 1));
  final date = until == null ? '' : formatJobStartDate(until);
  return switch (profile[WorkerAvailabilityService.field]) {
    'busy' when until != null => s.busyUntil(date),
    'unavailable' => until == null ? s.unavailable : s.unavailableUntil(date),
    _ => mobileAvailability(
        context, WorkerAvailabilityService.fromProfile(profile),
        from: from),
  };
}

String mobileWorkFormat(BuildContext context, String type) {
  final s = mobileStrings(context);
  return switch (type) {
    'price' => s.price,
    'negotiable' => s.negotiable,
    '' => '',
    _ => s.daywork,
  };
}

String mobileRegistrationValidation(BuildContext context, String error) {
  final s = mobileStrings(context);
  return switch (error) {
    'Choose Worker or Employer.' => s.chooseRole,
    'Enter your first and last name.' => s.enterFullName,
    'Enter your company name.' => s.enterYourCompany,
    'Enter your profession or trade.' => s.enterProfession,
    'Enter Address Line 1, town or city, and country.' =>
      s.enterRequiredAddress,
    'Enter a valid UK postcode.' => s.validUkPostcode,
    'Enter a valid email address.' => s.validEmailAddress,
    'Enter a valid phone number.' => s.validPhoneNumber,
    'Enter a password of at least 6 characters, or choose a provider.' =>
      s.passwordOrProvider,
    'Select a trade from the list.' => s.selectTradeList,
    _ => error,
  };
}

String mobileOfferLabel(BuildContext context, String label) {
  final s = mobileStrings(context);
  return switch (label) {
    'Company' => s.company,
    'Recipient' => s.recipient,
    'Vacancy' => s.vacancy,
    'Trade / role' => s.tradeRole,
    'Work format' => s.workFormat,
    'Rate / price' => s.ratePrice,
    'Work period' => s.workPeriod,
    'Hours per week' => s.hoursPerWeek,
    'Schedule' => s.schedule,
    'Start date' => s.startDate,
    'Work starts' => s.workStarts,
    'Work ends' => s.workEnds,
    'Site address' => s.siteAddress,
    'End date' => s.endDate,
    'Tools / equipment' => s.toolsEquipment,
    'PPE' => s.ppe,
    'Certificates' => s.certificates,
    'Qualifications' => s.qualifications,
    'Licences' => s.licences,
    'Permits' => s.permits,
    'Induction' => s.induction,
    'Induction time' => s.inductionTime,
    'Required on first day' => s.firstDay,
    'Description' => s.description,
    'Valid until' => s.validUntil,
    _ => label,
  };
}
