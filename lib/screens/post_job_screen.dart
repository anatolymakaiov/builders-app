import '../l10n/mobile_strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

import '../models/job.dart';
import '../services/address_lookup_service.dart';
import '../services/billing_service.dart';
import '../services/employer_vacancy_voice.dart';
import '../services/job_taxonomy_service.dart';
import '../services/job_start_date.dart';
import '../services/moderation_hold_service.dart';
import '../services/stroyka_action_feedback.dart';
import '../services/vacancy_import_service.dart';
import '../theme/stroyka_background.dart';
import '../widgets/smart_job_search.dart';
import '../widgets/uk_postal_address_form.dart';
import '../widgets/employer_field_dictation_sheet.dart';
import '../widgets/employer_vacancy_voice_sheet.dart';
import 'employer_profile_screen.dart';
import 'vacancy_import_preview_screen.dart';

class PostJobScreen extends StatefulWidget {
  final Function(dynamic) onJobCreated;

  /// 🔥 NEW: edit mode
  final Job? existingJob;
  final Future<void> Function()? postingAccessCheck;
  final Future<String?> Function(BuildContext, String)? dictationLauncher;
  final AddressLookupService? addressLookupService;
  final Future<VacancyVoicePatch?> Function(
      BuildContext, String, bool, String?)? vacancyVoiceLauncher;

  const PostJobScreen({
    super.key,
    required this.onJobCreated,
    this.existingJob,
    this.postingAccessCheck,
    this.dictationLauncher,
    this.addressLookupService,
    this.vacancyVoiceLauncher,
  });

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final positionsController = TextEditingController();
  final durationController = TextEditingController();
  final weeklyHoursController = TextEditingController();
  final streetController = TextEditingController();
  final addressLine2Controller = TextEditingController();
  final addressLine3Controller = TextEditingController();
  final cityController = TextEditingController();
  final countyController = TextEditingController();
  final postcodeController = TextEditingController();
  final countryController = TextEditingController(text: "United Kingdom");
  final rateController = TextEditingController();
  final descriptionController = TextEditingController();
  final responsibilitiesController = TextEditingController();
  final candidateRequirementsController = TextEditingController();
  final requiredDocumentsController = TextEditingController();
  final additionalInformationController = TextEditingController();
  final siteController = TextEditingController();

  bool loading = false;
  bool pickingPhotos = false;
  bool importingVacancy = false;
  bool checkingPostingAccess = false;
  String? postingAccessMessage;
  bool postingAccessLimited = false;
  double? postcodeLatitude;
  double? postcodeLongitude;
  DateTime? selectedStartDate;

  String jobType = "hourly";
  String selectedTrade = '';
  bool tradeWasSelected = false;
  String? _vacancyVoiceDraftId;
  bool _usingVacancyVoice = false;
  bool _appliedVacancyVoice = false;
  int _voiceTradeRevision = 0;
  int _voicePayRevision = 0;
  VacancyVoiceSite? _voiceSite;
  bool _unlinkVoiceSite = false;
  List<String> _voiceMissing = const [];
  bool _voiceChangedAddress = false;
  ({String format, String rate})? _unresolvedVoicePay;

  List<File> jobPhotos = [];
  List<String> existingPhotos = [];

  final picker = ImagePicker();

  Map<String, TextEditingController> get _voiceControllers => {
        'site': siteController,
        'positions': positionsController,
        'duration': durationController,
        'weeklyHours': weeklyHoursController,
        'street': streetController,
        'addressLine2': addressLine2Controller,
        'addressLine3': addressLine3Controller,
        'city': cityController,
        'county': countyController,
        'postcode': postcodeController,
        'country': countryController,
        'rate': rateController,
        'description': descriptionController,
        'responsibilities': responsibilitiesController,
        'requirements': candidateRequirementsController,
        'documents': requiredDocumentsController,
        'additionalInformation': additionalInformationController,
      };

  Map<String, String> _voiceSnapshot() => {
        for (final entry in _voiceControllers.entries)
          entry.key: entry.value.text,
        'trade': selectedTrade,
        'jobType': jobType,
        'startDate':
            selectedStartDate?.toIso8601String().split('T').first ?? '',
      };

  List<String> _missingVacancyVoiceFields() => [
        if (!tradeWasSelected) 'trade',
        if ((int.tryParse(positionsController.text.trim()) ?? 0) <= 0)
          'positions',
        if (streetController.text.trim().isEmpty) 'street',
        if (cityController.text.trim().isEmpty) 'city',
        if (!addressLookupService.isValidPostcode(
            addressLookupService.normalizePostcode(postcodeController.text)))
          'postcode',
        if (countryController.text.trim().isEmpty) 'country',
        if (widget.existingJob == null && selectedStartDate == null)
          'startDate',
        if ((jobType != 'negotiable' && !_hasVoicePay) ||
            _unresolvedVoicePay ==
                (format: jobType, rate: rateController.text.trim()))
          'rate',
      ];

  bool get _hasVoicePay {
    final value = double.tryParse(rateController.text.trim());
    return value != null && value.isFinite && value > 0;
  }

  String _reviewedVoiceSiteId() {
    final site = _voiceSite;
    if (site == null ||
        vacancySiteKey(site.name) != vacancySiteKey(siteController.text)) {
      return '';
    }
    final fields = _voiceControllers;
    final matches = site.matchesAddress([
      for (final key in vacancyVoiceAddressFields)
        if (key != 'country' || site.address[key]?.isNotEmpty == true)
          VacancyVoiceChange(key, VacancyVoiceOperation.set, fields[key]!.text),
    ]);
    return matches ? site.id : '';
  }

  String _voiceLabel(String field) {
    final s = mobileStrings(context);
    return switch (field) {
      'trade' => s.tradeRole,
      'site' => s.site,
      'positions' => s.workersNeeded,
      'duration' => s.durationField,
      'weeklyHours' => s.hoursPerWeek,
      'street' => s.addressLine1,
      'addressLine2' => s.vacancyAiAddressLine2,
      'addressLine3' => s.vacancyAiAddressLine3,
      'city' => s.townCity,
      'county' => s.vacancyAiCounty,
      'postcode' => s.postcode,
      'country' => s.country,
      'startDate' => s.expectedStartDate,
      'jobType' => s.workFormat,
      'rate' || 'pay' => s.rateGbp,
      'description' => s.description,
      'responsibilities' => s.responsibilities,
      'requirements' => s.candidateRequirements,
      'documents' => s.requiredDocuments,
      'schedule' => s.workSchedule,
      'details' => s.vacancyAiDetails,
      _ => s.additionalInformation,
    };
  }

  Future<({VacancyVoiceSite? site, bool unresolved, bool cancelled})>
      _resolveVoiceSite(String? uid, VacancyVoicePatch patch) async {
    final spoken = patch.changes
        .where((change) =>
            change.field == 'site' &&
            change.operation == VacancyVoiceOperation.set)
        .firstOrNull;
    if (spoken == null) {
      return (site: null, unresolved: false, cancelled: false);
    }
    if (uid == null) return (site: null, unresolved: true, cancelled: false);
    try {
      final result = await FirebaseFirestore.instance
          .collection('sites')
          .where('employerContextId', isEqualTo: uid)
          .get();
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) {
        return (site: null, unresolved: true, cancelled: true);
      }
      final matches = result.docs
          .where((doc) => (doc.data()['status'] ?? 'active') == 'active')
          .map((doc) => VacancyVoiceSite.fromData(doc.id, doc.data()))
          .where((site) =>
              vacancySiteKey(site.name) == vacancySiteKey(spoken.value!))
          .where((site) => site.matchesAddress(patch.changes))
          .toList();
      if (matches.length == 1) {
        return (site: matches.single, unresolved: false, cancelled: false);
      }
      if (matches.isEmpty) {
        return (site: null, unresolved: true, cancelled: false);
      }
      final s = mobileStrings(context);
      final selected = await showDialog<VacancyVoiceSite>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text(s.vacancyAiChooseSite),
          children: [
            for (final site in matches)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, site),
                child: Text([
                  site.name,
                  ...site.address.values.where((part) => part.isNotEmpty)
                ].join(', ')),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(s.vacancyAiCancel),
            ),
          ],
        ),
      );
      return (site: selected, unresolved: false, cancelled: selected == null);
    } catch (_) {
      return (site: null, unresolved: true, cancelled: false);
    }
  }

  Future<void> _fillWithVacancyVoice() async {
    if (_usingVacancyVoice || kIsWeb) return;
    final launcher = widget.vacancyVoiceLauncher;
    final uid =
        launcher == null ? FirebaseAuth.instance.currentUser?.uid : null;
    if (launcher == null && uid == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _usingVacancyVoice = true);
    bool sameAccount() =>
        launcher != null || FirebaseAuth.instance.currentUser?.uid == uid;
    try {
      final draftId = _vacancyVoiceDraftId ??= vacancyVoiceId();
      final correction = _appliedVacancyVoice || widget.existingJob != null;
      final payContext = _hasVoicePay
          ? switch (jobType) {
              'hourly' => 'hourly',
              'price' => 'project',
              _ => null
            }
          : null;
      final VacancyVoicePatch? patch;
      if (launcher != null) {
        patch = await launcher(context, draftId, correction, payContext);
      } else {
        patch = await showModalBottomSheet<VacancyVoicePatch>(
          context: context,
          isScrollControlled: true,
          builder: (_) => EmployerVacancyVoiceSheet(
            draftId: draftId,
            isCorrection: correction,
            payContext: payContext,
            employerUid: uid,
          ),
        );
      }
      if (!mounted || !sameAccount() || patch == null) return;
      final resolution = await _resolveVoiceSite(uid, patch);
      if (!mounted || !sameAccount() || resolution.cancelled) return;
      final before = _voiceSnapshot();
      final review = mergeVacancyVoicePatch(before, patch,
          site: resolution.site, unresolvedSite: resolution.unresolved);
      final accepted = await _reviewVacancyVoice(before, review);
      if (!mounted || !sameAccount() || !accepted) return;
      setState(() {
        for (final entry in review.values.entries) {
          switch (entry.key) {
            case 'trade':
              selectedTrade = entry.value;
              tradeWasSelected = selectedTrade.isNotEmpty;
              _voiceTradeRevision++;
            case 'startDate':
              selectedStartDate = DateTime.tryParse(entry.value);
            case 'jobType':
              jobType = entry.value;
              _voicePayRevision++;
            default:
              _voiceControllers[entry.key]?.text = entry.value;
          }
        }
        if (vacancyVoiceAddressFields.any(review.values.containsKey)) {
          postcodeLatitude = null;
          postcodeLongitude = null;
          _voiceChangedAddress = true;
        }
        if (review.linkedSite != null || review.unlinkSite) {
          _voiceSite = review.linkedSite;
          _unlinkVoiceSite = review.unlinkSite;
        }
        if (review.issues.contains('pay')) {
          _unresolvedVoicePay =
              (format: jobType, rate: rateController.text.trim());
        } else if (review.values.containsKey('rate') ||
            review.values.containsKey('jobType')) {
          _unresolvedVoicePay = null;
        }
        _appliedVacancyVoice = true;
        _voiceMissing = _missingVacancyVoiceFields();
      });
    } catch (_) {
      if (mounted && sameAccount()) {
        showValidationMessage(mobileStrings(context).vacancyAiExtractionFailed);
      }
    } finally {
      if (mounted) setState(() => _usingVacancyVoice = false);
    }
  }

  Future<bool> _reviewVacancyVoice(
      Map<String, String> before, VacancyVoiceReview review) async {
    final s = mobileStrings(context);
    String display(String field, String value) {
      if (value.isEmpty) return s.vacancyAiEmptyValue;
      if (field == 'jobType') {
        return switch (value) {
          'hourly' => s.daywork,
          'price' => s.price,
          'negotiable' => s.negotiable,
          _ => value,
        };
      }
      return value;
    }

    final hasChanges = review.values.isNotEmpty ||
        (review.linkedSite != null &&
            review.linkedSite!.id !=
                (_voiceSite?.id ?? widget.existingJob?.siteId));
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(s.vacancyAiReview),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!hasChanges) Text(s.vacancyAiNoChanges),
                if (review.issues.isNotEmpty)
                  Text(s.vacancyAiCheck(
                      review.issues.map(_voiceLabel).join(', '))),
                if (review.missing.isNotEmpty)
                  Text(s.vacancyAiMissing(
                      review.missing.map(_voiceLabel).join(', '))),
                if (review.linkedSite != null)
                  Text(s.vacancyAiLinkedSite(review.linkedSite!.name)),
                if (review.unlinkSite &&
                    (_voiceSite?.id ?? widget.existingJob?.siteId ?? '')
                        .isNotEmpty)
                  Text(s.vacancyAiUnlinkedSite),
                for (final entry in review.values.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_voiceLabel(entry.key),
                            style: Theme.of(context).textTheme.labelLarge),
                        if ((before[entry.key] ?? '').isNotEmpty)
                          Text(s.vacancyAiBefore(
                              display(entry.key, before[entry.key]!))),
                        Text(display(entry.key, entry.value)),
                      ],
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(s.vacancyAiCancel)),
              if (hasChanges)
                FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: Text(s.vacancyAiApply)),
            ],
          ),
        ) ??
        false;
  }

  @override
  void initState() {
    super.initState();
    addressLookupService =
        widget.addressLookupService ?? IdealPostcodesAddressLookupService();

    if (widget.existingJob == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) checkPostingAccess();
      });
    }

    /// 🔥 ЕСЛИ EDIT MODE
    if (widget.existingJob != null) {
      final job = widget.existingJob!;

      positionsController.text = job.positions.toString();
      siteController.text = job.site;
      durationController.text = job.duration;
      weeklyHoursController.text = job.weeklyHours;
      selectedStartDate =
          job.startDate == null ? null : jobDateOnly(job.startDate!);
      streetController.text = job.street;
      addressLine2Controller.text = job.addressLine2;
      addressLine3Controller.text = job.addressLine3;
      cityController.text = job.city;
      countyController.text = job.county;
      postcodeController.text = job.postcode;
      countryController.text = job.country;
      rateController.text = job.rate.toString();

      descriptionController.text = job.description;
      responsibilitiesController.text = job.responsibilities;
      candidateRequirementsController.text = job.candidateRequirements;
      requiredDocumentsController.text = job.requiredDocuments;
      additionalInformationController.text = job.additionalInformation;

      selectedTrade = JobTaxonomyService.canonicalFor(
        job.canonicalRoleId.isNotEmpty
            ? job.canonicalRoleId
            : (job.trade.isNotEmpty ? job.trade : job.title),
      );
      tradeWasSelected = JobTaxonomyService.roleFor(selectedTrade) != null;
      jobType = job.jobType;

      existingPhotos = job.photos;
    }
  }

  Future<void> checkPostingAccess() async {
    final userId = widget.postingAccessCheck == null
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
    if ((userId == null && widget.postingAccessCheck == null) ||
        checkingPostingAccess) {
      return;
    }
    setState(() {
      checkingPostingAccess = true;
      postingAccessMessage = null;
    });
    String? message;
    var limited = false;
    try {
      if (widget.postingAccessCheck != null) {
        await widget.postingAccessCheck!();
      } else {
        await BillingService().assertEmployerCanPost(userId!);
      }
    } on BillingLimitException catch (error) {
      message = error.message;
      limited = true;
    } catch (_) {
      message = 'Could not check your posting access. Retry the check.';
    }
    if (!mounted) return;
    setState(() {
      checkingPostingAccess = false;
      postingAccessMessage = message;
      postingAccessLimited = limited;
    });
  }

  Future<void> dictateInto(
      String name, TextEditingController controller) async {
    if (loading) return;
    final request = widget.dictationLauncher?.call(context, name) ??
        showEmployerFieldDictation(context, fieldName: name);
    final spoken = await request;
    if (!mounted || spoken == null) return;
    controller.text = appendDictation(controller.text, spoken);
    controller.selection =
        TextSelection.collapsed(offset: controller.text.length);
  }

  Widget dictationField({
    required String label,
    required TextEditingController controller,
    required int maxLines,
    String? hintText,
  }) =>
      TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
          suffixIcon: IconButton(
            tooltip: mobileStrings(context).dictateField(label),
            onPressed: () => dictateInto(label, controller),
            icon: const Icon(Icons.mic_none),
          ),
        ),
      );

  @override
  void dispose() {
    positionsController.dispose();
    durationController.dispose();
    weeklyHoursController.dispose();
    streetController.dispose();
    addressLine2Controller.dispose();
    addressLine3Controller.dispose();
    cityController.dispose();
    countyController.dispose();
    postcodeController.dispose();
    countryController.dispose();
    rateController.dispose();
    descriptionController.dispose();
    responsibilitiesController.dispose();
    candidateRequirementsController.dispose();
    requiredDocumentsController.dispose();
    additionalInformationController.dispose();
    siteController.dispose();
    super.dispose();
  }

  /// IMAGE PICKERS

  Future<void> pickJobPhotos() async {
    if (loading || pickingPhotos) return;
    FocusManager.instance.primaryFocus?.unfocus();

    try {
      setState(() => pickingPhotos = true);
      final picked = await picker.pickMultiImage();
      if (picked.isNotEmpty) {
        setState(() {
          jobPhotos.addAll(picked.map((e) => File(e.path)));
        });
      }
    } catch (e) {
      debugPrint("PICK JOB PHOTOS ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotSelectJobPhotos)),
      );
    } finally {
      if (mounted) setState(() => pickingPhotos = false);
    }
  }

  Future<String?> uploadFile(File file, String folder) async {
    try {
      final name =
          "${DateTime.now().millisecondsSinceEpoch}_${file.path.split('/').last}";

      final ref = FirebaseStorage.instance.ref("$folder/$name");

      await ref.putFile(file);

      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint("Upload error: $e");
      return null;
    }
  }

  Future<void> importVacancyFile() async {
    if (loading || importingVacancy) return;
    FocusManager.instance.primaryFocus?.unfocus();

    try {
      setState(() => importingVacancy = true);
      final parsed = await VacancyImportService.pickAndParseVacancyFile();
      if (parsed == null || !mounted) return;

      final preview = await Navigator.push<ParsedVacancy>(
        context,
        MaterialPageRoute(
          builder: (_) => VacancyImportPreviewScreen(parsedVacancy: parsed),
        ),
      );
      if (preview == null || !mounted) return;

      setState(() {
        if (preview.expectedStartDate != null) {
          selectedStartDate = jobDateOnly(preview.expectedStartDate!);
        }
        if (preview.jobDescription.isNotEmpty) {
          descriptionController.text = preview.jobDescription;
        }
        if (preview.responsibilities.isNotEmpty) {
          responsibilitiesController.text = preview.responsibilities;
        }
        if (preview.requirements.isNotEmpty) {
          candidateRequirementsController.text = preview.requirements;
        }
        if (preview.requiredDocumentsAndCertifications.isNotEmpty) {
          requiredDocumentsController.text =
              preview.requiredDocumentsAndCertifications;
        }
        if (preview.additionalInformation.isNotEmpty) {
          additionalInformationController.text = preview.additionalInformation;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).vacancyTextImported)),
      );
    } on VacancyImportException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      debugPrint("VACANCY IMPORT ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mobileStrings(context).vacancyImportFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => importingVacancy = false);
    }
  }

  late final AddressLookupService addressLookupService;

  /// 🔥 CREATE / UPDATE JOB

  Future<String> loadCompanyName(User user) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();
      final data = snapshot.data() ?? {};

      final profileName =
          (data["companyName"] ?? data["name"] ?? "").toString().trim();
      if (profileName.isNotEmpty) return profileName;
    } catch (e) {
      debugPrint("Company profile lookup error: $e");
    }

    final emailName = user.email?.trim();
    if (emailName != null && emailName.isNotEmpty) return emailName;

    return "Company";
  }

  void showValidationMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Map<String, dynamic> callableJobData(Map<String, dynamic> data) {
    final next = Map<String, dynamic>.from(data);
    next.removeWhere((_, value) => value is FieldValue);
    return next;
  }

  Future<void> showBillingLimitMessage(
      String message, String employerId) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(mobileStrings(context).billingRequired),
        content: Text(message),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: Text(mobileStrings(context).openBilling),
          ),
        ],
      ),
    );

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EmployerProfileScreen(
          userId: employerId,
          initialTab: 4,
          showBackButton: true,
        ),
      ),
    );
  }

  Future<void> saveJob() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (checkingPostingAccess) return;
    if (postingAccessMessage != null) {
      showValidationMessage(postingAccessMessage!);
      return;
    }

    if (!await ModerationHoldService().ensureCurrentUserNotHeld(context)) {
      return;
    }
    if (!mounted) return;

    final taxonomyRole = JobTaxonomyService.roleFor(selectedTrade);
    final title = taxonomyRole?.canonical ?? '';
    final canonicalRoleId = taxonomyRole?.id ?? '';
    final postcode = addressLookupService.normalizePostcode(
      postcodeController.text,
    );

    if (!tradeWasSelected || title.isEmpty) {
      showValidationMessage(mobileStrings(context).selectTradeList);
      return;
    }

    if (postcode.isEmpty) {
      showValidationMessage(mobileStrings(context).enterSitePostcode);
      return;
    }

    if (!addressLookupService.isValidPostcode(postcode)) {
      showValidationMessage(
        mobileStrings(context).fullUkPostcode,
      );
      return;
    }

    postcodeController.text = postcode;
    if (streetController.text.trim().isEmpty) {
      showValidationMessage(mobileStrings(context).enterStreet);
      return;
    }
    if (cityController.text.trim().isEmpty) {
      showValidationMessage(mobileStrings(context).enterCity);
      return;
    }
    if (countryController.text.trim().isEmpty) {
      showValidationMessage(mobileStrings(context).enterCountry);
      return;
    }
    if (widget.existingJob == null && selectedStartDate == null) {
      showValidationMessage(mobileStrings(context).selectExpectedStart);
      return;
    }
    if (widget.existingJob == null &&
        selectedStartDate != null &&
        isHistoricalJobStartDate(selectedStartDate!)) {
      showValidationMessage(mobileStrings(context).expectedNotPast);
      return;
    }
    if (_appliedVacancyVoice) {
      final incomplete = _missingVacancyVoiceFields();
      if (incomplete.isNotEmpty) {
        setState(() => _voiceMissing = incomplete);
        showValidationMessage(mobileStrings(context)
            .vacancyAiMissing(incomplete.map(_voiceLabel).join(', ')));
        return;
      }
    }

    setState(() => loading = true);

    final companyName = await loadCompanyName(user);

    final siteStreet = streetController.text.trim();
    final siteAddressLine2 = addressLine2Controller.text.trim();
    final siteAddressLine3 = addressLine3Controller.text.trim();
    final siteCity = cityController.text.trim();
    final siteCounty = countyController.text.trim();
    final siteCountry = countryController.text.trim();
    final siteAddress = [
      siteStreet,
      siteAddressLine2,
      siteAddressLine3,
      siteCity,
      siteCounty,
      postcode,
      siteCountry,
    ].where((part) => part.isNotEmpty).join(", ");

    if (widget.existingJob == null) {
      try {
        await BillingService().assertEmployerCanPost(user.uid);
      } on BillingLimitException catch (e) {
        if (mounted) {
          setState(() => loading = false);
          await showBillingLimitMessage(e.message, user.uid);
        }
        return;
      }
    }

    /// upload photos
    List<String> photoUrls = [...existingPhotos];

    for (var file in jobPhotos) {
      final url = await uploadFile(file, "job_photos");
      if (url != null) photoUrls.add(url);
    }

    final data = {
      "ownerId": user.uid,
      "title": title,
      "site": siteController.text.trim(),
      if (_voiceSite != null || _unlinkVoiceSite)
        "siteId": _reviewedVoiceSiteId(),
      "trade": title,
      "canonicalRoleId": canonicalRoleId,
      "canonicalRoleName": title,
      "originalEmployerInput": selectedTrade.trim(),
      "roleCanonical": title,
      "roleCanonicalId": canonicalRoleId,
      "roleCategory": taxonomyRole?.category ?? "",
      "roleAliases": taxonomyRole?.aliases ?? const <String>[],
      "searchTerms": JobTaxonomyService.searchTermsFor(title),
      "duration": durationController.text.trim(),
      "weeklyHours": weeklyHoursController.text.trim(),
      if (selectedStartDate != null)
        "startDateMillis": jobStartDateStorageMillis(selectedStartDate!),
      "positions": int.tryParse(positionsController.text) ?? 1,
      "filledPositions": widget.existingJob?.filledPositions ?? 0,
      "street": siteStreet,
      "addressLine1": siteStreet,
      "addressLine2": siteAddressLine2,
      "addressLine3": siteAddressLine3,
      "city": siteCity,
      "postcode": postcode,
      "county": siteCounty,
      "country": siteCountry,
      "location": siteAddress,
      "siteStreet": siteStreet,
      "siteAddressLine1": siteStreet,
      "siteAddressLine2": siteAddressLine2,
      "siteAddressLine3": siteAddressLine3,
      "siteCity": siteCity,
      "sitePostcode": postcode,
      "siteCounty": siteCounty,
      "siteCountry": siteCountry,
      "siteAddress": siteAddress,
      "fullAddress": siteAddress,
      "rate": jobType == "negotiable"
          ? 0
          : double.tryParse(rateController.text) ?? 0,
      "jobType": jobType,
      "companyName": companyName,
      "description": descriptionController.text.trim(),
      "responsibilities": responsibilitiesController.text.trim(),
      "candidateRequirements": candidateRequirementsController.text.trim(),
      "requiredDocuments": requiredDocumentsController.text.trim(),
      "additionalInformation": additionalInformationController.text.trim(),
      "photos": photoUrls,
      "lat": postcodeLatitude ??
          (_voiceChangedAddress ? 0 : widget.existingJob?.lat ?? 0),
      "lng": postcodeLongitude ??
          (_voiceChangedAddress ? 0 : widget.existingJob?.lng ?? 0),
      if (widget.existingJob == null) "status": "active",
      if (widget.existingJob == null) "visibility": "public",
      if (widget.existingJob == null) "moderationStatus": "pending_review",
      if (widget.existingJob == null) "moderationReason": "",
      if (widget.existingJob == null) "viewedByAdmin": false,
      "updatedAt": FieldValue.serverTimestamp(),
    };

    try {
      if (widget.existingJob != null) {
        final result = await FirebaseFunctions.instance
            .httpsCallable("submitVacancyEditReview")
            .call({
          "jobId": widget.existingJob!.id,
          "proposedChanges": callableJobData(data),
        });
        final reviewId =
            result.data is Map ? result.data["reviewId"]?.toString() : "";
        debugPrint("VACANCY EDIT REVIEW CREATED id=$reviewId");
      } else {
        final result = await FirebaseFunctions.instance
            .httpsCallable("createVacancyWithEntitlement")
            .call({"jobData": callableJobData(data)});
        final createdJobId =
            result.data is Map ? result.data["jobId"]?.toString() : "";
        debugPrint("PENDING JOB CREATED id=$createdJobId");
      }

      widget.onJobCreated(true);

      if (mounted) {
        StroykaActionFeedback.showSuccess(
          context,
          semanticLabel: widget.existingJob != null
              ? mobileStrings(context).vacancyEditReview
              : mobileStrings(context).vacancyReview,
        );
        Navigator.pop(context);
      }
    } on FirebaseFunctionsException catch (e) {
      debugPrint("Vacancy function error: ${e.code} ${e.message}");
      if (mounted) {
        setState(() => loading = false);
        final message = e.message?.trim().isNotEmpty == true
            ? e.message!
            : "Could not save job";
        StroykaActionFeedback.showError(
          context,
          message: message,
          semanticLabel: message,
        );
      }
    } on BillingLimitException catch (e) {
      debugPrint("Billing limit: ${e.message}");
      if (mounted) {
        setState(() => loading = false);
        await showBillingLimitMessage(e.message, user.uid);
      }
    } catch (e) {
      debugPrint("Save error: $e");
      if (mounted) {
        setState(() => loading = false);
        StroykaActionFeedback.showError(
          context,
          message: mobileStrings(context).couldNotSaveJob,
          semanticLabel: mobileStrings(context).couldNotSaveJob,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingJob != null
            ? mobileStrings(context).editJobVariant
            : mobileStrings(context).postJob),
      ),
      body: StroykaScreenBody(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          child: StroykaSurface(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                if (checkingPostingAccess) const LinearProgressIndicator(),
                if (postingAccessMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(children: [
                      Text(postingAccessMessage!),
                      TextButton(
                        onPressed: () async {
                          if (postingAccessLimited) {
                            final uid = FirebaseAuth.instance.currentUser?.uid;
                            if (uid == null) return;
                            await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EmployerProfileScreen(
                                    userId: uid,
                                    initialTab: 4,
                                    showBackButton: true,
                                  ),
                                ));
                            if (mounted) checkPostingAccess();
                          } else {
                            checkPostingAccess();
                          }
                        },
                        child: Text(postingAccessLimited
                            ? mobileStrings(context).openBilling
                            : mobileStrings(context).retryAccess),
                      ),
                    ]),
                  ),
                if (!kIsWeb) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed:
                          loading || importingVacancy || _usingVacancyVoice
                              ? null
                              : _fillWithVacancyVoice,
                      icon: const Icon(Icons.mic_none),
                      label: Text(
                          _appliedVacancyVoice || widget.existingJob != null
                              ? mobileStrings(context).vacancyAiAdd
                              : mobileStrings(context).vacancyAiFill),
                    ),
                  ),
                  Text(mobileStrings(context).vacancyAiPrompt),
                  if (_voiceMissing.isNotEmpty)
                    ListenableBuilder(
                      listenable:
                          Listenable.merge(_voiceControllers.values.toList()),
                      builder: (context, _) {
                        final missing = _missingVacancyVoiceFields();
                        return missing.isEmpty
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                    mobileStrings(context).vacancyAiMissing(
                                        missing.map(_voiceLabel).join(', ')),
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error)),
                              );
                      },
                    ),
                  const SizedBox(height: 8),
                ],
                if (widget.existingJob == null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: loading || importingVacancy
                          ? null
                          : importVacancyFile,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(
                        importingVacancy
                            ? mobileStrings(context).parsingVacancy
                            : mobileStrings(context).importVacancy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SmartRolePickerField(
                  key: ValueKey(('vacancyTrade', _voiceTradeRevision)),
                  initialValue: selectedTrade,
                  onChanged: (value) {
                    selectedTrade = value;
                    tradeWasSelected = false;
                  },
                  onSelected: (role) {
                    setState(() {
                      selectedTrade = role.canonical;
                      tradeWasSelected = true;
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: siteController,
                  decoration:
                      InputDecoration(labelText: mobileStrings(context).site),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: durationController,
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).durationField,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weeklyHoursController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).hoursPerWeek,
                    hintText: "40",
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: loading ? null : pickStartDate,
                  borderRadius: BorderRadius.circular(4),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: mobileStrings(context).expectedStartDate,
                      helperText: mobileStrings(context).expectedStartHelp,
                      suffixIcon: const Icon(Icons.calendar_month_outlined),
                    ),
                    child: Text(formatJobStartDate(selectedStartDate)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: positionsController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).workersNeeded,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(('vacancyPay', _voicePayRevision)),
                  isExpanded: true,
                  initialValue: jobType,
                  items: [
                    DropdownMenuItem(
                        value: "hourly",
                        child: Text(mobileStrings(context).daywork)),
                    DropdownMenuItem(
                        value: "price",
                        child: Text(mobileStrings(context).price)),
                    DropdownMenuItem(
                        value: "negotiable",
                        child: Text(mobileStrings(context).negotiable)),
                  ],
                  onChanged: (v) => setState(() => jobType = v!),
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).workFormat,
                    hintText: mobileStrings(context).workFormatsHint,
                  ),
                ),
                if (jobType != "negotiable")
                  TextField(
                    controller: rateController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: mobileStrings(context).rateGbp),
                  ),
                const SizedBox(height: 12),
                UkPostalAddressForm(
                  controllers: UkPostalAddressControllers(
                    postcode: postcodeController,
                    addressLine1: streetController,
                    addressLine2: addressLine2Controller,
                    addressLine3: addressLine3Controller,
                    townCity: cityController,
                    county: countyController,
                    country: countryController,
                  ),
                  lookupService: addressLookupService,
                  addressLine1Label: mobileStrings(context).addressLine1,
                  onLookupResult: (address) {
                    postcodeLatitude = address.latitude;
                    postcodeLongitude = address.longitude;
                  },
                ),
                const SizedBox(height: 12),
                dictationField(
                  label: mobileStrings(context).description,
                  controller: descriptionController,
                  maxLines: 4,
                ),
                const SizedBox(height: 12),
                dictationField(
                  label: mobileStrings(context).responsibilities,
                  controller: responsibilitiesController,
                  maxLines: 4,
                ),
                const SizedBox(height: 12),
                dictationField(
                  label: mobileStrings(context).candidateRequirements,
                  controller: candidateRequirementsController,
                  maxLines: 3,
                  hintText: mobileStrings(context).requirementsHint,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: requiredDocumentsController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).requiredDocuments,
                    hintText: mobileStrings(context).jobDocumentsHint,
                  ),
                ),
                const SizedBox(height: 12),
                dictationField(
                  label: mobileStrings(context).additionalInformation,
                  controller: additionalInformationController,
                  maxLines: 4,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: loading || pickingPhotos ? null : pickJobPhotos,
                  child: Text(pickingPhotos
                      ? mobileStrings(context).openingPhotos
                      : mobileStrings(context).addPhotos),
                ),
                if (jobPhotos.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(mobileStrings(context)
                        .photosSelected(jobPhotos.length)),
                  ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: loading ||
                            _usingVacancyVoice ||
                            checkingPostingAccess ||
                            postingAccessMessage != null
                        ? null
                        : saveJob,
                    child: loading
                        ? const CircularProgressIndicator()
                        : Text(widget.existingJob != null
                            ? mobileStrings(context).updateJob
                            : mobileStrings(context).createJob),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> pickStartDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = jobDateOnly(DateTime.now());
    final existing = selectedStartDate;
    final firstDate =
        existing != null && existing.isBefore(today) ? existing : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: existing ?? today,
      firstDate: firstDate,
      lastDate: DateTime(today.year + 10, 12, 31),
      helpText: "Expected start date",
    );
    if (picked == null || !mounted) return;
    setState(() => selectedStartDate = jobDateOnly(picked));
  }
}
