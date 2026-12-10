import '../l10n/mobile_strings.dart';
import '../l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';

import '../services/address_lookup_service.dart';
import '../services/job_start_date.dart';
import '../services/offer_prefill_service.dart';
import '../theme/app_theme.dart';
import 'mobile_numeric_time_picker.dart';
import 'stroyka_date_time_field.dart';
import 'uk_postal_address_form.dart';

class MakeOfferDialog extends StatefulWidget {
  final OfferPrefill prefill;
  final AddressLookupService? addressLookupService;
  final String recipient;

  const MakeOfferDialog({
    super.key,
    required this.prefill,
    this.addressLookupService,
    this.recipient = '',
  });

  @override
  State<MakeOfferDialog> createState() => _MakeOfferDialogState();
}

class _MakeOfferDialogState extends State<MakeOfferDialog> {
  String? jobType;
  late final TextEditingController tradeController;
  late final TextEditingController rateController;
  late final TextEditingController workPeriodController;
  late final TextEditingController weeklyHoursController;
  late final TextEditingController scheduleController;
  late final TextEditingController siteAddressController;
  late final TextEditingController siteAddressLine2Controller;
  late final TextEditingController siteAddressLine3Controller;
  late final TextEditingController siteCityController;
  late final TextEditingController siteCountyController;
  late final TextEditingController sitePostcodeController;
  late final TextEditingController siteCountryController;
  late final TextEditingController firstDayRequirementsController;
  late final TextEditingController descriptionController;
  StroykaDateTimeValue startDateTime = const StroykaDateTimeValue();
  StroykaDateTimeValue validUntil = const StroykaDateTimeValue();
  TimeOfDay? workStart;
  TimeOfDay? workEnd;
  String Function(AppLocalizations)? validationError;
  bool submitted = false;
  late final String initialAddress;

  UkPostalAddressControllers get addressControllers =>
      UkPostalAddressControllers(
        postcode: sitePostcodeController,
        addressLine1: siteAddressController,
        addressLine2: siteAddressLine2Controller,
        addressLine3: siteAddressLine3Controller,
        townCity: siteCityController,
        county: siteCountyController,
        country: siteCountryController,
      );

  @override
  void initState() {
    super.initState();
    final prefill = widget.prefill;
    final address = prefill.address;
    jobType = prefill.hasWorkFormat ? prefill.jobType : null;
    tradeController = TextEditingController(text: prefill.trade);
    rateController = TextEditingController(text: prefill.rate);
    workPeriodController = TextEditingController(text: prefill.workPeriod);
    weeklyHoursController = TextEditingController(text: prefill.weeklyHours);
    scheduleController = TextEditingController(text: prefill.schedule);
    workStart = prefill.workStart;
    workEnd = prefill.workEnd;
    final start = prefill.startDate;
    startDateTime = StroykaDateTimeValue(
        date: start != null &&
                (!prefill.usesSiteStartDate || !isHistoricalJobStartDate(start))
            ? start
            : null);
    siteAddressController = TextEditingController(
      text: address["siteStreet"]?.isNotEmpty == true
          ? address["siteStreet"]
          : address["siteAddressLine1"] ?? address['siteAddress'],
    );
    siteAddressLine2Controller = TextEditingController(
      text: address["siteAddressLine2"] ?? "",
    );
    siteAddressLine3Controller = TextEditingController(
      text: address["siteAddressLine3"] ?? "",
    );
    siteCityController = TextEditingController(
      text: address["siteCity"] ?? "",
    );
    siteCountyController = TextEditingController(
      text: address["siteCounty"] ?? "",
    );
    sitePostcodeController = TextEditingController(
      text: address["sitePostcode"] ?? "",
    );
    siteCountryController = TextEditingController(
      text: address["siteCountry"],
    );
    firstDayRequirementsController =
        TextEditingController(text: prefill.firstDayRequirements);
    descriptionController = TextEditingController(text: prefill.description);
    initialAddress = addressControllers.value().singleLine;
  }

  @override
  void dispose() {
    tradeController.dispose();
    rateController.dispose();
    workPeriodController.dispose();
    weeklyHoursController.dispose();
    scheduleController.dispose();
    siteAddressController.dispose();
    siteAddressLine2Controller.dispose();
    siteAddressLine3Controller.dispose();
    siteCityController.dispose();
    siteCountyController.dispose();
    sitePostcodeController.dispose();
    siteCountryController.dispose();
    firstDayRequirementsController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Widget offerTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      minLines: maxLines,
      maxLines: maxLines == 1 ? 1 : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const StroykaInputBorder(),
      ),
    );
  }

  void submit() {
    if (submitted) return;
    final start = startDateTime.date;
    if (start == null) {
      setState(() => validationError = (s) => s.selectStartDate);
      return;
    }
    if (isHistoricalJobStartDate(start) &&
        (widget.prefill.usesSiteStartDate ||
            !DateUtils.isSameDay(start, widget.prefill.startDate))) {
      setState(() => validationError = (s) => s.futureStartDate);
      return;
    }
    final rate = jobType == 'negotiable' ? '' : rateController.text.trim();
    final amount = double.tryParse(rate);
    if (rate.isNotEmpty &&
        (amount == null || !amount.isFinite || amount <= 0)) {
      setState(() => validationError = (s) => s.invalidRate);
      return;
    }
    if ((validUntil.date == null) != (validUntil.time == null)) {
      setState(() => validationError = (s) => s.chooseDeadline);
      return;
    }
    if (workStart != null &&
        workEnd != null &&
        workEnd!.hour * 60 + workEnd!.minute <=
            workStart!.hour * 60 + workStart!.minute) {
      setState(() => validationError = (s) => s.workEndAfterStart);
      return;
    }
    if (validUntil.dateTime != null &&
        !validUntil.dateTime!.isAfter(DateTime.now())) {
      setState(() => validationError = (s) => s.futureDeadline);
      return;
    }
    final siteAddress = addressControllers.value();
    final originalFull = widget.prefill.address['siteAddress'] ?? '';
    final actualStart = StroykaDateTimeValue(date: start, time: workStart);

    submitted = true;
    Navigator.of(context).pop({
      "trade": tradeController.text.trim(),
      "jobType": jobType ?? '',
      "rate": rate,
      "workPeriod": workPeriodController.text.trim(),
      "weeklyHours": weeklyHoursController.text.trim(),
      "schedule": scheduleController.text.trim(),
      "workStartTime":
          workStart == null ? "" : StroykaDateTimeFormat.formatTime(workStart!),
      "workEndTime":
          workEnd == null ? "" : StroykaDateTimeFormat.formatTime(workEnd!),
      "startDateTime": actualStart.displayText,
      "startDateTimestamp": actualStart.dateTime,
      "siteStreet": siteAddress.addressLine1,
      "siteAddressLine1": siteAddress.addressLine1,
      "siteAddressLine2": siteAddress.addressLine2,
      "siteAddressLine3": siteAddress.addressLine3,
      "siteCity": siteAddress.townCity,
      "sitePostcode": siteAddress.postcode,
      "siteCounty": siteAddress.county,
      "siteCountry": siteAddress.country,
      "siteAddress":
          originalFull.isNotEmpty && siteAddress.singleLine == initialAddress
              ? originalFull
              : siteAddress.singleLine,
      "firstDayRequirements": firstDayRequirementsController.text.trim(),
      "description": descriptionController.text.trim(),
      if (widget.prefill.companyName.isNotEmpty)
        'companyName': widget.prefill.companyName,
      if (widget.prefill.vacancyTitle.isNotEmpty)
        'vacancyTitle': widget.prefill.vacancyTitle,
      if (widget.recipient.isNotEmpty) 'recipientName': widget.recipient,
      "validUntil": validUntil.displayText,
      if (validUntil.dateTime != null)
        "validUntilTimestamp": validUntil.dateTime,
    });
  }

  Future<void> pickWorkTime({required bool start}) async {
    final picked = await showMobileNumericTimePicker(
      context: context,
      initialTime:
          (start ? workStart : workEnd) ?? const TimeOfDay(hour: 7, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        workStart = picked;
      } else {
        workEnd = picked;
      }
      validationError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(mobileStrings(context).makeOffer),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(mobileStrings(context).offerReviewPrompt),
              if (widget.recipient.isNotEmpty)
                Text(mobileStrings(context).offerRecipient(widget.recipient)),
              if (widget.prefill.companyName.isNotEmpty)
                Text(mobileStrings(context).labelValue(
                    mobileStrings(context).company,
                    widget.prefill.companyName)),
              if (widget.prefill.vacancyTitle.isNotEmpty)
                Text(mobileStrings(context).labelValue(
                    mobileStrings(context).vacancy,
                    widget.prefill.vacancyTitle)),
              const SizedBox(height: 12),
              StroykaDateTimeField(
                label: mobileStrings(context).startDateRequired,
                value: startDateTime,
                firstDate: prefillStartDateOrNow,
                lastDate: lastStartDate,
                requireTime: false,
                onChanged: (value) => setState(() {
                  startDateTime = value;
                  validationError = null;
                }),
              ),
              const SizedBox(height: 12),
              Text(mobileStrings(context).offerDetailsOptional,
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              offerTextField(
                  controller: tradeController,
                  label: mobileStrings(context).tradeRole),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: jobType ?? '',
                decoration: InputDecoration(
                  labelText: mobileStrings(context).workFormat,
                  hintText: mobileStrings(context).workFormatsHint,
                  border: const StroykaInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                      value: '',
                      child: Text(mobileStrings(context).notSpecified)),
                  DropdownMenuItem(
                    value: "hourly",
                    child: Text(mobileStrings(context).daywork),
                  ),
                  DropdownMenuItem(
                    value: "price",
                    child: Text(mobileStrings(context).price),
                  ),
                  DropdownMenuItem(
                    value: "negotiable",
                    child: Text(mobileStrings(context).negotiable),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => jobType = value.isEmpty ? null : value);
                },
              ),
              const SizedBox(height: 12),
              if (jobType != 'negotiable')
                offerTextField(
                  controller: rateController,
                  label: jobType == "price"
                      ? mobileStrings(context).priceGbp
                      : mobileStrings(context).rateGbp,
                  hint: jobType == "price"
                      ? mobileStrings(context).projectPrice
                      : jobType == 'hourly'
                          ? mobileStrings(context).hourlyRate
                          : mobileStrings(context).rateAmount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              const SizedBox(height: 12),
              offerTextField(
                controller: workPeriodController,
                label: mobileStrings(context).workPeriod,
                hint: mobileStrings(context).durationExample,
              ),
              const SizedBox(height: 12),
              offerTextField(
                controller: weeklyHoursController,
                label: mobileStrings(context).hoursPerWeek,
                hint: "40",
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              offerTextField(
                controller: scheduleController,
                label: mobileStrings(context).workSchedule,
                hint: mobileStrings(context).scheduleExample,
                maxLines: 3,
              ),
              ListTile(
                title: Text(mobileStrings(context).workStarts),
                subtitle: Text(workStart == null
                    ? mobileStrings(context).selectTime
                    : StroykaDateTimeFormat.formatTime(workStart!)),
                trailing: workStart == null
                    ? const Icon(Icons.schedule_outlined)
                    : IconButton(
                        tooltip: mobileStrings(context).clearWorkStart,
                        onPressed: () => setState(() {
                          workStart = null;
                          validationError = null;
                        }),
                        icon: const Icon(Icons.clear),
                      ),
                onTap: () => pickWorkTime(start: true),
              ),
              ListTile(
                title: Text(mobileStrings(context).workEnds),
                subtitle: Text(workEnd == null
                    ? mobileStrings(context).selectTime
                    : StroykaDateTimeFormat.formatTime(workEnd!)),
                trailing: workEnd == null
                    ? const Icon(Icons.schedule_outlined)
                    : IconButton(
                        tooltip: mobileStrings(context).clearWorkEnd,
                        onPressed: () => setState(() {
                          workEnd = null;
                          validationError = null;
                        }),
                        icon: const Icon(Icons.clear),
                      ),
                onTap: () => pickWorkTime(start: false),
              ),
              const SizedBox(height: 12),
              if ((widget.prefill.address['siteAddress'] ?? '').isNotEmpty &&
                  widget.prefill.address['siteAddress'] != initialAddress &&
                  widget.prefill.address['siteAddress'] !=
                      siteAddressController.text)
                Text(mobileStrings(context).labelValue(
                    mobileStrings(context).siteAddress,
                    widget.prefill.address['siteAddress']!)),
              UkPostalAddressForm(
                lookupService: widget.addressLookupService,
                controllers: addressControllers,
                postcodeLabel: mobileStrings(context).sitePostcode,
                addressLine1Label: mobileStrings(context).siteAddressLine1,
              ),
              const SizedBox(height: 12),
              offerTextField(
                controller: firstDayRequirementsController,
                label: mobileStrings(context).firstDay,
                hint: mobileStrings(context).offerRequirementsHint,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              offerTextField(
                controller: descriptionController,
                label: mobileStrings(context).offerDescription,
                hint: mobileStrings(context).offerDescriptionHint,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              StroykaDateTimeField(
                label: mobileStrings(context).offerValidUntil,
                value: validUntil,
                firstDate: DateTime.now(),
                onChanged: (value) => setState(() => validUntil = value),
              ),
              if (validUntil.date != null || validUntil.time != null)
                TextButton(
                  onPressed: () => setState(() {
                    validUntil = const StroykaDateTimeValue();
                    validationError = null;
                  }),
                  child: Text(mobileStrings(context).clearDeadline),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (validationError != null)
          Semantics(
            liveRegion: true,
            child: Text(validationError!(mobileStrings(context)),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(mobileStrings(context).cancel),
        ),
        ElevatedButton(
          onPressed: submit,
          child: Text(mobileStrings(context).sendOffer),
        ),
      ],
    );
  }

  DateTime get prefillStartDateOrNow {
    final now = DateTime.now();
    final prefilled = startDateTime.date;
    return prefilled != null && prefilled.isBefore(now) ? prefilled : now;
  }

  DateTime get lastStartDate {
    final last = DateTime(DateTime.now().year + 5);
    final selected = startDateTime.date;
    return selected != null && selected.isAfter(last) ? selected : last;
  }
}
