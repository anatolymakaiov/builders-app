import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'portfolio_screen.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import '../services/moderation_hold_service.dart';
import '../services/registration_validation_service.dart';
import '../services/registration_lifecycle.dart';
import '../services/registration_wizard_steps.dart';
import '../services/job_taxonomy_service.dart';
import '../services/stroyka_action_feedback.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/app_photo_grid_gallery.dart';
import '../widgets/legal_documents.dart';
import '../widgets/uk_postal_address_form.dart';
import '../widgets/trade_selector.dart';

class ProfileScreen extends StatefulWidget {
  final FutureOr<void> Function()? onProfileSaved;
  final WidgetBuilder? signedOutBuilder;

  const ProfileScreen({
    super.key,
    this.onProfileSaved,
    this.signedOutBuilder,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final nicknameController = TextEditingController();

  final tradeController = TextEditingController();
  List<String> selectedTradeIds = [];
  bool tradeSelectionChanged = false;

  void updateSelectedTrades(List<String> ids) {
    setState(() {
      selectedTradeIds = ids;
      tradeSelectionChanged = true;
      tradeController.text =
          ids.isEmpty ? '' : JobTaxonomyService.roleFor(ids.first)!.canonical;
    });
  }

  final companyController = TextEditingController();

  final bioController = TextEditingController();
  final experienceController = TextEditingController();
  final experienceYearsController = TextEditingController();
  final experienceMonthsController = TextEditingController();
  final permitsController = TextEditingController();
  final qualificationsController = TextEditingController();
  final certificationsController = TextEditingController();
  final educationController = TextEditingController();
  final previousWorkController = TextEditingController();
  final rateController = TextEditingController();
  final locationController = TextEditingController();
  final locationAddressLine2Controller = TextEditingController();
  final locationAddressLine3Controller = TextEditingController();
  final locationTownCityController = TextEditingController();
  final locationCountyController = TextEditingController();
  final locationPostcodeController = TextEditingController();
  final locationCountryController =
      TextEditingController(text: "United Kingdom");

  /// 🔥 NEW
  final websiteController = TextEditingController();
  final billingEmailController = TextEditingController();
  final invoiceLegalCompanyNameController = TextEditingController();
  final invoiceTradingNameController = TextEditingController();
  final invoiceCompanyNumberController = TextEditingController();
  final invoiceRegisteredOfficeController = TextEditingController();
  final invoiceRegisteredOfficeLine2Controller = TextEditingController();
  final invoiceRegisteredOfficeLine3Controller = TextEditingController();
  final invoiceRegisteredOfficeTownCityController = TextEditingController();
  final invoiceRegisteredOfficeCountyController = TextEditingController();
  final invoiceRegisteredOfficePostcodeController = TextEditingController();
  final invoiceRegisteredOfficeCountryController =
      TextEditingController(text: "United Kingdom");
  final invoiceBillingAddressController = TextEditingController();
  final invoiceBillingAddressLine2Controller = TextEditingController();
  final invoiceBillingAddressLine3Controller = TextEditingController();
  final invoiceBillingAddressTownCityController = TextEditingController();
  final invoiceBillingAddressCountyController = TextEditingController();
  final invoiceBillingAddressPostcodeController = TextEditingController();
  final invoiceBillingAddressCountryController =
      TextEditingController(text: "United Kingdom");
  final invoiceBillingContactNameController = TextEditingController();
  final invoiceVatNumberController = TextEditingController();
  final invoicePurchaseOrderController = TextEditingController();
  final invoicePaymentPhoneController = TextEditingController();
  final contactPersonController = TextEditingController();
  final companyGoalsController = TextEditingController();
  final companyAdvantagesController = TextEditingController();
  final companyClientsController = TextEditingController();
  final companyWhoWeAreController = TextEditingController();
  final companyHistoryController = TextEditingController();
  List<String> extraPhones = [];
  final List<TextEditingController> extraPhoneControllers = [];
  List<Map<String, String>> references = [];
  final List<Map<String, TextEditingController>> referenceControllers = [];
  final picker = ImagePicker();

  String role = "worker";
  bool loading = false;

  double rating = 0;
  int reviewsCount = 0;

  String? photoUrl;
  String? headerImageUrl;
  File? headerImageFile;
  List<String> portfolio = [];
  List<String> companyPhotos = [];
  bool uploadingAvatar = false;
  bool uploadingCompanyPhotos = false;
  bool firstProfileCreation = false;
  bool profileLoaded = false;
  int completionStep = 0;
  bool editingRegistrationDetails = false;
  bool legalAcceptedForCurrentVersion = false;
  bool billingEmailVerified = false;
  bool emailVerified = false;
  bool phoneVerified = false;
  bool sendingEmailVerification = false;
  bool refreshingEmailVerification = false;
  Timer? emailVerificationTimer;
  String loadedEmail = "";
  String loadedBillingEmail = "";
  String loadedPhone = "";
  String verifiedEmail = "";
  String verifiedNormalizedEmail = "";
  String verifiedPhone = "";
  String verifiedNormalizedPhone = "";
  final identityRevision = RegistrationInputRevision();

  List<ProfileCompletionStep> get completionSteps =>
      RegistrationLifecycle.completionSteps(role);

  void handleRegistrationPhoneChanged(String _) {
    identityRevision.changed();
    final current = normalizePhoneValue(phoneController.text);
    if (current != normalizePhoneValue(verifiedNormalizedPhone)) {
      setState(() {
        phoneVerified = false;
        verifiedPhone = '';
        verifiedNormalizedPhone = '';
      });
    } else {
      setState(() {});
    }
  }

  String get userId => FirebaseAuth.instance.currentUser!.uid;

  String normalizeEmailValue(String value) =>
      RegistrationValidationService.normalizeEmail(value);

  String normalizePhoneValue(String value) =>
      RegistrationValidationService.normalizePhone(value);

  String currentProfileEmail() {
    if (role == "employer") return billingEmailController.text.trim();
    return emailController.text.trim();
  }

  String currentNormalizedProfileEmail() {
    return normalizeEmailValue(currentProfileEmail());
  }

  UkPostalAddressControllers profileAddressControllers() {
    return UkPostalAddressControllers(
      postcode: locationPostcodeController,
      addressLine1: locationController,
      addressLine2: locationAddressLine2Controller,
      addressLine3: locationAddressLine3Controller,
      townCity: locationTownCityController,
      county: locationCountyController,
      country: locationCountryController,
    );
  }

  UkPostalAddressControllers registeredOfficeAddressControllers() {
    return UkPostalAddressControllers(
      postcode: invoiceRegisteredOfficePostcodeController,
      addressLine1: invoiceRegisteredOfficeController,
      addressLine2: invoiceRegisteredOfficeLine2Controller,
      addressLine3: invoiceRegisteredOfficeLine3Controller,
      townCity: invoiceRegisteredOfficeTownCityController,
      county: invoiceRegisteredOfficeCountyController,
      country: invoiceRegisteredOfficeCountryController,
    );
  }

  UkPostalAddressControllers billingPostalAddressControllers() {
    return UkPostalAddressControllers(
      postcode: invoiceBillingAddressPostcodeController,
      addressLine1: invoiceBillingAddressController,
      addressLine2: invoiceBillingAddressLine2Controller,
      addressLine3: invoiceBillingAddressLine3Controller,
      townCity: invoiceBillingAddressTownCityController,
      county: invoiceBillingAddressCountyController,
      country: invoiceBillingAddressCountryController,
    );
  }

  void setAddressControllerValues(
    UkPostalAddressControllers controllers,
    Map<String, dynamic> data, {
    required String line1Key,
    required String line2Key,
    required String line3Key,
    required String townCityKey,
    required String countyKey,
    required String postcodeKey,
    required String countryKey,
    String fallbackLine1 = "",
  }) {
    controllers.addressLine1.text =
        (data[line1Key] ?? fallbackLine1).toString();
    controllers.addressLine2.text = (data[line2Key] ?? "").toString();
    controllers.addressLine3.text = (data[line3Key] ?? "").toString();
    controllers.townCity.text = (data[townCityKey] ?? "").toString();
    controllers.county.text = (data[countyKey] ?? "").toString();
    controllers.postcode.text = (data[postcodeKey] ?? "").toString();
    controllers.country.text =
        (data[countryKey] ?? "United Kingdom").toString();
  }

  void handleRegistrationEmailChanged(String _) {
    identityRevision.changed();
    final currentEmail = currentNormalizedProfileEmail();
    final verifiedEmailValue = normalizeEmailValue(
      verifiedNormalizedEmail.isNotEmpty
          ? verifiedNormalizedEmail
          : verifiedEmail,
    );
    final stillVerifiedForCurrent =
        currentEmail.isNotEmpty && currentEmail == verifiedEmailValue;
    setState(() {
      if (!stillVerifiedForCurrent) {
        emailVerified = false;
        billingEmailVerified = false;
        verifiedEmail = "";
        verifiedNormalizedEmail = "";
      }
    });
  }

  Map<String, TextEditingController> referenceControllerSet(
    Map<String, String> reference,
  ) {
    return {
      "name": TextEditingController(text: reference["name"] ?? ""),
      "company": TextEditingController(text: reference["company"] ?? ""),
      "phone": TextEditingController(text: reference["phone"] ?? ""),
      "email": TextEditingController(text: reference["email"] ?? ""),
    };
  }

  void disposeReferenceControllerSet(
    Map<String, TextEditingController> controllers,
  ) {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }

  void replaceReferences(List<Map<String, String>> nextReferences) {
    for (final controllers in referenceControllers) {
      disposeReferenceControllerSet(controllers);
    }
    referenceControllers
      ..clear()
      ..addAll(nextReferences.map(referenceControllerSet));
    references = nextReferences;
  }

  void replaceExtraPhones(List<String> phones) {
    for (final controller in extraPhoneControllers) {
      controller.dispose();
    }
    extraPhoneControllers
      ..clear()
      ..addAll(phones.map((phone) => TextEditingController(text: phone)));
    extraPhones = List<String>.from(phones);
  }

  void addExtraPhone() {
    setState(() {
      extraPhones.add("");
      extraPhoneControllers.add(TextEditingController());
    });
  }

  void removeExtraPhoneAt(int index) {
    if (index < 0 || index >= extraPhones.length) return;
    setState(() {
      extraPhones.removeAt(index);
      final controller = extraPhoneControllers.removeAt(index);
      controller.dispose();
    });
  }

  void updateExtraPhone(int index, String value) {
    if (index < 0 || index >= extraPhones.length) return;
    extraPhones[index] = value;
  }

  void ensureReferenceControllerCount() {
    while (referenceControllers.length < references.length) {
      referenceControllers.add(
        referenceControllerSet(references[referenceControllers.length]),
      );
    }
    while (referenceControllers.length > references.length) {
      final controllers = referenceControllers.removeLast();
      disposeReferenceControllerSet(controllers);
    }
  }

  void addReference() {
    final reference = {
      "name": "",
      "company": "",
      "phone": "",
      "email": "",
    };
    setState(() {
      references.add(reference);
      referenceControllers.add(referenceControllerSet(reference));
    });
  }

  void removeReferenceAt(int index) {
    setState(() {
      references.removeAt(index);
      final controllers = referenceControllers.removeAt(index);
      disposeReferenceControllerSet(controllers);
    });
  }

  void updateReferenceValue(int index, String key, String value) {
    if (index < 0 || index >= references.length) return;
    references[index][key] = value;
  }

  bool isCurrentEmailVerified() {
    final currentEmail = normalizeEmailValue(currentProfileEmail());
    if (currentEmail.isEmpty) return false;
    final verifiedEmailValue = normalizeEmailValue(
        verifiedNormalizedEmail.isNotEmpty
            ? verifiedNormalizedEmail
            : verifiedEmail);
    final firebaseEmail =
        normalizeEmailValue(FirebaseAuth.instance.currentUser?.email ?? "");
    final firebaseVerifiedForCurrent =
        FirebaseAuth.instance.currentUser?.emailVerified == true &&
            firebaseEmail == currentEmail;
    if (firstProfileCreation) return firebaseVerifiedForCurrent;
    return (emailVerified && verifiedEmailValue == currentEmail) ||
        (role == "employer" &&
            billingEmailVerified &&
            verifiedEmailValue == currentEmail) ||
        firebaseVerifiedForCurrent;
  }

  bool isCurrentPhoneVerified() {
    final currentPhone = normalizePhoneValue(phoneController.text);
    if (currentPhone.isEmpty) return false;
    if (firstProfileCreation) {
      return normalizePhoneValue(
            FirebaseAuth.instance.currentUser?.phoneNumber ?? '',
          ) ==
          currentPhone;
    }
    final verifiedPhoneValue = normalizePhoneValue(
      verifiedNormalizedPhone.isNotEmpty
          ? verifiedNormalizedPhone
          : verifiedPhone,
    );
    return phoneVerified && verifiedPhoneValue == currentPhone;
  }

  Future<DocumentReference<Map<String, dynamic>>> registrationStateRef() async {
    final firestore = FirebaseFirestore.instance;
    final userRef = firestore.collection("users").doc(userId);
    final snapshot = await userRef.get();
    if (snapshot.exists) return userRef;
    return firestore.collection("pending_registrations").doc(userId);
  }

  Future<void> setRegistrationState(Map<String, dynamic> data) async {
    final ref = await registrationStateRef();
    await ref.set(data, SetOptions(merge: true));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadProfile().whenComplete(() {
      if (mounted) setState(() => profileLoaded = true);
    });
    startEmailVerificationWatcher();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    emailVerificationTimer?.cancel();
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    nicknameController.dispose();
    tradeController.dispose();
    companyController.dispose();
    bioController.dispose();
    experienceController.dispose();
    experienceYearsController.dispose();
    experienceMonthsController.dispose();
    permitsController.dispose();
    qualificationsController.dispose();
    certificationsController.dispose();
    educationController.dispose();
    previousWorkController.dispose();
    rateController.dispose();
    locationController.dispose();
    locationAddressLine2Controller.dispose();
    locationAddressLine3Controller.dispose();
    locationTownCityController.dispose();
    locationCountyController.dispose();
    locationPostcodeController.dispose();
    locationCountryController.dispose();
    websiteController.dispose();
    billingEmailController.dispose();
    invoiceLegalCompanyNameController.dispose();
    invoiceTradingNameController.dispose();
    invoiceCompanyNumberController.dispose();
    invoiceRegisteredOfficeController.dispose();
    invoiceRegisteredOfficeLine2Controller.dispose();
    invoiceRegisteredOfficeLine3Controller.dispose();
    invoiceRegisteredOfficeTownCityController.dispose();
    invoiceRegisteredOfficeCountyController.dispose();
    invoiceRegisteredOfficePostcodeController.dispose();
    invoiceRegisteredOfficeCountryController.dispose();
    invoiceBillingAddressController.dispose();
    invoiceBillingAddressLine2Controller.dispose();
    invoiceBillingAddressLine3Controller.dispose();
    invoiceBillingAddressTownCityController.dispose();
    invoiceBillingAddressCountyController.dispose();
    invoiceBillingAddressPostcodeController.dispose();
    invoiceBillingAddressCountryController.dispose();
    invoiceBillingContactNameController.dispose();
    invoiceVatNumberController.dispose();
    invoicePurchaseOrderController.dispose();
    invoicePaymentPhoneController.dispose();
    contactPersonController.dispose();
    companyGoalsController.dispose();
    companyAdvantagesController.dispose();
    companyClientsController.dispose();
    companyWhoWeAreController.dispose();
    companyHistoryController.dispose();
    for (final controller in extraPhoneControllers) {
      controller.dispose();
    }
    extraPhoneControllers.clear();
    for (final controllers in referenceControllers) {
      disposeReferenceControllerSet(controllers);
    }
    referenceControllers.clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && firstProfileCreation) {
      refreshEmailVerification(silent: true);
    }
  }

  void startEmailVerificationWatcher() {
    emailVerificationTimer?.cancel();
    emailVerificationTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !firstProfileCreation || refreshingEmailVerification) {
        return;
      }
      if (isCurrentEmailVerified()) return;
      refreshEmailVerification(silent: true);
    });
  }

  /// LOAD PROFILE
  Future<void> loadProfile() async {
    final userDoc =
        await FirebaseFirestore.instance.collection("users").doc(userId).get();
    Map<String, dynamic>? loadedData = userDoc.data();
    Map<String, dynamic>? draftData;
    if (loadedData == null || !RegistrationLifecycle.isComplete(loadedData)) {
      final draft = await FirebaseFirestore.instance
          .collection("pending_registrations")
          .doc(userId)
          .get();
      if (draft.exists) {
        draftData = draft.data();
        loadedData = <String, dynamic>{...?loadedData, ...?draftData};
      }
    }
    if (loadedData == null) return;
    final data = loadedData;

    final portfolioUrls = await loadPortfolioUrls(userId);

    final existingRole = data["role"]?.toString() ?? "worker";
    final acceptedCurrentVersion =
        LegalDocuments.hasAcceptedCurrentVersion(data, existingRole) ||
            LegalDocuments.hasAcceptedCurrentVersion(
                userDoc.data(), existingRole) ||
            LegalDocuments.hasAcceptedCurrentVersion(draftData, existingRole);

    setState(() {
      role = existingRole;
      firstProfileCreation = !RegistrationLifecycle.isComplete(data);
      legalAcceptedForCurrentVersion = acceptedCurrentVersion;

      final registrationName = data["registrationName"]?.toString() ?? "";
      nameController.text = data["name"]?.toString().trim().isNotEmpty == true
          ? data["name"].toString()
          : registrationName;
      loadedPhone = data["phone"]?.toString() ?? "";
      phoneController.text = loadedPhone;
      nicknameController.text =
          data["nickname"] ?? data["username"] ?? data["nickName"] ?? "";

      tradeController.text = (data["trade"] ??
              data["position"] ??
              data["registrationPosition"] ??
              "")
          .toString();
      selectedTradeIds = JobTaxonomyService.workerTradeIds(data);
      tradeSelectionChanged = false;
      if (tradeController.text.trim().isEmpty && selectedTradeIds.isNotEmpty) {
        tradeController.text =
            JobTaxonomyService.roleFor(selectedTradeIds.first)!.canonical;
      }
      companyController.text = (data["companyName"] ??
              data['registrationCompanyName'] ??
              data["businessName"] ??
              data["displayName"] ??
              data["name"] ??
              "")
          .toString();

      bioController.text =
          (data["bio"] ?? data["description"] ?? data["about"] ?? "")
              .toString();
      experienceController.text = data["experience"] ?? "";
      experienceYearsController.text =
          data["experienceYears"]?.toString() ?? "";
      experienceMonthsController.text =
          data["experienceMonths"]?.toString() ?? "";
      permitsController.text = data["permits"] ?? "";
      qualificationsController.text = data["qualifications"] ?? "";
      certificationsController.text = textFromListOrString(
        data["certificationsText"] ?? data["certifications"],
      );
      educationController.text = data["education"] ?? "";
      previousWorkController.text = data["previousWork"] ?? "";
      rateController.text = "";
      setAddressControllerValues(
        profileAddressControllers(),
        data,
        line1Key: "addressLine1",
        line2Key: "addressLine2",
        line3Key: "addressLine3",
        townCityKey: (data["townCity"]?.toString().trim().isNotEmpty ?? false)
            ? "townCity"
            : (data["city"]?.toString().trim().isNotEmpty ?? false)
                ? "city"
                : "town",
        countyKey: "county",
        postcodeKey: "postcode",
        countryKey: "country",
        fallbackLine1: (data["location"] ?? data["address"] ?? "").toString(),
      );

      websiteController.text = data["website"] ?? "";
      final billing = data["billing"] is Map
          ? Map<String, dynamic>.from(data["billing"] as Map)
          : <String, dynamic>{};
      final invoiceDetails = billing["invoiceDetails"] is Map
          ? Map<String, dynamic>.from(billing["invoiceDetails"] as Map)
          : data["invoiceDetails"] is Map
              ? Map<String, dynamic>.from(data["invoiceDetails"] as Map)
              : <String, dynamic>{};
      loadedBillingEmail = (data["billingEmail"] ??
              billing["billingEmail"] ??
              data["email"] ??
              FirebaseAuth.instance.currentUser?.email ??
              "")
          .toString();
      loadedEmail =
          (data["email"] ?? FirebaseAuth.instance.currentUser?.email ?? "")
              .toString();
      emailController.text = loadedEmail;
      billingEmailController.text = loadedBillingEmail;
      emailVerified = data["emailVerified"] == true ||
          FirebaseAuth.instance.currentUser?.emailVerified == true;
      phoneVerified = data["phoneVerified"] == true;
      billingEmailVerified = data["billingEmailVerified"] == true ||
          billing["billingEmailVerified"] == true;
      verifiedEmail = (data["verifiedEmail"] ??
              data["verifiedNormalizedEmail"] ??
              (emailVerified || billingEmailVerified ? loadedBillingEmail : ""))
          .toString();
      verifiedNormalizedEmail = normalizeEmailValue(
        (data["verifiedNormalizedEmail"] ?? verifiedEmail).toString(),
      );
      verifiedPhone = (data["verifiedPhone"] ??
              data["verifiedNormalizedPhone"] ??
              (phoneVerified ? loadedPhone : ""))
          .toString();
      verifiedNormalizedPhone = normalizePhoneValue(
        (data["verifiedNormalizedPhone"] ?? verifiedPhone).toString(),
      );
      invoiceLegalCompanyNameController.text =
          invoiceDetails["legalCompanyName"]?.toString() ??
              data["companyName"]?.toString() ??
              "";
      invoiceTradingNameController.text =
          invoiceDetails["tradingName"]?.toString() ?? "";
      invoiceCompanyNumberController.text =
          invoiceDetails["companyRegistrationNumber"]?.toString() ?? "";
      setAddressControllerValues(
        registeredOfficeAddressControllers(),
        invoiceDetails,
        line1Key: "registeredOfficeAddressLine1",
        line2Key: "registeredOfficeAddressLine2",
        line3Key: "registeredOfficeAddressLine3",
        townCityKey: "registeredOfficeTownCity",
        countyKey: "registeredOfficeCounty",
        postcodeKey: "registeredOfficePostcode",
        countryKey: "registeredOfficeCountry",
        fallbackLine1:
            invoiceDetails["registeredOfficeAddress"]?.toString() ?? "",
      );
      setAddressControllerValues(
        billingPostalAddressControllers(),
        invoiceDetails,
        line1Key: "billingAddressLine1",
        line2Key: "billingAddressLine2",
        line3Key: "billingAddressLine3",
        townCityKey: "billingTownCity",
        countyKey: "billingCounty",
        postcodeKey: "billingPostcode",
        countryKey: "billingCountry",
        fallbackLine1: invoiceDetails["billingAddress"]?.toString() ??
            data["location"]?.toString() ??
            "",
      );
      invoiceBillingContactNameController.text =
          invoiceDetails["billingContactName"]?.toString().trim().isNotEmpty ==
                  true
              ? invoiceDetails["billingContactName"].toString()
              : registrationName;
      invoiceVatNumberController.text =
          invoiceDetails["vatNumber"]?.toString() ?? "";
      invoicePurchaseOrderController.text =
          invoiceDetails["purchaseOrderReference"]?.toString() ?? "";
      invoicePaymentPhoneController.text =
          invoiceDetails["paymentContactPhone"]?.toString() ??
              data["phone"]?.toString() ??
              "";
      contactPersonController.text =
          data["contactPerson"]?.toString().trim().isNotEmpty == true
              ? data["contactPerson"].toString()
              : registrationName;
      companyGoalsController.text = data["companyGoals"] ?? "";
      companyAdvantagesController.text = data["companyAdvantages"] ?? "";
      companyClientsController.text = data["companyClients"] ?? "";
      companyWhoWeAreController.text = data["companyWhoWeAre"] ?? "";
      companyHistoryController.text = data["companyHistory"] ?? "";
      replaceExtraPhones(List<String>.from(data["phones"] ?? []));
      replaceReferences(parseReferences(data["references"]));
      rating = (data["rating"] ?? 0).toDouble();
      reviewsCount = data["reviewsCount"] ?? 0;

      photoUrl = (role == "employer"
              ? data["companyLogo"] ??
                  data["companyLogoUrl"] ??
                  data["companyAvatarUrl"] ??
                  data["logo"] ??
                  data["avatarUrl"] ??
                  data["profilePhotoUrl"] ??
                  data["photoUrl"] ??
                  data["photo"]
              : data["photo"] ??
                  data["avatarUrl"] ??
                  data["profilePhotoUrl"] ??
                  data["photoUrl"])
          ?.toString();
      headerImageUrl = (data["profileHeaderImage"] ??
              data["headerImage"] ??
              data["headerImageUrl"] ??
              data["backgroundImageUrl"] ??
              data["coverPhotoUrl"] ??
              data["companyHeaderUrl"] ??
              data["backgroundUrl"] ??
              data["backgroundImage"])
          ?.toString();
      portfolio = portfolioUrls;
      companyPhotos = List<String>.from(data["companyPhotos"] ?? []);
    });
    await refreshEmailVerification(silent: true);
  }

  Future<List<String>> loadPortfolioUrls(String userId) async {
    final urls = <String>[];

    final nestedSnapshot = await FirebaseFirestore.instance
        .collection("users")
        .doc(userId)
        .collection("portfolio")
        .get();

    for (final doc in nestedSnapshot.docs) {
      final data = doc.data();
      final url = data["imageUrl"] ?? data["image"];
      if (url != null) urls.add(url.toString());
    }

    final flatSnapshot = await FirebaseFirestore.instance
        .collection("portfolio")
        .where("userId", isEqualTo: userId)
        .get();

    for (final doc in flatSnapshot.docs) {
      final data = doc.data();
      final url = data["imageUrl"] ?? data["image"];
      if (url != null && !urls.contains(url.toString())) {
        urls.add(url.toString());
      }
    }

    return urls;
  }

  Stream<List<String>> portfolioUrlsStream(String userId) {
    return FirebaseFirestore.instance
        .collection("users")
        .doc(userId)
        .collection("portfolio")
        .snapshots()
        .asyncMap((nestedSnapshot) async {
      final urls = <String>[];

      for (final doc in nestedSnapshot.docs) {
        final data = doc.data();
        final url = data["imageUrl"] ?? data["image"];
        if (url != null) urls.add(url.toString());
      }

      final flatSnapshot = await FirebaseFirestore.instance
          .collection("portfolio")
          .where("userId", isEqualTo: userId)
          .get();

      for (final doc in flatSnapshot.docs) {
        final data = doc.data();
        final url = data["imageUrl"] ?? data["image"];
        if (url != null && !urls.contains(url.toString())) {
          urls.add(url.toString());
        }
      }

      return urls;
    });
  }

  String textFromListOrString(dynamic value) {
    if (value == null) return "";
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .join("\n");
    }
    return value.toString();
  }

  List<String> splitLines(String text) {
    return text
        .split(RegExp(r"[\n,]"))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  List<Map<String, String>> parseReferences(dynamic value) {
    if (value is List) {
      return value.map((item) {
        if (item is Map) {
          return {
            "name": item["name"]?.toString() ?? "",
            "company": item["company"]?.toString() ?? "",
            "phone": item["phone"]?.toString() ?? "",
            "email": item["email"]?.toString() ?? "",
          };
        }
        return {
          "name": item.toString(),
          "company": "",
          "phone": "",
          "email": "",
        };
      }).toList();
    }

    if (value is String && value.trim().isNotEmpty) {
      return [
        {
          "name": value.trim(),
          "company": "",
          "phone": "",
          "email": "",
        }
      ];
    }

    return [];
  }

  List<Map<String, String>> cleanedReferences() {
    return references
        .map((reference) => {
              "name": (reference["name"] ?? "").trim(),
              "company": (reference["company"] ?? "").trim(),
              "phone": (reference["phone"] ?? "").trim(),
              "email": (reference["email"] ?? "").trim(),
            })
        .where((reference) => reference.values.any((value) => value.isNotEmpty))
        .toList();
  }

  /// AVATAR
  Future<void> pickAndUploadAvatar() async {
    if (uploadingAvatar) return;
    FocusManager.instance.primaryFocus?.unfocus();

    try {
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      final cropped = await showAvatarCropDialog(File(picked.path));
      if (cropped == null) return;

      setState(() => uploadingAvatar = true);

      final url = await uploadProfileImage(
        XFile(cropped.path, name: cropped.uri.pathSegments.last),
        folder: "profile_photos",
        fileName: "${userId}_${DateTime.now().millisecondsSinceEpoch}.png",
      );

      await setRegistrationState({
        "photo": url,
        "avatarUrl": url,
        "photoUrl": url,
        "profilePhotoUrl": url,
        if (role == "employer") "companyLogo": url,
        if (role == "employer") "companyLogoUrl": url,
        if (role == "employer") "companyAvatarUrl": url,
        "updatedAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      setState(() => photoUrl = url);
    } catch (e) {
      debugPrint("Profile photo upload error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(photoUploadMessage(e))),
      );
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  Future<File?> showAvatarCropDialog(File imageFile) {
    return showDialog<File>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AvatarCropDialog(imageFile: imageFile),
    );
  }

  Future<String> uploadProfileImage(
    XFile image, {
    required String folder,
    required String fileName,
  }) async {
    final extension = image.name.split(".").last.toLowerCase();
    final supportedExtensions = {"jpg", "jpeg", "png", "heic", "heif", "webp"};
    if (!supportedExtensions.contains(extension)) {
      throw const FormatException("unsupported-image-format");
    }

    final size = await image.length();
    const maxSize = 15 * 1024 * 1024;
    if (size > maxSize) {
      throw const FormatException("image-too-large");
    }

    final contentType = switch (extension) {
      "png" => "image/png",
      "webp" => "image/webp",
      "heic" || "heif" => "image/heic",
      _ => "image/jpeg",
    };
    final safeName = fileName.replaceAll(RegExp(r"[^A-Za-z0-9._-]"), "_");
    final ref = FirebaseStorage.instance.ref().child("$folder/$safeName");
    await ref.putFile(
      File(image.path),
      SettableMetadata(contentType: contentType),
    );
    return ref.getDownloadURL();
  }

  String photoUploadMessage(Object error) {
    if (error is FormatException) {
      if (error.message == "unsupported-image-format") {
        return "Unsupported image format.";
      }
      if (error.message == "image-too-large") {
        return "Image is too large.";
      }
    }
    if (error is PlatformException) {
      final code = error.code.toLowerCase();
      if (code.contains("denied") || code.contains("permission")) {
        return "Permission denied.";
      }
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      if (code.contains("denied") || code.contains("unauthorized")) {
        return "Permission denied.";
      }
      if (code.contains("network") || code.contains("unavailable")) {
        return "No internet connection.";
      }
    }
    return "Photo upload failed. Please try again.";
  }

  Future<void> resetRegistrationEmailVerificationState(String email) async {
    await setRegistrationState({
      "email": email,
      "normalizedEmail": normalizeEmailValue(email),
      "emailVerified": false,
      "emailVerifiedAt": FieldValue.delete(),
      "verifiedEmail": FieldValue.delete(),
      "verifiedNormalizedEmail": FieldValue.delete(),
      if (role == "employer") ...{
        "billingEmail": email,
        "billingEmailVerified": false,
        "billingEmailVerifiedAt": FieldValue.delete(),
        "billing": {
          "billingEmail": email,
          "billingEmailVerified": false,
          "billingEmailVerifiedAt": FieldValue.delete(),
          "updatedAt": FieldValue.serverTimestamp(),
        },
      },
      "authPreferences": {
        "email": email,
        "emailVerified": false,
        "updatedAt": FieldValue.serverTimestamp(),
      },
      "updatedAt": FieldValue.serverTimestamp(),
    });
    if (!mounted ||
        currentNormalizedProfileEmail() != normalizeEmailValue(email)) {
      return;
    }
    setState(() {
      emailVerified = false;
      billingEmailVerified = false;
      verifiedEmail = "";
      verifiedNormalizedEmail = "";
    });
  }

  Future<bool> ensureCurrentEmailAvailable(String email) async {
    final availability =
        await RegistrationValidationService().checkEmailAvailability(email);
    if (!mounted ||
        currentNormalizedProfileEmail() != normalizeEmailValue(email)) {
      return false;
    }
    if (availability.available) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          availability.blockingMessage ??
              "An active account with this email address already exists.",
        ),
      ),
    );
    return false;
  }

  Future<bool> sendEmailVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || sendingEmailVerification) return false;

    setState(() => sendingEmailVerification = true);
    try {
      final requestedEmail = currentNormalizedProfileEmail();
      await user.reload();
      if (!mounted || currentNormalizedProfileEmail() != requestedEmail) {
        return false;
      }
      final refreshed = FirebaseAuth.instance.currentUser ?? user;
      final desiredEmail = normalizeEmailValue(currentProfileEmail());
      final authEmail = refreshed.email?.trim() ?? "";
      if (!RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$").hasMatch(desiredEmail)) {
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).validEmail)),
        );
        return false;
      }
      if (desiredEmail.isNotEmpty &&
          normalizeEmailValue(desiredEmail) != normalizeEmailValue(authEmail)) {
        if (!await ensureCurrentEmailAvailable(desiredEmail)) return false;
        if (!mounted || currentNormalizedProfileEmail() != desiredEmail) {
          return false;
        }
        await resetRegistrationEmailVerificationState(desiredEmail);
        if (!mounted || currentNormalizedProfileEmail() != desiredEmail) {
          return false;
        }
        await refreshed.verifyBeforeUpdateEmail(desiredEmail);
        if (!mounted || currentNormalizedProfileEmail() != desiredEmail) {
          return false;
        }
        await setRegistrationState({
          "email": desiredEmail,
          "normalizedEmail": normalizeEmailValue(desiredEmail),
          "emailVerificationSentAt": FieldValue.serverTimestamp(),
          if (role == "employer") ...{
            "billingEmail": desiredEmail,
            "billing": {
              "billingEmail": desiredEmail,
              "emailVerificationSentAt": FieldValue.serverTimestamp(),
              "updatedAt": FieldValue.serverTimestamp(),
            },
          },
          "authPreferences": {
            "email": desiredEmail,
            "emailVerificationSentAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
          },
          "updatedAt": FieldValue.serverTimestamp(),
        });
        if (!mounted) return true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  mobileStrings(context).verificationSentTo(desiredEmail))),
        );
        return true;
      }
      if (refreshed.emailVerified &&
          normalizeEmailValue(refreshed.email ?? "") ==
              currentNormalizedProfileEmail()) {
        await refreshed.getIdToken(true);
        debugPrint("EMAIL VERIFIED: uid=$userId");
        final refreshedEmail = refreshed.email?.trim() ?? "";
        final normalizedEmail = normalizeEmailValue(refreshedEmail);
        await setRegistrationState({
          "emailVerified": true,
          "emailVerifiedAt": FieldValue.serverTimestamp(),
          "verifiedEmail": refreshedEmail,
          "verifiedNormalizedEmail": normalizedEmail,
          if (role == "employer" &&
              refreshed.email?.toLowerCase() ==
                  billingEmailController.text.trim().toLowerCase()) ...{
            "billingEmailVerified": true,
            "billingEmailVerifiedAt": FieldValue.serverTimestamp(),
            "billing": {
              "billingEmailVerified": true,
              "billingEmailVerifiedAt": FieldValue.serverTimestamp(),
              "updatedAt": FieldValue.serverTimestamp(),
            },
          },
        });
        if (!mounted) return true;
        setState(() {
          emailVerified = true;
          verifiedEmail = refreshedEmail;
          verifiedNormalizedEmail = normalizedEmail;
          billingEmailVerified = role == "employer"
              ? refreshed.email?.toLowerCase() ==
                  billingEmailController.text.trim().toLowerCase()
              : billingEmailVerified;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).emailVerified)),
        );
        return true;
      }

      await resetRegistrationEmailVerificationState(desiredEmail);
      if (!mounted || currentNormalizedProfileEmail() != desiredEmail) {
        return false;
      }
      await refreshed.sendEmailVerification();
      if (!mounted || currentNormalizedProfileEmail() != desiredEmail) {
        return false;
      }
      await setRegistrationState({
        "email": desiredEmail,
        "normalizedEmail": normalizeEmailValue(desiredEmail),
        "emailVerificationSentAt": FieldValue.serverTimestamp(),
        "authPreferences": {
          "email": desiredEmail,
          "emailVerified": false,
          "emailVerificationSentAt": FieldValue.serverTimestamp(),
          "updatedAt": FieldValue.serverTimestamp(),
        },
      });
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).verificationEmailSent)),
      );
      return true;
    } on FirebaseAuthException catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? "Could not send verification email"),
        ),
      );
      return false;
    } finally {
      if (mounted) setState(() => sendingEmailVerification = false);
    }
  }

  Future<bool> refreshEmailVerification({bool silent = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || refreshingEmailVerification) return false;

    refreshingEmailVerification = true;
    try {
      final requestedEmail = currentNormalizedProfileEmail();
      await user.reload();
      if (!mounted || currentNormalizedProfileEmail() != requestedEmail) {
        return false;
      }
      final refreshed = FirebaseAuth.instance.currentUser ?? user;
      final verified = refreshed.emailVerified;
      final refreshedEmail = refreshed.email?.trim() ?? "";
      final normalizedEmail = normalizeEmailValue(refreshedEmail);
      final currentEmail = currentNormalizedProfileEmail();
      final billingMatches = refreshed.email?.toLowerCase() ==
          billingEmailController.text.trim().toLowerCase();

      if (verified && normalizedEmail == currentEmail) {
        await refreshed.getIdToken(true);
        debugPrint("EMAIL VERIFIED: uid=$userId");
        await setRegistrationState({
          "emailVerified": true,
          "emailVerifiedAt": FieldValue.serverTimestamp(),
          "verifiedEmail": refreshedEmail,
          "verifiedNormalizedEmail": normalizedEmail,
          "authPreferences": {
            "email": refreshed.email,
            "emailVerified": true,
            "updatedAt": FieldValue.serverTimestamp(),
          },
          if (role == "employer" && billingMatches) ...{
            "billingEmailVerified": true,
            "billingEmailVerifiedAt": FieldValue.serverTimestamp(),
            "billing": {
              "billingEmailVerified": true,
              "billingEmailVerifiedAt": FieldValue.serverTimestamp(),
              "updatedAt": FieldValue.serverTimestamp(),
            },
          },
        });
      } else if (currentEmail.isNotEmpty && normalizedEmail != currentEmail) {
        await setRegistrationState({
          "email": currentEmail,
          "normalizedEmail": currentEmail,
          "emailVerified": false,
          "emailVerifiedAt": FieldValue.delete(),
          "verifiedEmail": FieldValue.delete(),
          "verifiedNormalizedEmail": FieldValue.delete(),
          if (role == "employer") ...{
            "billingEmail": currentEmail,
            "billingEmailVerified": false,
            "billingEmailVerifiedAt": FieldValue.delete(),
            "billing": {
              "billingEmail": currentEmail,
              "billingEmailVerified": false,
              "billingEmailVerifiedAt": FieldValue.delete(),
              "updatedAt": FieldValue.serverTimestamp(),
            },
          },
          "authPreferences": {
            "email": currentEmail,
            "emailVerified": false,
            "updatedAt": FieldValue.serverTimestamp(),
          },
          "updatedAt": FieldValue.serverTimestamp(),
        });
      }

      final verifiedForCurrent = verified && normalizedEmail == currentEmail;
      if (!mounted || currentNormalizedProfileEmail() != requestedEmail) {
        return false;
      }
      setState(() {
        if (role == "employer") {
          billingEmailVerified = billingMatches && verifiedForCurrent;
        }
        emailVerified = verifiedForCurrent;
        if (verifiedForCurrent) {
          verifiedEmail = refreshedEmail;
          verifiedNormalizedEmail = normalizedEmail;
        } else if (normalizedEmail != currentEmail) {
          verifiedEmail = "";
          verifiedNormalizedEmail = "";
        }
      });
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              verifiedForCurrent
                  ? mobileStrings(context).emailVerified
                  : mobileStrings(context).emailPending,
            ),
          ),
        );
      }
      return verifiedForCurrent;
    } catch (e) {
      debugPrint("Email verification refresh error: $e");
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(mobileStrings(context).emailPending),
          ),
        );
      }
      return false;
    } finally {
      refreshingEmailVerification = false;
    }
  }

  Widget buildInlineVerificationStatus({
    required bool verified,
    required String verifiedText,
    required String unverifiedText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(
            verified ? Icons.verified : Icons.info_outline,
            size: 18,
            color: verified ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: 6),
          Text(
            verified ? verifiedText : unverifiedText,
            style: TextStyle(
              color: verified ? AppColors.success : AppColors.warning,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> verifyEmailFromDialog() async {
    final email = currentProfileEmail();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mobileStrings(dialogContext).verifyEmail),
        content: Text(mobileStrings(dialogContext).sendVerificationTo(email)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(mobileStrings(dialogContext).cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(mobileStrings(dialogContext).send),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final sent = await sendEmailVerification();
    if (!sent) return;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mobileStrings(dialogContext).checkEmail),
        content: Text(
          mobileStrings(dialogContext).openFirebaseVerification,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(mobileStrings(dialogContext).close),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await refreshEmailVerification();
            },
            child: Text(mobileStrings(dialogContext).refresh),
          ),
        ],
      ),
    );
  }

  Future<bool> verifyPhoneFromDialog() async {
    final phone = phoneController.text.trim();
    final normalizedPhone = normalizePhoneValue(phone);
    final revision = identityRevision.value;
    if (normalizedPhone.isEmpty) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).enterPhone)),
      );
      return false;
    }
    final availability =
        await RegistrationValidationService().checkPhoneAvailability(phone);
    if (!mounted ||
        !identityRevision.isCurrent(revision) ||
        normalizePhoneValue(phoneController.text) != normalizedPhone) {
      return false;
    }
    if (!availability.available) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            availability.blockingMessage ??
                "An active account with this phone number already exists.",
          ),
        ),
      );
      return false;
    }
    if (!mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mobileStrings(dialogContext).verifyPhone),
        content: Text(mobileStrings(dialogContext).sendSmsTo(normalizedPhone)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(mobileStrings(dialogContext).cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(mobileStrings(dialogContext).sendSms),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !mounted ||
        normalizePhoneValue(phoneController.text) != normalizedPhone) {
      return false;
    }

    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PhoneSmsVerificationDialog(
        phoneNumber: normalizedPhone,
      ),
    );
    if (verified != true ||
        !mounted ||
        normalizePhoneValue(phoneController.text) != normalizedPhone) {
      return false;
    }

    debugPrint("PHONE VERIFIED: uid=$userId");
    await FirebaseAuth.instance.currentUser?.getIdToken(true);
    final verifiedPhoneValue = phone;
    final verifiedNormalizedPhoneValue = normalizedPhone;
    await setRegistrationState({
      "phone": verifiedPhoneValue,
      "normalizedPhone": verifiedNormalizedPhoneValue,
      "phoneVerified": true,
      "phoneVerifiedAt": FieldValue.serverTimestamp(),
      "verifiedPhone": verifiedPhoneValue,
      "verifiedNormalizedPhone": verifiedNormalizedPhoneValue,
      "updatedAt": FieldValue.serverTimestamp(),
    });
    if (!mounted) return false;
    setState(() {
      phoneVerified = true;
      verifiedPhone = verifiedPhoneValue;
      verifiedNormalizedPhone = verifiedNormalizedPhoneValue;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mobileStrings(context).phoneVerified)),
    );
    return true;
  }

  Future<void> showVerificationRequiredDialog({
    required bool requireEmail,
    required bool requirePhone,
  }) async {
    final message = requireEmail && requirePhone
        ? "Your email address and phone number are not verified. Please choose what you would like to verify."
        : requireEmail
            ? "Your email address is not verified. Please verify it before continuing."
            : "Your phone number is not verified. Please verify it before continuing.";
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mobileStrings(dialogContext).verificationRequired),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(mobileStrings(dialogContext).cancel),
          ),
          if (requireEmail)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                unawaited(verifyEmailFromDialog());
              },
              child: Text(mobileStrings(dialogContext).verifyEmail),
            ),
          if (requirePhone)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                unawaited(() async {
                  await verifyPhoneFromDialog();
                }());
              },
              child: Text(mobileStrings(dialogContext).verifyPhone),
            ),
        ],
      ),
    );
  }

  Future<void> editRegistrationContact({required bool email}) async {
    final controller = email
        ? (role == 'employer' ? billingEmailController : emailController)
        : phoneController;
    final editing = TextEditingController(text: controller.text);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(email
            ? mobileStrings(dialogContext).changeEmail
            : mobileStrings(dialogContext).changePhone),
        content: TextField(
          controller: editing,
          keyboardType:
              email ? TextInputType.emailAddress : TextInputType.phone,
          autofocus: true,
          decoration: InputDecoration(
              labelText: email
                  ? mobileStrings(dialogContext).email
                  : mobileStrings(dialogContext).phoneNumber),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(mobileStrings(dialogContext).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, editing.text.trim()),
            child: Text(mobileStrings(dialogContext).save),
          ),
        ],
      ),
    );
    editing.dispose();
    if (!mounted || value == null) return;
    controller.text = value;
    if (email) {
      handleRegistrationEmailChanged(value);
    } else {
      handleRegistrationPhoneChanged(value);
    }
  }

  Future<void> pickHeaderImage() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() => headerImageFile = File(picked.path));
  }

  Future<void> pickAndUploadCompanyPhotos() async {
    if (role != "employer" || uploadingCompanyPhotos) return;
    FocusManager.instance.primaryFocus?.unfocus();

    try {
      final picked = await picker.pickMultiImage();
      if (picked.isEmpty) return;

      setState(() => uploadingCompanyPhotos = true);

      final uploadedUrls = <String>[];
      for (final image in picked) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final url = await uploadProfileImage(
          image,
          folder: "company_photos/$userId",
          fileName: "${timestamp}_${image.name}",
        );
        uploadedUrls.add(url);
      }

      if (uploadedUrls.isEmpty) return;

      await setRegistrationState({
        "companyPhotos": FieldValue.arrayUnion(uploadedUrls),
        "updatedAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      setState(() {
        companyPhotos = [...companyPhotos, ...uploadedUrls];
      });
    } catch (e) {
      debugPrint("Company gallery upload error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(photoUploadMessage(e))),
      );
    } finally {
      if (mounted) setState(() => uploadingCompanyPhotos = false);
    }
  }

  Future<void> removeCompanyPhoto(String photo) async {
    if (role != "employer" || uploadingCompanyPhotos) return;

    try {
      setState(() {
        companyPhotos.remove(photo);
      });

      await setRegistrationState({
        "companyPhotos": FieldValue.arrayRemove([photo]),
        "updatedAt": FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Company gallery remove error: $e");
      if (!mounted) return;
      setState(() {
        if (!companyPhotos.contains(photo)) {
          companyPhotos.add(photo);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(mobileStrings(context).couldNotRemoveCompanyPhoto)),
      );
    }
  }

  /// SAVE PROFILE
  Future<void> saveProfile() async {
    if (loading) return;
    if (!await ModerationHoldService().ensureCurrentUserNotHeld(context)) {
      return;
    }
    if (!mounted) return;

    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final normalizedPhone = RegistrationValidationService.normalizePhone(phone);
    final companyName = companyController.text.trim();
    final certificationsText = certificationsController.text.trim();

    if (role == 'worker' && tradeSelectionChanged && selectedTradeIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(mobileStrings(context).selectAtLeastOneTrade),
      ));
      return;
    }

    if (role == "worker" && name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).enterName)),
      );
      return;
    }

    if (role == "employer" && companyName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).enterCompanyName)),
      );
      return;
    }

    if (firstProfileCreation) {
      final identity =
          role == 'employer' ? contactPersonController.text.trim() : name;
      if (identity.split(RegExp(r'\s+')).length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).enterFullName),
        ));
        return;
      }
      final professionError = RegistrationWizardSteps.validate(
        RegistrationWizardStep.professionOrCompany,
        role: role,
        trade: tradeController.text,
        companyName: companyName,
      );
      final addressError = RegistrationWizardSteps.validate(
        RegistrationWizardStep.address,
        role: role,
        addressLine1: locationController.text,
        townCity: locationTownCityController.text,
        postcode: locationPostcodeController.text,
        country: locationCountryController.text,
      );
      final error = (role == 'worker' && selectedTradeIds.isEmpty)
          ? 'Select a trade from the list.'
          : professionError ?? addressError;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error)),
        );
        return;
      }
    }

    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).enterPhone)),
      );
      return;
    }

    final profileEmail = currentProfileEmail();
    final billingEmail = billingEmailController.text.trim();
    final wasFirstProfileCreation = firstProfileCreation;
    final phoneChanged =
        RegistrationValidationService.normalizePhone(loadedPhone) !=
            normalizedPhone;
    final loadedProfileEmail =
        role == "employer" ? loadedBillingEmail : loadedEmail;
    final emailChanged = RegistrationLifecycle.requiresEmailChangeVerification(
      creatingProfile: firstProfileCreation,
      currentEmail: profileEmail,
      loadedEmail: loadedProfileEmail,
    );
    final validProfileEmail =
        RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$").hasMatch(profileEmail);
    if (!validProfileEmail) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).validEmail)),
      );
      return;
    }

    final shouldRequestLegalAcceptance =
        firstProfileCreation && !legalAcceptedForCurrentVersion;

    if (shouldRequestLegalAcceptance) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).acceptLegalFirst),
        ),
      );
      return;
    }

    await refreshEmailVerification(silent: true);
    if (!mounted ||
        normalizePhoneValue(phoneController.text) != normalizedPhone ||
        normalizeEmailValue(currentProfileEmail()) !=
            normalizeEmailValue(profileEmail)) {
      return;
    }
    final authUser = FirebaseAuth.instance.currentUser;
    final emailIsVerified = isCurrentEmailVerified();
    final requireSmsPhoneVerification = role == "employer";
    var phoneIsVerified =
        requireSmsPhoneVerification && isCurrentPhoneVerified();

    if (emailChanged || firstProfileCreation) {
      final emailAvailability =
          await RegistrationValidationService().checkEmailAvailability(
        profileEmail,
      );
      if (!mounted ||
          normalizeEmailValue(currentProfileEmail()) !=
              normalizeEmailValue(profileEmail)) {
        return;
      }
      if (!emailAvailability.available) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              emailAvailability.blockingMessage ??
                  "An active account with this email address already exists.",
            ),
          ),
        );
        return;
      }
    }

    if (phoneChanged || firstProfileCreation) {
      final phoneAvailability =
          await RegistrationValidationService().checkPhoneAvailability(phone);
      if (!mounted ||
          normalizePhoneValue(phoneController.text) != normalizedPhone) {
        return;
      }
      if (!phoneAvailability.available) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              phoneAvailability.blockingMessage ??
                  "An active account with this phone number already exists.",
            ),
          ),
        );
        return;
      }
    }

    if (firstProfileCreation &&
        !RegistrationLifecycle.canComplete(
          role: role,
          emailVerified: emailIsVerified,
          phoneVerified: phoneIsVerified,
        )) {
      if (emailIsVerified && requireSmsPhoneVerification && !phoneIsVerified) {
        final verified = await verifyPhoneFromDialog();
        if (!verified) return;
        phoneIsVerified = isCurrentPhoneVerified();
        if (!phoneIsVerified) return;
      } else {
        await showVerificationRequiredDialog(
          requireEmail: !emailIsVerified,
          requirePhone: requireSmsPhoneVerification && !phoneIsVerified,
        );
        return;
      }
    }

    if (!firstProfileCreation &&
        requireSmsPhoneVerification &&
        phoneChanged &&
        !phoneIsVerified) {
      final verified = await verifyPhoneFromDialog();
      if (!verified) return;
      phoneIsVerified = isCurrentPhoneVerified();
      if (!phoneIsVerified) return;
    }

    if (requireSmsPhoneVerification &&
        phoneIsVerified &&
        (phoneChanged || firstProfileCreation)) {
      final finalPhoneAvailability =
          await RegistrationValidationService().checkPhoneAvailability(phone);
      if (!finalPhoneAvailability.available) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              finalPhoneAvailability.blockingMessage ??
                  "An active account with this phone number already exists.",
            ),
          ),
        );
        return;
      }
    }

    setState(() => loading = true);

    try {
      var emailChangeVerificationSent = false;
      if (emailChanged && authUser != null) {
        await authUser.verifyBeforeUpdateEmail(profileEmail);
        emailChangeVerificationSent = true;
      }

      var savedHeaderImageUrl = headerImageUrl;
      if (headerImageFile != null) {
        final ref = FirebaseStorage.instance.ref().child(
              "profile_headers/${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg",
            );
        await ref.putFile(headerImageFile!);
        savedHeaderImageUrl = await ref.getDownloadURL();
      }

      final cleanedPhones = extraPhones
          .map((phone) => phone.trim())
          .where((phone) => phone.isNotEmpty)
          .toList();
      final profileAddress = profileAddressControllers().value();
      final profileLocation = profileAddress.singleLine.isNotEmpty
          ? profileAddress.singleLine
          : locationController.text.trim();

      final profileData = <String, dynamic>{
        "role": role,
        "email": profileEmail,
        "normalizedEmail": normalizeEmailValue(profileEmail),
        "phone": phone,
        "normalizedPhone": normalizedPhone,
        "phoneVerificationRequired": requireSmsPhoneVerification,
        "phoneVerificationProviderConfigured": requireSmsPhoneVerification,
        "bio": bioController.text.trim(),
        "description": bioController.text.trim(),
        "location": profileLocation,
        "address": profileLocation,
        "addressLine1": profileAddress.addressLine1,
        "addressLine2": profileAddress.addressLine2,
        "addressLine3": profileAddress.addressLine3,
        "townCity": profileAddress.townCity,
        "city": profileAddress.townCity,
        "town": profileAddress.townCity,
        "county": profileAddress.county,
        "postcode": profileAddress.postcode,
        "country": profileAddress.country,
        "updatedAt": FieldValue.serverTimestamp(),
      };
      if (firstProfileCreation) {
        final draft = await FirebaseFirestore.instance
            .collection('pending_registrations')
            .doc(userId)
            .get();
        final draftData = draft.data();
        if (draftData != null &&
            const {'google', 'apple', 'facebook'}
                .contains(draftData['authMethod'])) {
          profileData['authMethod'] = draftData['authMethod'];
          if (draftData['authPreferences'] is Map) {
            profileData['authPreferences'] =
                Map<String, dynamic>.from(draftData['authPreferences'] as Map);
          }
          if (draftData['settings'] is Map) {
            profileData['settings'] =
                Map<String, dynamic>.from(draftData['settings'] as Map);
          }
        }
      }
      if (!emailChanged && emailIsVerified) {
        final currentEmail = currentProfileEmail();
        profileData["emailVerified"] = true;
        profileData["verifiedEmail"] = currentEmail;
        profileData["verifiedNormalizedEmail"] =
            normalizeEmailValue(currentEmail);
      } else {
        profileData["emailVerified"] = false;
        profileData["emailVerifiedAt"] = FieldValue.delete();
        profileData["verifiedEmail"] = FieldValue.delete();
        profileData["verifiedNormalizedEmail"] = FieldValue.delete();
      }
      if (!phoneIsVerified) {
        profileData["phoneVerified"] = false;
        profileData["phoneVerifiedAt"] = FieldValue.delete();
        profileData["verifiedPhone"] = FieldValue.delete();
        profileData["verifiedNormalizedPhone"] = FieldValue.delete();
      } else {
        profileData["phoneVerified"] = true;
        profileData["phoneVerifiedAt"] = FieldValue.serverTimestamp();
        profileData["verifiedPhone"] = phone;
        profileData["verifiedNormalizedPhone"] = normalizedPhone;
      }

      final savedPhotoUrl = photoUrl?.trim();
      if (savedPhotoUrl != null && savedPhotoUrl.isNotEmpty) {
        profileData["photo"] = savedPhotoUrl;
        profileData["avatarUrl"] = savedPhotoUrl;
        profileData["photoUrl"] = savedPhotoUrl;
        profileData["profilePhotoUrl"] = savedPhotoUrl;
        if (role == "employer") {
          profileData["companyLogo"] = savedPhotoUrl;
          profileData["companyLogoUrl"] = savedPhotoUrl;
          profileData["companyAvatarUrl"] = savedPhotoUrl;
        }
      }

      var savedBillingEmailVerified = billingEmailVerified;

      if (role == "worker") {
        profileData.addAll({
          "name": name,
          "nickname": nicknameController.text.trim(),
          "username": nicknameController.text.trim(),
          if (selectedTradeIds.isNotEmpty)
            ...JobTaxonomyService.workerTradeFields(selectedTradeIds),
          "experience": experienceController.text.trim(),
          "experienceYears":
              int.tryParse(experienceYearsController.text.trim()),
          "experienceMonths":
              int.tryParse(experienceMonthsController.text.trim()),
          "permits": permitsController.text.trim(),
          "qualifications": qualificationsController.text.trim(),
          "certificationsText": certificationsText,
          "certifications": splitLines(certificationsText),
          "education": educationController.text.trim(),
          "previousWork": previousWorkController.text.trim(),
          "references": cleanedReferences(),
          "rate": FieldValue.delete(),
        });
      }

      if (role == "employer") {
        final verifiedByAuth = !emailChanged &&
            authUser?.email?.toLowerCase() == billingEmail.toLowerCase() &&
            authUser?.emailVerified == true;
        final nextBillingEmailVerified = verifiedByAuth ||
            (!emailChanged &&
                billingEmailVerified &&
                normalizeEmailValue(billingEmail) ==
                    normalizeEmailValue(verifiedNormalizedEmail.isNotEmpty
                        ? verifiedNormalizedEmail
                        : verifiedEmail));
        savedBillingEmailVerified = nextBillingEmailVerified;
        final registeredOfficeAddress =
            registeredOfficeAddressControllers().value();
        final billingPostalAddress = billingPostalAddressControllers().value();
        final invoiceDetails = {
          "legalCompanyName": invoiceLegalCompanyNameController.text.trim(),
          "tradingName": invoiceTradingNameController.text.trim(),
          "companyRegistrationNumber":
              invoiceCompanyNumberController.text.trim(),
          "registeredOfficeAddress": registeredOfficeAddress.singleLine,
          "registeredOfficeAddressLine1": registeredOfficeAddress.addressLine1,
          "registeredOfficeAddressLine2": registeredOfficeAddress.addressLine2,
          "registeredOfficeAddressLine3": registeredOfficeAddress.addressLine3,
          "registeredOfficeTownCity": registeredOfficeAddress.townCity,
          "registeredOfficeCounty": registeredOfficeAddress.county,
          "registeredOfficePostcode": registeredOfficeAddress.postcode,
          "registeredOfficeCountry": registeredOfficeAddress.country,
          "billingAddress": billingPostalAddress.singleLine,
          "billingAddressLine1": billingPostalAddress.addressLine1,
          "billingAddressLine2": billingPostalAddress.addressLine2,
          "billingAddressLine3": billingPostalAddress.addressLine3,
          "billingTownCity": billingPostalAddress.townCity,
          "billingCounty": billingPostalAddress.county,
          "billingPostcode": billingPostalAddress.postcode,
          "billingCountry": billingPostalAddress.country,
          "billingContactName": invoiceBillingContactNameController.text.trim(),
          "billingEmail": billingEmail,
          "vatNumber": invoiceVatNumberController.text.trim(),
          "purchaseOrderReference": invoicePurchaseOrderController.text.trim(),
          "paymentContactPhone": invoicePaymentPhoneController.text.trim(),
        };
        profileData.addAll({
          "companyName": companyName,
          "name": companyName,
          "displayName": companyName,
          "email": billingEmail,
          "billingEmail": billingEmail,
          "billingEmailProvided": true,
          "billingEmailVerified": nextBillingEmailVerified,
          "billingEmailVerifiedAt": nextBillingEmailVerified
              ? FieldValue.serverTimestamp()
              : FieldValue.delete(),
          "verifiedEmail":
              nextBillingEmailVerified ? billingEmail : FieldValue.delete(),
          "verifiedNormalizedEmail": nextBillingEmailVerified
              ? normalizeEmailValue(billingEmail)
              : FieldValue.delete(),
          "billing": {
            "billingEmail": billingEmail,
            "billingEmailVerified": nextBillingEmailVerified,
            "billingEmailVerifiedAt": nextBillingEmailVerified
                ? FieldValue.serverTimestamp()
                : FieldValue.delete(),
            "invoiceDetails": invoiceDetails,
            "updatedAt": FieldValue.serverTimestamp(),
          },
          "invoiceDetails": invoiceDetails,
          "website": websiteController.text.trim(),
          "contactPerson": contactPersonController.text.trim(),
          "contactName": contactPersonController.text.trim(),
          "phones": cleanedPhones,
          "companyGoals": companyGoalsController.text.trim(),
          "companyAdvantages": companyAdvantagesController.text.trim(),
          "companyClients": companyClientsController.text.trim(),
          "companyWhoWeAre": companyWhoWeAreController.text.trim(),
          "companyHistory": companyHistoryController.text.trim(),
        });
      }

      if (savedHeaderImageUrl != null && savedHeaderImageUrl.isNotEmpty) {
        profileData["profileHeaderImage"] = savedHeaderImageUrl;
        profileData["headerImage"] = savedHeaderImageUrl;
        profileData["headerImageUrl"] = savedHeaderImageUrl;
        profileData["backgroundImageUrl"] = savedHeaderImageUrl;
        profileData["coverPhotoUrl"] = savedHeaderImageUrl;
      }
      if (portfolio.isNotEmpty) {
        profileData["portfolio"] = portfolio;
      }
      if (companyPhotos.isNotEmpty) {
        profileData["companyPhotos"] = companyPhotos;
      }

      if (firstProfileCreation) {
        debugPrint("REGISTRATION FINALIZATION START: uid=$userId");
        profileData.addAll({
          "uid": userId,
          "active": true,
          "deleted": false,
          "accountDeleted": false,
          "anonymised": false,
          "draft": false,
          "pendingRegistration": false,
          "registrationFinalizedAt": FieldValue.serverTimestamp(),
          "profileCreated": true,
          "profileComplete": true,
          "onboardingComplete": true,
          "onboardingTourPending": true,
          "onboardingTourCompleted": false,
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "legalAccepted": true,
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "legalAcceptedAt": FieldValue.serverTimestamp(),
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "acceptedPolicyVersion": LegalDocuments.policyVersion,
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "acceptedDocuments": LegalDocuments.acceptedMapForRole(role),
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "acceptedDocumentIds": LegalDocuments.acceptedIdsForRole(role),
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "legalVersion": LegalDocuments.policyVersion,
          if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion)
            "onboardingLegalStepComplete": true,
        });
      } else {
        profileData.addAll({
          "profileComplete": true,
          "onboardingComplete": true,
        });
      }

      debugPrint("PROFILE CREATION START: uid=$userId");
      if (wasFirstProfileCreation) {
        await FirebaseAuth.instance.currentUser?.getIdToken(true);
      }
      await RegistrationValidationService().updatePhoneIndexesForUser(
        uid: userId,
        phone: phone,
        previousPhone: loadedPhone,
      );
      await RegistrationValidationService().updateEmailIndexesForUser(
        uid: userId,
        email: profileEmail,
        previousEmail: loadedProfileEmail,
      );
      if (wasFirstProfileCreation) {
        await RegistrationLifecycle.finalize(
          uid: userId,
          profileData: profileData,
        );
      } else {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .set(profileData, SetOptions(merge: true));
      }
      debugPrint("PROFILE CREATION SUCCESS: uid=$userId");

      if (!mounted) return;

      setState(() {
        loading = false;
        headerImageUrl = savedHeaderImageUrl;
        headerImageFile = null;
        replaceExtraPhones(cleanedPhones);
        firstProfileCreation = false;
        phoneVerified = phoneIsVerified;
        emailVerified = !emailChanged && emailIsVerified;
        billingEmailVerified = emailChanged ? false : savedBillingEmailVerified;
        loadedEmail = profileEmail;
        loadedBillingEmail = billingEmail;
        loadedPhone = phone;
        if (phoneIsVerified) {
          verifiedPhone = phone;
          verifiedNormalizedPhone = normalizedPhone;
        }
        if (!emailChanged && emailIsVerified) {
          verifiedEmail = currentProfileEmail();
          verifiedNormalizedEmail = normalizeEmailValue(currentProfileEmail());
        } else if (emailChanged) {
          verifiedEmail = "";
          verifiedNormalizedEmail = "";
        }
        if (shouldRequestLegalAcceptance || legalAcceptedForCurrentVersion) {
          legalAcceptedForCurrentVersion = true;
        }
      });

      if (!wasFirstProfileCreation && mounted) {
        if (emailChanged && emailChangeVerificationSent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text(mobileStrings(context).verificationSentTo(profileEmail)),
            ),
          );
        }
        if (requireSmsPhoneVerification &&
            phoneChanged &&
            !phoneIsVerified &&
            mounted) {
          await verifyPhoneFromDialog();
        }
      }
      if (!mounted) return;

      if (widget.onProfileSaved != null) {
        if (wasFirstProfileCreation) {
          StroykaActionFeedback.showSuccess(
            context,
            semanticLabel: mobileStrings(context).registrationCompleted,
          );
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              title: Text(mobileStrings(dialogContext).profileReady),
              content: Text(role == 'employer'
                  ? mobileStrings(dialogContext).companyProfileIntro
                  : mobileStrings(dialogContext).workerProfileIntro),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(mobileStrings(dialogContext).continueAction),
                ),
              ],
            ),
          );
          if (!mounted) return;
        }
        await widget.onProfileSaved!.call();
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint("Save profile error: $e");
      if (!mounted) return;
      setState(() => loading = false);
      StroykaActionFeedback.showError(
        context,
        message: mobileStrings(context).couldNotSaveProfile,
        semanticLabel: mobileStrings(context).couldNotSaveProfile,
      );
    }
  }

  Widget buildHeaderBackgroundPicker() {
    final hasHeaderImage = headerImageFile != null ||
        (headerImageUrl != null && headerImageUrl!.isNotEmpty);
    final webRemoteHeaderUrl =
        kIsWeb && headerImageFile == null ? headerImageUrl?.trim() : null;
    final showWebRemoteHeader =
        webRemoteHeaderUrl != null && webRemoteHeaderUrl.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          mobileStrings(context).profileHeaderBackground,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 118,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              image: hasHeaderImage && !showWebRemoteHeader
                  ? DecorationImage(
                      image: headerImageFile != null
                          ? FileImage(headerImageFile!) as ImageProvider
                          : appCachedImageProvider(headerImageUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (showWebRemoteHeader)
                  AppCachedImage(
                    imageUrl: webRemoteHeaderUrl,
                    fit: BoxFit.cover,
                  ),
                Container(
                  alignment: Alignment.center,
                  color:
                      Colors.black.withValues(alpha: hasHeaderImage ? 0.20 : 0),
                  child: OutlinedButton.icon(
                    onPressed: pickHeaderImage,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(
                      hasHeaderImage
                          ? mobileStrings(context).changeBackground
                          : mobileStrings(context).chooseBackground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
  }

  Future<void> cancelRegistration() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mobileStrings(dialogContext).cancelRegistrationQuestion),
        content: Text(mobileStrings(dialogContext).discardWarn),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(mobileStrings(dialogContext).keepRegistering),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(mobileStrings(dialogContext).discardRegistration),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    try {
      final navigator = Navigator.of(context);
      await RegistrationLifecycle.cancel(
          user: FirebaseAuth.instance.currentUser!);
      if (mounted && widget.signedOutBuilder != null) {
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: widget.signedOutBuilder!),
          (route) => false,
        );
      }
    } catch (error) {
      debugPrint('REGISTRATION_DISCARD_ERROR: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is StateError
              ? error.message
              : mobileStrings(context).discardConnection),
        ));
      }
    }
  }

  void backRegistrationStep() {
    final previous =
        RegistrationLifecycle.previousCompletionStep(completionStep);
    if (previous < 0) {
      setState(() => editingRegistrationDetails = true);
    } else {
      setState(() => completionStep = previous);
    }
  }

  Future<void> continueFromRegistrationDetails() async {
    if (loading) return;
    if (role == 'worker' && selectedTradeIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(mobileStrings(context).selectTradeList),
      ));
      return;
    }
    final email = currentProfileEmail().trim();
    final identity = role == 'employer'
        ? contactPersonController.text.trim()
        : nameController.text.trim();
    final address = profileAddressControllers().value();
    final errors = [
      if (identity.split(RegExp(r'\s+')).length < 2)
        'Enter your first and last name.',
      RegistrationWizardSteps.validate(
        RegistrationWizardStep.professionOrCompany,
        role: role,
        trade: tradeController.text,
        companyName: companyController.text,
      ),
      RegistrationWizardSteps.validate(
        RegistrationWizardStep.address,
        role: role,
        addressLine1: address.addressLine1,
        townCity: address.townCity,
        postcode: address.postcode,
        country: address.country,
      ),
      RegistrationWizardSteps.validate(RegistrationWizardStep.email,
          role: role, email: email),
      RegistrationWizardSteps.validate(RegistrationWizardStep.phone,
          role: role, phone: phoneController.text),
    ].whereType<String>().toList();
    if (errors.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errors.first)),
      );
      return;
    }
    setState(() => loading = true);
    try {
      final normalizedEmail = normalizeEmailValue(email);
      final emailIsVerified = isCurrentEmailVerified();
      if (emailIsVerified) {
        await FirebaseAuth.instance.currentUser?.getIdToken(true);
      }
      await setRegistrationState({
        'registrationName': identity,
        'name': role == 'employer' ? companyController.text.trim() : identity,
        'registrationPosition': tradeController.text.trim(),
        if (role == 'worker' && selectedTradeIds.isNotEmpty)
          ...JobTaxonomyService.workerTradeFields(selectedTradeIds),
        'registrationCompanyName': companyController.text.trim(),
        'contactPerson': contactPersonController.text.trim(),
        'email': email,
        'normalizedEmail': normalizedEmail,
        'emailVerified': emailIsVerified,
        if (!emailIsVerified) ...{
          'verifiedEmail': FieldValue.delete(),
          'verifiedNormalizedEmail': FieldValue.delete(),
          'emailVerifiedAt': FieldValue.delete(),
        },
        if (role == 'employer') ...{
          'billingEmail': email,
          'billingEmailVerified': emailIsVerified,
        },
        'phone': phoneController.text.trim(),
        'normalizedPhone': normalizePhoneValue(phoneController.text),
        'addressLine1': address.addressLine1,
        'addressLine2': address.addressLine2,
        'addressLine3': address.addressLine3,
        'townCity': address.townCity,
        'county': address.county,
        'postcode': address.postcode,
        'country': address.country,
        'location': address.addressLine1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() => editingRegistrationDetails = false);
    } catch (error) {
      debugPrint('REGISTRATION_DETAILS_SAVE_ERROR: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).saveRegDetailsError),
        ));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget buildRegistrationDetailsEditor() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(mobileStrings(context).reviewRegistration,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 16),
      TextField(
        controller:
            role == 'employer' ? contactPersonController : nameController,
        decoration: InputDecoration(labelText: mobileStrings(context).fullName),
      ),
      const SizedBox(height: 12),
      TextField(
        controller:
            role == 'employer' ? billingEmailController : emailController,
        keyboardType: TextInputType.emailAddress,
        onChanged: handleRegistrationEmailChanged,
        decoration: InputDecoration(labelText: mobileStrings(context).email),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: phoneController,
        keyboardType: TextInputType.phone,
        onChanged: handleRegistrationPhoneChanged,
        decoration:
            InputDecoration(labelText: mobileStrings(context).phoneNumber),
      ),
      const SizedBox(height: 12),
      if (role == 'employer')
        TextField(
          controller: companyController,
          decoration:
              InputDecoration(labelText: mobileStrings(context).companyName),
        )
      else
        TradeSelector(
          tradeIds: selectedTradeIds,
          legacyTrade: tradeController.text,
          onChanged: updateSelectedTrades,
        ),
      const SizedBox(height: 12),
      UkPostalAddressForm(
        controllers: profileAddressControllers(),
        postcodeLabel: mobileStrings(context).postcode,
        addressLine1Label: mobileStrings(context).addressLine1,
      ),
    ]);
  }

  Widget buildAvatar() {
    return GestureDetector(
      onTap: uploadingAvatar ? null : pickAndUploadAvatar,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AppCachedCircleAvatar(
            imageUrl: photoUrl,
            fallbackIcon: Icons.camera_alt,
            radius: 50,
            backgroundColor: Colors.grey.shade300,
            iconSize: 30,
          ),
          if (uploadingAvatar) const CircularProgressIndicator(),
        ],
      ),
    );
  }

  ImageProvider? profileHeaderImageProvider() {
    if (headerImageFile != null) return FileImage(headerImageFile!);
    final url = headerImageUrl?.trim();
    if (url != null && url.isNotEmpty) return appCachedImageProvider(url);
    return null;
  }

  Widget buildProfileCreationHeader() {
    final title = role == "employer"
        ? (companyController.text.trim().isNotEmpty
            ? companyController.text.trim()
            : contactPersonController.text.trim().isNotEmpty
                ? contactPersonController.text.trim()
                : "Company profile")
        : (nameController.text.trim().isNotEmpty
            ? nameController.text.trim()
            : "Worker profile");
    final subtitle = role == "employer"
        ? (contactPersonController.text.trim().isNotEmpty
            ? contactPersonController.text.trim()
            : "Company account")
        : (tradeController.text.trim().isNotEmpty
            ? tradeController.text.trim()
            : "Worker account");
    final headerImage = profileHeaderImageProvider();
    final hasHeaderImage = headerImage != null;
    final webRemoteHeaderUrl =
        kIsWeb && headerImageFile == null ? headerImageUrl?.trim() : null;
    final showWebRemoteHeader =
        webRemoteHeaderUrl != null && webRemoteHeaderUrl.isNotEmpty;

    return AppCard(
      margin: const EdgeInsets.fromLTRB(0, 0, 0, 16),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 210,
          child: DecoratedBox(
            decoration: BoxDecoration(
              image: hasHeaderImage && !showWebRemoteHeader
                  ? DecorationImage(
                      image: headerImage,
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (showWebRemoteHeader)
                  AppCachedImage(
                    imageUrl: webRemoteHeaderUrl,
                    fit: BoxFit.cover,
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black
                            .withValues(alpha: hasHeaderImage ? 0.10 : 0),
                        Colors.black
                            .withValues(alpha: hasHeaderImage ? 0.20 : 0),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: CustomPaint(
                    painter: BlueprintDecorationPainter(
                      fillColor: Colors.white.withValues(alpha: 0.82),
                      lineColor:
                          AppColors.blueprintLine.withValues(alpha: 0.55),
                      gridColor:
                          AppColors.blueprintLine.withValues(alpha: 0.20),
                      radius: 12,
                      subtle: true,
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: uploadingAvatar
                                      ? null
                                      : pickAndUploadAvatar,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.center,
                                    children: [
                                      StroykaAvatar(
                                        imageUrl: photoUrl,
                                        fallbackIcon: role == "employer"
                                            ? Icons.business
                                            : Icons.person,
                                        size: 88,
                                      ),
                                      Positioned(
                                        right: -8,
                                        bottom: -8,
                                        child: Material(
                                          color: AppColors.navy
                                              .withValues(alpha: 0.90),
                                          shape: const CircleBorder(),
                                          child: SizedBox(
                                            width: 34,
                                            height: 34,
                                            child: uploadingAvatar
                                                ? const Padding(
                                                    padding: EdgeInsets.all(8),
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons.photo_camera_outlined,
                                                    color: Colors.white,
                                                    size: 18,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  subtitle,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Tooltip(
                              message: mobileStrings(context).chooseBackground,
                              child: Material(
                                color: AppColors.navy.withValues(alpha: 0.90),
                                shape: const CircleBorder(),
                                child: IconButton(
                                  onPressed: pickHeaderImage,
                                  icon: const Icon(
                                    Icons.photo_camera_outlined,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// PORTFOLIO
  Widget buildPortfolioPreview() {
    if (role != "worker") return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              mobileStrings(context).workGallery,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextButton(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PortfolioScreen(),
                  ),
                );
              },
              child: Text(mobileStrings(context).edit),
            ),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<String>>(
          stream: portfolioUrlsStream(userId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const LinearProgressIndicator();
            }

            final photos = snapshot.data!;
            if (photos.isEmpty) {
              return Text(mobileStrings(context).noWorkPhotos);
            }

            return AppPhotoGridGallery(imageUrls: photos);
          },
        ),
      ],
    );
  }

  Widget buildCompanyGalleryEditor() {
    if (role != "employer") return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                mobileStrings(context).companyGallery,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            OutlinedButton.icon(
              onPressed:
                  uploadingCompanyPhotos ? null : pickAndUploadCompanyPhotos,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(uploadingCompanyPhotos
                  ? mobileStrings(context).uploading
                  : mobileStrings(context).add),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (uploadingCompanyPhotos) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        if (companyPhotos.isEmpty)
          Text(mobileStrings(context).noCompanyPhotos)
        else
          AppPhotoGridGallery(
            imageUrls: companyPhotos,
            overlayBuilder: (context, index, photo) {
              return Positioned(
                top: 6,
                right: 6,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: mobileStrings(context).removePhoto,
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: uploadingCompanyPhotos
                        ? null
                        : () => removeCompanyPhoto(photo),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget buildVerificationPanel() {
    final emailVerified = isCurrentEmailVerified();
    final phoneVerified = isCurrentPhoneVerified();
    final showPhoneVerification = role == "employer";
    return StroykaSurface(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            mobileStrings(context).verification,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                emailVerified ? Icons.verified : Icons.mark_email_unread,
                color: emailVerified ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  emailVerified
                      ? mobileStrings(context).emailVerified
                      : mobileStrings(context).emailNotVerified,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed:
                    sendingEmailVerification || refreshingEmailVerification
                        ? null
                        : (emailVerified
                            ? refreshEmailVerification
                            : sendEmailVerification),
                child: Text(emailVerified
                    ? mobileStrings(context).refresh
                    : mobileStrings(context).sendLink),
              ),
            ],
          ),
          if (showPhoneVerification) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  phoneVerified ? Icons.verified : Icons.sms_failed_outlined,
                  color: phoneVerified ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    phoneVerified
                        ? mobileStrings(context).phoneVerified
                        : mobileStrings(context).phoneNotVerified,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: verifyPhoneFromDialog,
                  child: Text(phoneVerified
                      ? mobileStrings(context).refresh
                      : mobileStrings(context).verify),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget buildInvoiceDetailsForm() {
    return const SizedBox.shrink();
  }

  Future<void> nextProfileCompletionStep() async {
    if (loading) return;
    final step = completionSteps[completionStep];
    if (step == ProfileCompletionStep.emailVerification) {
      final verified = await refreshEmailVerification(silent: true);
      if (!mounted) return;
      if (!verified) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).verifyBeforeContinue),
        ));
        return;
      }
    } else if (!step.canContinue(
      emailVerified: isCurrentEmailVerified(),
      phoneVerified: isCurrentPhoneVerified(),
    )) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(mobileStrings(context).verifyPhoneBeforeContinue),
      ));
      return;
    }
    if (completionStep < completionSteps.length - 1) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => completionStep++);
    } else {
      await saveProfile();
    }
  }

  Widget buildProfileCompletionWizard() {
    if (!kIsWeb && editingRegistrationDetails) {
      return buildRegistrationDetailsEditor();
    }
    final step = completionSteps[completionStep];
    final stepNumber = RegistrationWizardSteps.count + completionStep + 1;
    final total = RegistrationWizardSteps.count + completionSteps.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(mobileStrings(context).stepOf(stepNumber, total),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: stepNumber / total),
        const SizedBox(height: 20),
        switch (step) {
          ProfileCompletionStep.emailVerification => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!kIsWeb)
                  TextButton.icon(
                    onPressed: loading ? null : backRegistrationStep,
                    icon: const Icon(Icons.arrow_back),
                    label: Text(mobileStrings(context).backToDetails),
                  ),
                Text(mobileStrings(context).verifyYourEmail,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(currentProfileEmail()),
                TextButton(
                  onPressed: loading ||
                          sendingEmailVerification ||
                          refreshingEmailVerification
                      ? null
                      : () => editRegistrationContact(email: true),
                  child: Text(mobileStrings(context).changeEmail),
                ),
                const SizedBox(height: 10),
                Text(mobileStrings(context).openVerificationEmail),
                buildInlineVerificationStatus(
                  verified: isCurrentEmailVerified(),
                  verifiedText: 'Email verified',
                  unverifiedText: 'Awaiting verification',
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  OutlinedButton(
                    onPressed:
                        sendingEmailVerification ? null : sendEmailVerification,
                    child: Text(mobileStrings(context).sendVerificationLink),
                  ),
                  TextButton(
                    onPressed: () => refreshEmailVerification(),
                    child: Text(mobileStrings(context).refreshStatus),
                  ),
                ]),
              ],
            ),
          ProfileCompletionStep.phoneVerification => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mobileStrings(context).verifyYourPhone,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(phoneController.text.trim()),
                TextButton(
                  onPressed: loading
                      ? null
                      : () => editRegistrationContact(email: false),
                  child: Text(mobileStrings(context).changePhone),
                ),
                const SizedBox(height: 10),
                Text(mobileStrings(context).smsIntro),
                buildInlineVerificationStatus(
                  verified: isCurrentPhoneVerified(),
                  verifiedText: 'Phone verified',
                  unverifiedText: 'Awaiting verification',
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: verifyPhoneFromDialog,
                  child: Text(mobileStrings(context).sendSmsCode),
                ),
              ],
            ),
          ProfileCompletionStep.optionalDetails => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mobileStrings(context).addProfileDetails,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(mobileStrings(context).optionalProfileDetails),
                const SizedBox(height: 16),
                if (role == 'worker') ...[
                  TextField(
                    controller: experienceController,
                    maxLines: 2,
                    decoration: InputDecoration(
                        labelText: mobileStrings(context).experience),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: certificationsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                        labelText: mobileStrings(context).certificates),
                  ),
                ] else ...[
                  TextField(
                    controller: websiteController,
                    decoration: InputDecoration(
                        labelText: mobileStrings(context).website),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: bioController,
                  maxLines: 3,
                  decoration:
                      InputDecoration(labelText: mobileStrings(context).about),
                ),
              ],
            ),
        },
      ],
    );
  }

  Widget buildForm() {
    ensureReferenceControllerCount();
    final inlineEmailVerified = isCurrentEmailVerified();
    final inlinePhoneVerified = isCurrentPhoneVerified();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        buildProfileCreationHeader(),
        const SizedBox(height: 20),

        DropdownButtonFormField<String>(
          initialValue: role,
          decoration: InputDecoration(
            labelText: mobileStrings(context).accountType,
            border: const StroykaInputBorder(),
          ),
          items: [
            DropdownMenuItem(
                value: "worker", child: Text(mobileStrings(context).worker)),
            DropdownMenuItem(
                value: "employer",
                child: Text(mobileStrings(context).employer)),
          ],
          onChanged: (value) => setState(() {
            role = value!;
            if (firstProfileCreation) {
              legalAcceptedForCurrentVersion = false;
            }
          }),
        ),

        const SizedBox(height: 20),

        if (role == "worker") ...[
          TextField(
            controller: nameController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: mobileStrings(context).name),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            onChanged: handleRegistrationEmailChanged,
            decoration:
                InputDecoration(labelText: mobileStrings(context).email),
          ),
          buildInlineVerificationStatus(
            verified: inlineEmailVerified,
            verifiedText: "Verified",
            unverifiedText: "Not verified",
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            onChanged: handleRegistrationPhoneChanged,
            decoration:
                InputDecoration(labelText: mobileStrings(context).phone),
          ),
          buildInlineVerificationStatus(
            verified: inlinePhoneVerified,
            verifiedText: "Verified",
            unverifiedText: "Not verified",
          ),
          const SizedBox(height: 12),
        ],

        /// 🔥 WORKER
        if (role == "worker") ...[
          TextField(
            controller: nicknameController,
            decoration: InputDecoration(
              labelText: mobileStrings(context).nickname,
              hintText: mobileStrings(context).nicknameHelp,
            ),
          ),
          const SizedBox(height: 12),
          TradeSelector(
            tradeIds: selectedTradeIds,
            legacyTrade: tradeController.text,
            onChanged: updateSelectedTrades,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: experienceYearsController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).experienceYears,
                    hintText: mobileStrings(context).years,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: experienceMonthsController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).months,
                    hintText: mobileStrings(context).months,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
              controller: experienceController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: mobileStrings(context).experienceDetails,
                hintText: mobileStrings(context).mainSkillsHint,
              )),
          const SizedBox(height: 12),
          TextField(
            controller: permitsController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: mobileStrings(context).permitsLicences,
              hintText: mobileStrings(context).permitHint,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: qualificationsController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: mobileStrings(context).qualifications,
              hintText: mobileStrings(context).qualificationHint,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: certificationsController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: mobileStrings(context).certifications,
              hintText: mobileStrings(context).certificationHint,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: educationController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: mobileStrings(context).educationOptional,
              hintText: mobileStrings(context).educationHint,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: previousWorkController,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: mobileStrings(context).previousWork,
              hintText: mobileStrings(context).previousWorkHint,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            mobileStrings(context).referencesOptional,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...references.asMap().entries.map((entry) {
            final index = entry.key;
            final controllers = referenceControllers[index];

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: controllers["name"],
                    decoration: InputDecoration(
                      labelText: mobileStrings(context).refereeName,
                      hintText: mobileStrings(context).name,
                    ),
                    onChanged: (value) =>
                        updateReferenceValue(index, "name", value),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controllers["company"],
                    decoration: InputDecoration(
                      labelText: mobileStrings(context).companyRole,
                      hintText: mobileStrings(context).referenceHint,
                    ),
                    onChanged: (value) =>
                        updateReferenceValue(index, "company", value),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controllers["phone"],
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: mobileStrings(context).phone,
                      hintText: mobileStrings(context).contactPhone,
                    ),
                    onChanged: (value) =>
                        updateReferenceValue(index, "phone", value),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controllers["email"],
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: mobileStrings(context).email,
                            hintText: mobileStrings(context).contactEmail,
                          ),
                          onChanged: (value) =>
                              updateReferenceValue(index, "email", value),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => removeReferenceAt(index),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: addReference,
            icon: const Icon(Icons.add),
            label: Text(mobileStrings(context).addReference),
          ),
        ],

        /// 🔥 EMPLOYER
        if (role == "employer") ...[
          TextField(
            controller: companyController,
            onChanged: (_) => setState(() {}),
            decoration:
                InputDecoration(labelText: mobileStrings(context).companyName),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: billingEmailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            onChanged: handleRegistrationEmailChanged,
            decoration: InputDecoration(
              labelText: mobileStrings(context).companyBillingEmail,
              helperText: mobileStrings(context).billingEmailHelp,
            ),
          ),
          buildInlineVerificationStatus(
            verified: isCurrentEmailVerified(),
            verifiedText: "Verified",
            unverifiedText: "Not verified",
          ),
          buildInvoiceDetailsForm(),
          const SizedBox(height: 12),
          TextField(
            controller: websiteController,
            decoration:
                InputDecoration(labelText: mobileStrings(context).website),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: contactPersonController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                labelText: mobileStrings(context).contactPerson),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            onChanged: handleRegistrationPhoneChanged,
            decoration:
                InputDecoration(labelText: mobileStrings(context).mainPhone),
          ),
          buildInlineVerificationStatus(
            verified: inlinePhoneVerified,
            verifiedText: "Verified",
            unverifiedText: "Not verified",
          ),
          const SizedBox(height: 12),
          Text(mobileStrings(context).additionalPhones),
          const SizedBox(height: 8),
          ...extraPhoneControllers.asMap().entries.map((entry) {
            final index = entry.key;
            final controller = entry.value;

            return Row(
              key: ValueKey(controller),
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: InputDecoration(
                        labelText: mobileStrings(context).phone),
                    keyboardType: TextInputType.phone,
                    onChanged: (value) => updateExtraPhone(index, value),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () => removeExtraPhoneAt(index),
                )
              ],
            );
          }),
          TextButton(
            onPressed: addExtraPhone,
            child: Text(mobileStrings(context).addPhone),
          ),
          const SizedBox(height: 12),
          UkPostalAddressForm(
            controllers: profileAddressControllers(),
            postcodeLabel: mobileStrings(context).companyPostcode,
            addressLine1Label: mobileStrings(context).companyAddressLine1,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: bioController,
            maxLines: 3,
            decoration:
                InputDecoration(labelText: mobileStrings(context).about),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: companyGoalsController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: mobileStrings(context).ourGoals,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: companyAdvantagesController,
            maxLines: 3,
            decoration: InputDecoration(
                labelText: mobileStrings(context).ourAdvantages),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: companyClientsController,
            maxLines: 3,
            decoration:
                InputDecoration(labelText: mobileStrings(context).ourClients),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: companyWhoWeAreController,
            maxLines: 3,
            decoration:
                InputDecoration(labelText: mobileStrings(context).whoWeAre),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: companyHistoryController,
            maxLines: 4,
            decoration:
                InputDecoration(labelText: mobileStrings(context).ourHistory),
          ),
          buildCompanyGalleryEditor(),
        ],

        if (role == "worker") ...[
          const SizedBox(height: 12),
          UkPostalAddressForm(
            controllers: profileAddressControllers(),
            postcodeLabel: mobileStrings(context).postcode,
            addressLine1Label: mobileStrings(context).addressLine1,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: bioController,
            maxLines: 3,
            decoration:
                InputDecoration(labelText: mobileStrings(context).about),
          ),
        ],

        buildPortfolioPreview(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        titleSpacing: 4,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            firstProfileCreation
                ? mobileStrings(context).registration
                : mobileStrings(context).profile,
          ),
        ),
        actions: [
          if (firstProfileCreation)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: loading ? null : cancelRegistration,
              child: Text(mobileStrings(context).cancel),
            ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: firstProfileCreation ? cancelRegistration : logout,
          )
        ],
      ),
      body: !profileLoaded
          ? const Center(child: CircularProgressIndicator())
          : StroykaScreenBody(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: firstProfileCreation ? 520 : double.infinity,
                    ),
                    child: StroykaSurface(
                      padding: const EdgeInsets.all(18),
                      child: firstProfileCreation
                          ? buildProfileCompletionWizard()
                          : buildForm(),
                    ),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: !profileLoaded
          ? null
          : AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: keyboardInset),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: firstProfileCreation
                      ? Row(
                          children: [
                            if (!editingRegistrationDetails &&
                                (completionStep > 0 || !kIsWeb))
                              TextButton(
                                onPressed: loading
                                    ? null
                                    : kIsWeb
                                        ? () => setState(() => completionStep--)
                                        : backRegistrationStep,
                                child: Text(mobileStrings(context).back),
                              ),
                            const Spacer(),
                            if (!editingRegistrationDetails &&
                                completionSteps[completionStep].optional)
                              TextButton(
                                onPressed: loading ? null : saveProfile,
                                child: Text(mobileStrings(context).skip),
                              ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: ElevatedButton(
                                onPressed: loading
                                    ? null
                                    : editingRegistrationDetails
                                        ? continueFromRegistrationDetails
                                        : nextProfileCompletionStep,
                                child: loading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : Text(
                                        editingRegistrationDetails
                                            ? mobileStrings(context)
                                                .continueVerification
                                            : completionStep ==
                                                    completionSteps.length - 1
                                                ? mobileStrings(context)
                                                    .completeRegistration
                                                : mobileStrings(context).next,
                                        textAlign: TextAlign.center,
                                        maxLines: 2),
                              ),
                            ),
                          ],
                        )
                      : SizedBox(
                          height: 55,
                          child: ElevatedButton(
                            onPressed: loading ? null : saveProfile,
                            child: loading
                                ? const CircularProgressIndicator(
                                    color: Colors.white)
                                : Text(mobileStrings(context).saveProfile),
                          ),
                        ),
                ),
              ),
            ),
    );
  }
}

class _PhoneSmsVerificationDialog extends StatefulWidget {
  final String phoneNumber;

  const _PhoneSmsVerificationDialog({
    required this.phoneNumber,
  });

  @override
  State<_PhoneSmsVerificationDialog> createState() =>
      _PhoneSmsVerificationDialogState();
}

class _PhoneSmsVerificationDialogState
    extends State<_PhoneSmsVerificationDialog> {
  final codeController = TextEditingController();
  String? verificationId;
  ConfirmationResult? webConfirmation;
  String? verifyingUserId;
  String? errorMessage;
  int? resendToken;
  int resendSeconds = 0;
  bool sendingCode = false;
  bool verifyingCode = false;
  Timer? resendTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) sendCode();
    });
  }

  @override
  void dispose() {
    resendTimer?.cancel();
    codeController.dispose();
    super.dispose();
  }

  void startResendCooldown() {
    resendTimer?.cancel();
    setState(() => resendSeconds = 45);
    resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (resendSeconds <= 1) {
        timer.cancel();
        setState(() => resendSeconds = 0);
        return;
      }
      setState(() => resendSeconds -= 1);
    });
  }

  Future<void> sendCode({bool resend = false}) async {
    if (sendingCode || verifyingCode) return;
    if (resend && resendSeconds > 0) return;

    setState(() {
      sendingCode = true;
      errorMessage = null;
    });

    startResendCooldown();

    try {
      if (kIsWeb) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          throw FirebaseAuthException(
            code: 'user-signed-out',
            message: mobileStrings(context).signInAgainVerifyPhone,
          );
        }
        verifyingUserId = user.uid;
        final confirmation = await user.linkWithPhoneNumber(widget.phoneNumber);
        if (!mounted) return;
        setState(() {
          webConfirmation = confirmation;
          sendingCode = false;
          errorMessage = null;
        });
        return;
      }
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: widget.phoneNumber,
        forceResendingToken: resend ? resendToken : null,
        verificationCompleted: (credential) async {
          await verifyCredential(credential);
        },
        verificationFailed: (error) {
          if (!mounted) return;
          setState(() {
            sendingCode = false;
            errorMessage = phoneAuthErrorMessage(error);
          });
        },
        codeSent: (id, token) {
          if (!mounted) return;
          setState(() {
            verificationId = id;
            resendToken = token;
            sendingCode = false;
            errorMessage = null;
          });
        },
        codeAutoRetrievalTimeout: (id) {
          if (!mounted) return;
          setState(() {
            verificationId = id;
            sendingCode = false;
          });
        },
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        sendingCode = false;
        errorMessage = phoneAuthErrorMessage(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        sendingCode = false;
        errorMessage =
            "Could not send SMS verification code. Please try again.";
      });
    }
  }

  Future<void> verifyCode() async {
    final code = codeController.text.trim();
    if ((!kIsWeb && (verificationId == null || verificationId!.isEmpty)) ||
        (kIsWeb && webConfirmation == null)) {
      setState(() => errorMessage = "Wait for the SMS code to be sent.");
      return;
    }
    if (!RegExp(r"^\d{6}$").hasMatch(code)) {
      setState(() => errorMessage = "Enter the 6-digit verification code.");
      return;
    }
    if (kIsWeb) {
      if (verifyingCode) return;
      setState(() => verifyingCode = true);
      try {
        final result = await webConfirmation!.confirm(code);
        if (result.user?.uid != verifyingUserId) {
          throw FirebaseAuthException(code: 'user-mismatch');
        }
        if (!mounted) return;
        Navigator.pop(context, true);
      } on FirebaseAuthException catch (error) {
        if (!mounted) return;
        setState(() {
          verifyingCode = false;
          errorMessage = phoneAuthErrorMessage(error);
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          verifyingCode = false;
          errorMessage =
              'Could not verify this phone number. Please try again.';
        });
      }
      return;
    }
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId!,
      smsCode: code,
    );
    await verifyCredential(credential);
  }

  Future<void> verifyCredential(PhoneAuthCredential credential) async {
    if (verifyingCode) return;
    setState(() {
      verifyingCode = true;
      errorMessage = null;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw FirebaseAuthException(
          code: "user-signed-out",
          message: mobileStrings(context).signInAgainVerifyPhone,
        );
      }

      final hasPhoneProvider = currentUser.providerData.any(
        (provider) => provider.providerId == PhoneAuthProvider.PROVIDER_ID,
      );
      if (hasPhoneProvider || (currentUser.phoneNumber ?? "").isNotEmpty) {
        await currentUser.updatePhoneNumber(credential);
      } else {
        await currentUser.linkWithCredential(credential);
      }
      await currentUser.reload();
      if (!mounted) return;
      Navigator.pop(context, true);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        verifyingCode = false;
        errorMessage = phoneAuthErrorMessage(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        verifyingCode = false;
        errorMessage = "Could not verify this phone number. Please try again.";
      });
    }
  }

  String phoneAuthErrorMessage(FirebaseAuthException error) {
    return switch (error.code) {
      "credential-already-in-use" =>
        "This phone number is already linked to another account.",
      "invalid-verification-code" => "The verification code is incorrect.",
      "session-expired" =>
        "The verification code has expired. Resend the code.",
      "invalid-phone-number" => "Enter a valid UK phone number.",
      "too-many-requests" =>
        "Too many SMS attempts. Please wait before trying again.",
      "quota-exceeded" =>
        "SMS verification is temporarily unavailable. Please try again later.",
      "network-request-failed" =>
        "Network error while verifying phone. Please try again.",
      "provider-already-linked" =>
        "A phone number is already linked to this account.",
      "user-signed-out" => error.message ?? "Please sign in again.",
      _ => error.message?.trim().isNotEmpty == true
          ? error.message!
          : "Could not verify this phone number. Please try again.",
    };
  }

  @override
  Widget build(BuildContext context) {
    final busy = sendingCode || verifyingCode;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(mobileStrings(context).verifyYourPhone),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "A verification code was sent to ${widget.phoneNumber}.",
          ),
          const SizedBox(height: 14),
          TextField(
            controller: codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: mobileStrings(context).verificationCode,
              counterText: "",
            ),
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              errorMessage!,
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: Text(mobileStrings(context).changePhone),
        ),
        TextButton(
          onPressed:
              busy || resendSeconds > 0 ? null : () => sendCode(resend: true),
          child: Text(
            resendSeconds > 0
                ? "Resend in ${resendSeconds}s"
                : mobileStrings(context).resendCode,
          ),
        ),
        ElevatedButton(
          onPressed: busy ? null : verifyCode,
          child: verifyingCode
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(mobileStrings(context).verify),
        ),
      ],
    );
  }
}

class _AvatarCropDialog extends StatefulWidget {
  final File imageFile;

  const _AvatarCropDialog({
    required this.imageFile,
  });

  @override
  State<_AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<_AvatarCropDialog> {
  final TransformationController controller = TransformationController();
  bool processing = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> confirmCrop(double cropSize) async {
    if (processing) return;
    setState(() => processing = true);
    try {
      final cropped = await cropAvatarFile(
        imageFile: widget.imageFile,
        matrix: controller.value,
        cropSize: cropSize,
      );
      if (!mounted) return;
      Navigator.pop(context, cropped);
    } catch (error) {
      debugPrint("Avatar crop error: $error");
      if (!mounted) return;
      setState(() => processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotCrop)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cropSize = math.min(screenWidth - 80, 300).toDouble();

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(mobileStrings(context).positionAvatar),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: cropSize,
            height: cropSize,
            child: Stack(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: cropSize,
                    height: cropSize,
                    child: InteractiveViewer(
                      transformationController: controller,
                      minScale: 1,
                      maxScale: 4,
                      boundaryMargin: EdgeInsets.zero,
                      clipBehavior: Clip.none,
                      child: SizedBox(
                        width: cropSize,
                        height: cropSize,
                        child: Image.file(
                          widget.imageFile,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.blueprintLine,
                        width: 3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            mobileStrings(context).dragPinch,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: processing ? null : () => Navigator.pop(context),
          child: Text(mobileStrings(context).cancel),
        ),
        ElevatedButton(
          onPressed: processing ? null : () => confirmCrop(cropSize),
          child: processing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(mobileStrings(context).useAvatar),
        ),
      ],
    );
  }
}

Future<File> cropAvatarFile({
  required File imageFile,
  required Matrix4 matrix,
  required double cropSize,
}) async {
  final bytes = await imageFile.readAsBytes();
  final sourceImage = await decodeUiImage(bytes);
  final inverse = Matrix4.inverted(matrix);
  final topLeft = MatrixUtils.transformPoint(inverse, Offset.zero);
  final bottomRight = MatrixUtils.transformPoint(
    inverse,
    Offset(cropSize, cropSize),
  );

  final imageWidth = sourceImage.width.toDouble();
  final imageHeight = sourceImage.height.toDouble();
  final baseScale = math.max(cropSize / imageWidth, cropSize / imageHeight);
  final fittedWidth = imageWidth * baseScale;
  final fittedHeight = imageHeight * baseScale;
  final fittedLeft = (cropSize - fittedWidth) / 2;
  final fittedTop = (cropSize - fittedHeight) / 2;

  double sourceLeft = (topLeft.dx - fittedLeft) / baseScale;
  double sourceTop = (topLeft.dy - fittedTop) / baseScale;
  double sourceRight = (bottomRight.dx - fittedLeft) / baseScale;
  double sourceBottom = (bottomRight.dy - fittedTop) / baseScale;

  sourceLeft = sourceLeft.clamp(0, imageWidth - 1);
  sourceTop = sourceTop.clamp(0, imageHeight - 1);
  sourceRight = sourceRight.clamp(sourceLeft + 1, imageWidth);
  sourceBottom = sourceBottom.clamp(sourceTop + 1, imageHeight);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const outputSize = 512.0;
  const outputRect = Rect.fromLTWH(0, 0, outputSize, outputSize);
  final sourceRect = Rect.fromLTRB(
    sourceLeft,
    sourceTop,
    sourceRight,
    sourceBottom,
  );
  canvas.drawImageRect(
    sourceImage,
    sourceRect,
    outputRect,
    Paint()..filterQuality = FilterQuality.high,
  );

  final picture = recorder.endRecording();
  final croppedImage = await picture.toImage(
    outputSize.toInt(),
    outputSize.toInt(),
  );
  final pngBytes =
      await croppedImage.toByteData(format: ui.ImageByteFormat.png);
  if (pngBytes == null) {
    throw StateError("Could not encode cropped avatar");
  }

  final outputFile = File(
    "${Directory.systemTemp.path}/stroyka_avatar_${DateTime.now().millisecondsSinceEpoch}.png",
  );
  await outputFile.writeAsBytes(pngBytes.buffer.asUint8List());
  return outputFile;
}

Future<ui.Image> decodeUiImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}
