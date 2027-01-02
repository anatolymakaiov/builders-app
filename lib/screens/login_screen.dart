import '../l10n/mobile_strings.dart';
import '../l10n/mobile_labels.dart';

import 'package:flutter/material.dart';

import '../l10n/mobile_locale.dart';
import '../widgets/mobile_language_menu.dart';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'dart:async';

import '../services/auth_preferences_service.dart';
import '../services/address_lookup_service.dart';
import '../services/post_registration_refresh_service.dart';
import '../services/multi_account_service.dart';
import '../services/registration_validation_service.dart';
import '../services/registration_lifecycle.dart';
import '../services/job_taxonomy_service.dart';
import '../services/social_auth_service.dart';
import '../services/registration_wizard_steps.dart';
import '../services/service_provider_workspace.dart';
import '../models/service_provider.dart';
import '../widgets/legal_documents.dart';
import '../widgets/mobile_social_auth_buttons.dart';
import '../widgets/uk_postal_address_form.dart';
import '../widgets/trade_selector.dart';
import 'edit_profile_screen.dart';
import 'home_screen.dart';
import 'password_recovery_screen.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';

class LoginScreen extends StatefulWidget {
  final String? sessionMode;
  final VoidCallback? onSessionUnlocked;
  final WidgetBuilder? postRegistrationHomeBuilder;
  final Widget Function(Widget)? authPageBuilder;
  final bool initialRegistration;
  final bool resumeRegistration;
  final RegistrationAddressLookupService? registrationAddressLookup;

  const LoginScreen({
    super.key,
    this.sessionMode,
    this.onSessionUnlocked,
    this.postRegistrationHomeBuilder,
    this.authPageBuilder,
    this.initialRegistration = false,
    this.resumeRegistration = false,
    this.registrationAddressLookup,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  Widget authPage(Widget page) => widget.authPageBuilder?.call(page) ?? page;

  final emailController = TextEditingController();
  final loginEmailFocusNode = FocusNode();
  final passwordController = TextEditingController();
  final registrationNameController = TextEditingController();
  final registrationLastNameController = TextEditingController();
  final registrationTradeController = TextEditingController();
  List<String> registrationTradeIds = [];
  final registrationCompanyController = TextEditingController();
  final registrationPostcodeController = TextEditingController();
  final registrationAddressLine1Controller = TextEditingController();
  final registrationAddressLine2Controller = TextEditingController();
  final registrationAddressLine3Controller = TextEditingController();
  final registrationTownCityController = TextEditingController();
  final registrationCountyController = TextEditingController();
  final registrationCountryController = TextEditingController(
    text: 'United Kingdom',
  );
  final phoneController = TextEditingController();
  final authPreferences = AuthPreferencesService();
  final registrationValidation = RegistrationValidationService();
  late final registrationAddressLookup =
      widget.registrationAddressLookup ?? RegistrationAddressLookupService();
  final postRegistrationRefresh = PostRegistrationRefreshService();

  String role = "worker";
  String? selectedAction;
  bool isLogin = true;
  bool loading = false;
  bool usePasswordFallback = false;
  int registrationStep = 0;
  bool registrationMethodSelected = false;
  bool registrationDraftLoading = false;
  SocialProvider? registrationProvider;
  bool providerEmailVerified = false;
  String registrationPhotoUrl = '';
  final socialAuth = SocialAuthService();
  final identityRevision = RegistrationInputRevision();
  Timer? draftSaveTimer;
  Future<void> draftWrites = Future<void>.value();
  bool restoringDraft = false;
  bool servicesAvailable = true;
  int _availabilityRequest = 0;
  bool providerTermsAccepted = false;

  Future<void> readServicesAvailability() async {
    final request = ++_availabilityRequest;
    try {
      final enabled = await ServiceProviderWorkspaceRepository().available();
      if (mounted && request == _availabilityRequest) {
        setState(() {
          servicesAvailable = enabled;
          if (!enabled && role == serviceProviderRole) {
            role = 'worker';
            registrationStep = 0;
            providerTermsAccepted = false;
          }
        });
      }
    } catch (_) {
      // Keep the role visible on transient failure. begin() enforces enrolment.
    }
  }

  void onRegistrationFieldChanged() {
    identityRevision.changed();
    if (restoringDraft ||
        isLogin ||
        role == serviceProviderRole ||
        FirebaseAuth.instance.currentUser == null) {
      return;
    }
    draftSaveTimer?.cancel();
    draftSaveTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(
        persistRegistrationDraft().catchError((Object error) {
          debugPrint('Registration draft save failed: $error');
        }),
      );
    });
  }

  Future<void> persistRegistrationDraft() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        isLogin ||
        role == serviceProviderRole ||
        loading ||
        !mounted ||
        restoringDraft) {
      return;
    }
    final details = registrationDetails();
    final address = details.address;
    final draftData = <String, dynamic>{
      'role': role,
      'email': details.email,
      'normalizedEmail': details.email,
      'registrationName': details.registrationName,
      'registrationFirstName': details.firstName,
      'registrationLastName': details.lastName,
      'registrationPosition': details.trade,
      if (role == 'worker' && registrationTradeIds.isNotEmpty)
        ...JobTaxonomyService.workerTradeFields(registrationTradeIds),
      'registrationCompanyName': details.companyName,
      'phone': details.phone,
      'normalizedPhone': details.normalizedPhone,
      if (address != null) ...{
        'postcode': address.postcode,
        'addressLine1': address.addressLine1,
        'addressLine2': address.addressLine2,
        'addressLine3': address.addressLine3,
        'townCity': address.townCity,
        'county': address.county,
        'country': address.country,
      },
      if (registrationProvider != null)
        'authMethod': registrationProvider!.name,
      'uid': user.uid,
      'draft': true,
      'active': false,
      'pendingRegistration': true,
      'registrationFormComplete': false,
      'registrationStep': registrationStep,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    draftWrites = draftWrites
        .catchError((Object _) {})
        .then(
          (_) => FirebaseFirestore.instance
              .collection('pending_registrations')
              .doc(user.uid)
              .set(draftData, SetOptions(merge: true)),
        );
    await draftWrites;
  }

  bool get hasValidSession => FirebaseAuth.instance.currentUser != null;

  bool get hasRegistrationDraft =>
      registrationNameController.text.trim().isNotEmpty ||
      registrationLastNameController.text.trim().isNotEmpty ||
      registrationTradeController.text.trim().isNotEmpty ||
      registrationCompanyController.text.trim().isNotEmpty ||
      registrationAddressLine1Controller.text.trim().isNotEmpty ||
      emailController.text.trim().isNotEmpty ||
      passwordController.text.trim().isNotEmpty ||
      phoneController.text.trim().isNotEmpty;

  bool get showSessionGate =>
      isLogin &&
      !usePasswordFallback &&
      hasValidSession &&
      selectedAction == 'session';

  UkPostalAddressControllers registrationAddressControllers() =>
      UkPostalAddressControllers(
        postcode: registrationPostcodeController,
        addressLine1: registrationAddressLine1Controller,
        addressLine2: registrationAddressLine2Controller,
        addressLine3: registrationAddressLine3Controller,
        townCity: registrationTownCityController,
        county: registrationCountyController,
        country: registrationCountryController,
      );

  PendingRegistrationDetails registrationDetails() {
    final firstName = registrationNameController.text.trim();
    final lastName = registrationLastNameController.text.trim();
    final phone = phoneController.text.trim();
    return PendingRegistrationDetails(
      email: authPreferences.normalizeEmail(emailController.text),
      role: role,
      registrationName: '$firstName $lastName'.trim(),
      phone: phone,
      normalizedPhone: RegistrationValidationService.normalizePhone(phone),
      firstName: firstName,
      lastName: lastName,
      trade: registrationTradeController.text.trim(),
      tradeIds: registrationTradeIds,
      companyName: registrationCompanyController.text.trim(),
      address: registrationAddressControllers().value(),
      emailVerified:
          providerEmailVerified &&
          authPreferences.normalizeEmail(emailController.text) ==
              authPreferences.normalizeEmail(
                FirebaseAuth.instance.currentUser?.email ?? '',
              ),
      phoneVerified:
          phoneController.text.trim().isNotEmpty &&
          RegistrationValidationService.normalizePhone(phoneController.text) ==
              RegistrationValidationService.normalizePhone(
                FirebaseAuth.instance.currentUser?.phoneNumber ?? '',
              ),
      photoUrl: registrationPhotoUrl,
    );
  }

  String? validateRegistrationStep(RegistrationWizardStep step) {
    if (step == RegistrationWizardStep.professionOrCompany &&
        role == 'worker' &&
        registrationTradeIds.isEmpty) {
      return 'Select a trade from the list.';
    }
    return RegistrationWizardSteps.validate(
      step,
      role: role,
      firstName: registrationNameController.text,
      lastName: registrationLastNameController.text,
      trade: registrationTradeController.text,
      companyName: registrationCompanyController.text,
      addressLine1: registrationAddressLine1Controller.text,
      townCity: registrationTownCityController.text,
      postcode: registrationPostcodeController.text,
      country: registrationCountryController.text,
      email: emailController.text,
      phone: phoneController.text,
      password: passwordController.text,
    );
  }

  String? validateRegistrationDetails({bool requirePassword = true}) {
    for (final step in RegistrationWizardStep.values) {
      if ((!requirePassword || registrationProvider != null) &&
          step == RegistrationWizardStep.credentials) {
        continue;
      }
      final error = validateRegistrationStep(step);
      if (error != null) return error;
    }
    return null;
  }

  Future<void> nextRegistrationStep() async {
    if (loading) return;
    if (role == serviceProviderRole) {
      if (registrationStep == 0) {
        setState(() => registrationStep = 1);
      } else {
        await submitProvider();
      }
      return;
    }
    final step = RegistrationWizardStep.values[registrationStep];
    final error =
        registrationProvider != null &&
            step == RegistrationWizardStep.credentials
        ? null
        : validateRegistrationStep(step);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileRegistrationValidation(context, error))),
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (registrationStep < RegistrationWizardSteps.count - 1) {
      setState(() => registrationStep++);
      try {
        await persistRegistrationDraft();
      } catch (error) {
        debugPrint('Registration draft save failed: $error');
      }
    } else {
      submit();
    }
  }

  Future<void> submitProvider() async {
    final strings = mobileStrings(context);
    final auth = FirebaseAuth.instance;
    if (!providerTermsAccepted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.legalConfirmRead)));
      return;
    }
    final language = Localizations.localeOf(context).languageCode;
    final address = (auth.currentUser?.email ?? emailController.text).trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address) ||
        (auth.currentUser == null && passwordController.text.length < 6)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.servicesCredentials)));
      return;
    }
    setState(() => loading = true);
    var authCreated = false;
    try {
      await ServiceProviderRegistrationIntent.start(address);
      if (auth.currentUser == null) {
        await auth.createUserWithEmailAndPassword(
          email: address,
          password: passwordController.text,
        );
        authCreated = true;
      }
      await ServiceProviderWorkspaceRepository().begin(
        termsVersion: LegalDocuments.termsAndConditions.version,
        language: language,
      );
      await ServiceProviderRegistrationIntent.clear();
      if (!mounted) return;
      final home = widget.postRegistrationHomeBuilder;
      if (home != null) {
        Navigator.of(context)
            .pushAndRemoveUntil(MaterialPageRoute(builder: home), (_) => false);
      }
    } catch (error) {
      if (!authCreated && auth.currentUser == null) {
        await ServiceProviderRegistrationIntent.clear();
      }
      if (mounted) {
        final duplicate =
            error is FirebaseAuthException &&
            error.code == 'email-already-in-use';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              duplicate
                  ? strings.servicesSeparateAccount
                  : strings.servicesCouldNotSave,
            ),
          ),
        );
      }
    } finally {
      ServiceProviderRegistrationIntent.release();
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> enrollBiometricAfterPasswordLogin({
    required User user,
    required String email,
    required String password,
  }) async {
    if (kIsWeb) return;
    try {
      await authPreferences.enrollBiometricLoginForPasswordSession(
        user: user,
        email: email,
        password: password,
      );
    } catch (error) {
      debugPrint("Biometric enrollment skipped after password login: $error");
    }
  }

  @override
  void initState() {
    super.initState();
    for (final controller in [
      emailController,
      registrationNameController,
      registrationLastNameController,
      registrationTradeController,
      registrationCompanyController,
      registrationPostcodeController,
      registrationAddressLine1Controller,
      registrationAddressLine2Controller,
      registrationAddressLine3Controller,
      registrationTownCityController,
      registrationCountyController,
      registrationCountryController,
      phoneController,
    ]) {
      controller.addListener(onRegistrationFieldChanged);
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && emailController.text.trim().isEmpty) {
      emailController.text = user.email ?? "";
    }
    if (widget.initialRegistration) {
      unawaited(readServicesAvailability());
      isLogin = false;
      selectedAction = 'register';
      registrationMethodSelected = widget.resumeRegistration;
      if (widget.resumeRegistration) {
        registrationDraftLoading = true;
        loadRegistrationDraft();
      }
    }
  }

  Future<void> loadRegistrationDraft() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final snapshot = await FirebaseFirestore.instance
          .collection('pending_registrations')
          .doc(user.uid)
          .get();
      final legacy = snapshot.exists
          ? null
          : await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .get();
      final data = snapshot.data() ?? legacy?.data() ?? <String, dynamic>{};
      final provider = SocialProvider.values.where(
        (candidate) => candidate.name == data['authMethod'],
      );
      final storedName = (data['registrationName'] ?? '').toString().trim();
      final name = storedName.isEmpty
          ? (user.displayName ?? '').trim()
          : storedName;
      final parts = name.split(RegExp(r'\s+'));
      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != user.uid ||
          !widget.resumeRegistration) {
        return;
      }
      restoringDraft = true;
      setState(() {
        role = data['role'] == serviceProviderRole && servicesAvailable
            ? serviceProviderRole
            : data['role'] == 'employer'
            ? 'employer'
            : 'worker';
        registrationProvider = provider.isEmpty
            ? SocialAuthService.providerFromIds(
                user.providerData.map((identity) => identity.providerId),
              )
            : provider.first;
        providerEmailVerified = user.emailVerified;
        registrationNameController.text =
            (data['registrationFirstName'] ?? parts.first).toString();
        registrationLastNameController.text =
            (data['registrationLastName'] ??
                    (parts.length > 1 ? parts.skip(1).join(' ') : ''))
                .toString();
        registrationTradeController.text =
            (data['registrationPosition'] ?? data['trade'] ?? '').toString();
        registrationTradeIds = JobTaxonomyService.workerTradeIds(data);
        registrationCompanyController.text =
            (data['registrationCompanyName'] ?? data['companyName'] ?? '')
                .toString();
        registrationAddressLine1Controller.text =
            (data['addressLine1'] ?? data['location'] ?? '').toString();
        registrationAddressLine2Controller.text = (data['addressLine2'] ?? '')
            .toString();
        registrationAddressLine3Controller.text = (data['addressLine3'] ?? '')
            .toString();
        registrationTownCityController.text =
            (data['townCity'] ?? data['city'] ?? '').toString();
        registrationCountyController.text = (data['county'] ?? '').toString();
        registrationPostcodeController.text = (data['postcode'] ?? '')
            .toString();
        registrationCountryController.text =
            (data['country'] ?? 'United Kingdom').toString();
        final storedEmail = (data['email'] ?? '').toString().trim();
        emailController.text = storedEmail.isEmpty
            ? user.email ?? ''
            : storedEmail;
        final storedPhone = (data['phone'] ?? '').toString().trim();
        phoneController.text = storedPhone.isEmpty
            ? user.phoneNumber ?? ''
            : storedPhone;
        final storedPhoto = (data['photo'] ?? '').toString().trim();
        registrationPhotoUrl = storedPhoto.isEmpty
            ? user.photoURL ?? ''
            : storedPhoto;
        registrationStep = RegistrationLifecycle.resumeStep(data, role);
      });
      restoringDraft = false;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).restoreRegError)),
        );
      }
    } finally {
      restoringDraft = false;
      if (mounted) setState(() => registrationDraftLoading = false);
    }
  }

  @override
  void dispose() {
    draftSaveTimer?.cancel();
    emailController.dispose();
    loginEmailFocusNode.dispose();
    passwordController.dispose();
    registrationNameController.dispose();
    registrationLastNameController.dispose();
    registrationTradeController.dispose();
    registrationCompanyController.dispose();
    registrationPostcodeController.dispose();
    registrationAddressLine1Controller.dispose();
    registrationAddressLine2Controller.dispose();
    registrationAddressLine3Controller.dispose();
    registrationTownCityController.dispose();
    registrationCountyController.dispose();
    registrationCountryController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  Future<UserCredential?> handleLogin() async {
    final email = authPreferences.normalizeEmail(emailController.text);
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).enterEmailPassword)),
      );
      return null;
    }

    final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user != null) {
      try {
        await SocialAuthService.linkAfterVerifiedPasswordSignIn(user);
      } catch (error) {
        debugPrint('Optional social account link failed: $error');
      }
      await enrollBiometricAfterPasswordLogin(
        user: user,
        email: email,
        password: password,
      );
    }
    return credential;
  }

  Future<void> enterWithSession() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => usePasswordFallback = true);
      return;
    }
    widget.onSessionUnlocked?.call();
  }

  Future<void> enter() async {
    if (hasValidSession) {
      setState(() => selectedAction = 'session');
      if (widget.sessionMode == AuthPreferenceMethod.biometric) {
        await enterWithBiometric();
      } else {
        await enterWithSession();
      }
      return;
    }
    await enterWithBiometric();
  }

  Future<void> showBiometricUnavailableDialog({
    String message = "Biometric login is not set up for this account. Please sign in with Login first.",
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(mobileStrings(dialogContext).biometricNotSetUp),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                returnToAuthenticationMethods();
              },
              child: Text(mobileStrings(dialogContext).back),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                openPasswordLogin();
              },
              child: Text(mobileStrings(dialogContext).useLogin),
            ),
          ],
        );
      },
    );
  }

  Future<void> showBiometricFailureDialog(BiometricLoginResult result) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => BiometricFallbackDialog(
        result: result,
        onRetry: () {
          Navigator.pop(dialogContext);
          enterWithBiometric();
        },
        onBack: () {
          Navigator.pop(dialogContext);
          returnToAuthenticationMethods();
        },
        onPassword: () {
          Navigator.pop(dialogContext);
          openPasswordLogin();
        },
      ),
    );
  }

  Future<void> enterWithBiometric() async {
    if (loading) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => loading = true);
      try {
        final result = await authPreferences.restoreBiometricSession();
        if (result.success) {
          widget.onSessionUnlocked?.call();
          return;
        }
        if (!mounted) return;

        if (result.cancelled || result.needsPasswordLogin) {
          await openPasswordLogin();
          return;
        }
        await showBiometricFailureDialog(result);
      } catch (_) {
        if (!mounted) return;
        await showBiometricFailureDialog(
          BiometricLoginResult(
            success: false,
            message: mobileStrings(context).restoreSessionError,
          ),
        );
      } finally {
        if (mounted) setState(() => loading = false);
      }
      return;
    }

    setState(() => loading = true);
    try {
      final result = await authPreferences.authenticateBiometricLoginResult();
      if (!mounted) return;

      if (result.success) {
        await user.reload();
        final refreshedUser = FirebaseAuth.instance.currentUser;
        if (refreshedUser == null) {
          await openPasswordLogin();
          return;
        }

        final userDoc = await FirebaseFirestore.instance
            .collection("users")
            .doc(refreshedUser.uid)
            .get();
        final userData = userDoc.data();
        final staleDeletedSession =
            !userDoc.exists ||
            userData?["deleted"] == true ||
            userData?["accountDeleted"] == true ||
            userData?["active"] == false;
        if (staleDeletedSession) {
          await FirebaseAuth.instance.signOut();
          if (!mounted) return;
          await openPasswordLogin();
          return;
        }

        widget.onSessionUnlocked?.call();
      } else if (result.cancelled) {
        await openPasswordLogin();
      } else {
        await showBiometricFailureDialog(result);
      }
    } catch (error) {
      if (!mounted) return;
      await showBiometricFailureDialog(
        BiometricLoginResult(
          success: false,
          message: mobileStrings(context).biometricUsePassword,
        ),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> returnToAuthenticationMethods() async {
    if (!isLogin) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(mobileStrings(dialogContext).leaveRegistration),
            content: Text(mobileStrings(dialogContext).discardWarnReuse),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(mobileStrings(dialogContext).stay),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(mobileStrings(dialogContext).discardRegistration),
              ),
            ],
          );
        },
      );
      if (leave != true || !mounted) return;
      draftSaveTimer?.cancel();
      try {
        await draftWrites;
      } catch (_) {
        // A failed autosave cannot prevent explicit draft deletion.
      }
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        try {
          await RegistrationLifecycle.cancel(user: user);
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  mobileStrings(context).couldNotDiscardRegistration,
                ),
              ),
            );
          }
          return;
        }
      }
      registrationNameController.clear();
      registrationLastNameController.clear();
      registrationTradeController.clear();
      registrationTradeIds = [];
      registrationCompanyController.clear();
      registrationPostcodeController.clear();
      registrationAddressLine1Controller.clear();
      registrationAddressLine2Controller.clear();
      registrationAddressLine3Controller.clear();
      registrationTownCityController.clear();
      registrationCountyController.clear();
      registrationCountryController.text = 'United Kingdom';
      passwordController.clear();
      phoneController.clear();
      RegistrationValidationService.clearPending(emailController.text);
    }

    if (!mounted) return;
    setState(() {
      selectedAction = null;
      isLogin = true;
      usePasswordFallback = false;
      loading = false;
      registrationStep = 0;
      registrationMethodSelected = false;
      role = 'worker';
      providerTermsAccepted = false;
      registrationDraftLoading = false;
      registrationProvider = null;
      providerEmailVerified = false;
      registrationPhotoUrl = '';
    });
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  Future<void> createPendingRegistration({
    required User user,
    required PendingRegistrationDetails details,
    SocialProvider? socialProvider,
    bool formComplete = true,
  }) async {
    debugPrint(
      "REGISTRATION STAGE START: pending_registration uid=${user.uid}",
    );
    final document = details.toUserDocument();
    if (socialProvider != null) {
      document['authMethod'] = socialProvider.name;
      document['emailVerified'] = details.emailVerified;
      document['settings'] = {
        ...Map<String, dynamic>.from(document['settings'] as Map),
        'authMethod': socialProvider.name,
      };
      document['authPreferences'] = {
        ...Map<String, dynamic>.from(document['authPreferences'] as Map),
        'activeMethod': socialProvider.name,
        'passwordLoginEnabled': false,
        'emailVerified': details.emailVerified,
      };
    }
    await FirebaseFirestore.instance
        .collection("pending_registrations")
        .doc(user.uid)
        .set({
          ...document,
          "uid": user.uid,
          "active": false,
          "draft": true,
          "pendingRegistration": true,
          'registrationFormComplete': formComplete,
          "deleted": false,
          "accountDeleted": false,
          "anonymised": false,
          "updatedAt": FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
    debugPrint("Initial pending registration document created");
  }

  Future<void> rollbackCreatedRegistration({
    required User? user,
    required String email,
    required String reason,
  }) async {
    debugPrint("ROLLBACK START: uid=${user?.uid ?? "none"} reason=$reason");
    RegistrationValidationService.clearPending(email);
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection("pending_registrations")
            .doc(user.uid)
            .delete();
      } catch (error) {
        debugPrint(
          "Could not remove pending registration during rollback: $error",
        );
      }
      try {
        await user.delete();
      } catch (error) {
        debugPrint("Could not delete auth user during rollback: $error");
        await FirebaseAuth.instance.signOut();
      }
    }
    debugPrint("ROLLBACK SUCCESS: uid=${user?.uid ?? "none"}");
  }

  Future<void> submit() async {
    if (loading) return;
    draftSaveTimer?.cancel();
    setState(() => loading = true);

    try {
      try {
        await draftWrites;
      } catch (error) {
        debugPrint('Registration autosave did not complete: $error');
      }
      if (isLogin) {
        final credential = await handleLogin();
        if (credential != null) {
          widget.onSessionUnlocked?.call();
        }
      } else {
        /// REGISTER
        final email = authPreferences.normalizeEmail(emailController.text);
        final password = passwordController.text.trim();
        final details = registrationDetails();
        final phone = details.phone;
        debugPrint("Registration submit started");

        final stepError = validateRegistrationDetails();
        if (stepError != null) {
          if (!mounted) return;
          setState(() => loading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(mobileRegistrationValidation(context, stepError)),
            ),
          );
          return;
        }

        final validation = await registrationValidation.validate(
          email: email,
          phone: phone,
        );
        if (!mounted ||
            email != authPreferences.normalizeEmail(emailController.text) ||
            RegistrationValidationService.normalizePhone(phone) !=
                RegistrationValidationService.normalizePhone(
                  phoneController.text,
                )) {
          if (mounted) setState(() => loading = false);
          return;
        }
        if (validation.hasErrors) {
          if (!mounted) return;
          setState(() => loading = false);
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(validation.message)));
          return;
        }

        if (registrationProvider != null) {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) {
            throw StateError(
              'Your provider session has expired. Sign in again.',
            );
          }
          await createPendingRegistration(
            user: user,
            details: details,
            socialProvider: registrationProvider,
          );
          await continueRegistrationOnboarding(uid: user.uid, role: role);
          return;
        }

        final pendingDetails = details;
        RegistrationValidationService.rememberPending(pendingDetails);

        UserCredential result;
        try {
          result = await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
          debugPrint("Firebase Auth user created: uid=${result.user?.uid}");
        } on FirebaseAuthException catch (error) {
          RegistrationValidationService.clearPending(email);
          if (!mounted) return;
          setState(() => loading = false);
          var message = RegistrationValidationService.firebaseAuthErrorMessage(
            error,
          );
          if (RegistrationValidationService.isEmailAlreadyInUse(error)) {
            debugPrint(
              "Firebase Auth returned email-already-in-use for: $email",
            );
            final currentUser = FirebaseAuth.instance.currentUser;
            if (currentUser != null &&
                authPreferences.normalizeEmail(currentUser.email ?? "") ==
                    email) {
              final currentPhoneAvailability = await registrationValidation
                  .checkPhoneAvailability(phone);
              if (!currentPhoneAvailability.available) {
                RegistrationValidationService.clearPending(email);
                if (!mounted) return;
                setState(() => loading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      currentPhoneAvailability.blockingMessage ?? "An active account with this phone number already exists.",
                    ),
                  ),
                );
                return;
              }
              await createPendingRegistration(
                user: currentUser,
                details: pendingDetails,
              );
              RegistrationValidationService.clearPending(email);
              await continueRegistrationOnboarding(
                uid: currentUser.uid,
                role: role,
              );
              return;
            }
            try {
              final activeProfile = await registrationValidation
                  .hasActiveAccountForEmail(email);
              if (!mounted) return;
              if (!activeProfile) {
                debugPrint(
                  "Firebase Auth orphan detected for email: $email. No active Firestore profile found.",
                );
                message =
                    'This email already has a sign-in identity. '
                    'Use Enter to sign in and resume registration.';
              }
            } on FirebaseException catch (lookupError) {
              debugPrint(
                "Could not check active Firestore profile for duplicate email: ${lookupError.code}",
              );
              if (lookupError.code == "permission-denied") {
                message =
                    'This email already has a sign-in identity. '
                    'Use Enter to sign in and resume registration.';
              }
            }
          }
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
          return;
        }

        final postAuthPhoneAvailability = await registrationValidation
            .checkPhoneAvailability(phone);
        if (!postAuthPhoneAvailability.available) {
          await rollbackCreatedRegistration(
            user: result.user,
            email: email,
            reason: "duplicate_phone_after_auth",
          );
          if (!mounted) return;
          setState(() => loading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                postAuthPhoneAvailability.blockingMessage ??
                    "An active account with this phone number already exists.",
              ),
            ),
          );
          return;
        }

        try {
          await createPendingRegistration(
            user: result.user!,
            details: pendingDetails,
          );
        } catch (error) {
          await rollbackCreatedRegistration(
            user: result.user,
            email: email,
            reason: "pending_registration_write_failed",
          );
          rethrow;
        }
        RegistrationValidationService.clearPending(email);
        await continueRegistrationOnboarding(uid: result.user!.uid, role: role);
        return;
      }
    } catch (e) {
      debugPrint("Registration submit failed: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).createAccountError)),
      );
    }

    if (!mounted) return;
    setState(() => loading = false);
  }

  Future<void> continueRegistrationOnboarding({
    required String uid,
    required String role,
  }) async {
    if (!mounted) return;
    debugPrint("Next onboarding route: legal_consent");
    final navigator = Navigator.of(context);
    setState(() {
      selectedAction = null;
      loading = false;
    });
    widget.onSessionUnlocked?.call();
    await navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => authPage(
          LegalAcceptanceScreen(
            role: role,
            userId: uid,
            onAccepted: (_) async {
              debugPrint("Next onboarding route: profile_creation");
              await navigator.pushReplacement(
                MaterialPageRoute(
                  builder: (_) => authPage(
                    ProfileScreen(
                      signedOutBuilder: kIsWeb
                          ? null
                          : widget.postRegistrationHomeBuilder,
                      onProfileSaved: () async {
                        debugPrint("Next onboarding route: dashboard");
                        await postRegistrationRefresh.refreshAfterRegistration(
                          uid,
                        );
                        try {
                          await MultiAccountService()
                              .completePendingNewAccountLink();
                        } catch (error) {
                          debugPrint(
                            "Pending account link could not be completed: $error",
                          );
                        }
                        navigator.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder:
                                widget.postRegistrationHomeBuilder ??
                                (_) => const HomeScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      (route) => false,
    );
    debugPrint("Navigation completed");
  }

  Future<void> openPasswordRecovery() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => authPage(
          PasswordRecoveryScreen(
            initialEmail: emailController.text,
            webFramed: widget.authPageBuilder != null,
          ),
        ),
      ),
    );
  }

  Future<void> openPasswordLogin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => authPage(
          PasswordLoginScreen(
            initialEmail: emailController.text,
            onSessionUnlocked: widget.onSessionUnlocked,
            webFramed: widget.authPageBuilder != null,
          ),
        ),
      ),
    );
  }

  Future<void> signInSocial(SocialProvider provider) async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final result = await socialAuth.signIn(provider);
      if (result.cancelled) return;
      final user = result.credential?.user;
      if (user == null) throw StateError('Sign-in did not return an account.');
      if (FirebaseAuth.instance.currentUser?.uid != user.uid || !mounted) {
        return;
      }
      MultiAccountState.invalidate();
      if (isLogin) {
        await ServiceProviderRegistrationIntent.clear();
        if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) {
          return;
        }
        widget.onSessionUnlocked?.call();
        return;
      }

      final existing = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        return;
      }
      if (existing.exists) {
        widget.onSessionUnlocked?.call();
        if (mounted && Navigator.canPop(context)) Navigator.pop(context);
        return;
      }
      if (user.emailVerified && (user.email ?? '').trim().isNotEmpty) {
        try {
          final availability = await registrationValidation
              .checkEmailAvailability(user.email!);
          if (!availability.available) {
            final linkCredential = result.credential?.credential;
            final verifiedEmail = user.email;
            if (result.credential?.additionalUserInfo?.isNewUser == true) {
              try {
                await user.delete();
              } catch (_) {
                await FirebaseAuth.instance.signOut();
                throw StateError(
                  'This email already has an account. Sign in to the existing account before linking this provider.',
                );
              }
              SocialAuthService.rememberVerifiedProviderForLink(
                credential: linkCredential,
                email: verifiedEmail,
              );
            } else {
              await FirebaseAuth.instance.signOut();
            }
            throw StateError(
              'This email already has an account. Sign in with its existing verified account to link this provider.',
            );
          }
        } on FirebaseException catch (error) {
          if (error.code != 'permission-denied') rethrow;
        }
      }
      final draft = await FirebaseFirestore.instance
          .collection('pending_registrations')
          .doc(user.uid)
          .get();
      if (draft.exists && draft.data()?['registrationFormComplete'] != false) {
        await continueRegistrationOnboarding(
          uid: user.uid,
          role: draft.data()?['role'] == 'employer' ? 'employer' : 'worker',
        );
        return;
      }
      if (!draft.exists) {
        final prefill = PendingRegistrationDetails.fromSocialIdentity(
          email: user.email,
          displayName: user.displayName,
          photoUrl: user.photoURL,
          verifiedPhoneNumber: user.phoneNumber,
          emailVerified: user.emailVerified,
        );
        await createPendingRegistration(
          user: user,
          details: prefill,
          socialProvider: provider,
          formComplete: false,
        );
      }
      if (!mounted) return;
      setState(() {
        registrationProvider = provider;
        registrationMethodSelected = true;
      });
      await loadRegistrationDraft();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : SocialAuthService.errorMessage(error, provider: provider),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget socialActions() => MobileSocialAuthButtons(
    enabled: !loading,
    onEmail: loginEmailFocusNode.requestFocus,
    onSelected: signInSocial,
  );

  Widget buildRegistrationMethodChoices() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        mobileStrings(context).createYourAccount,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 16),
      if (kIsWeb)
        OutlinedButton(
          onPressed: loading
              ? null
              : () => setState(() => registrationMethodSelected = true),
          child: Text(mobileStrings(context).registerWithEmail),
        )
      else
        MobileSocialAuthButtons(
          enabled: !loading,
          registration: true,
          onEmail: () => setState(() => registrationMethodSelected = true),
          onSelected: signInSocial,
        ),
    ],
  );

  Widget buildRegistrationWizardFields() {
    if (role == serviceProviderRole && registrationStep == 1) {
      final s = mobileStrings(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.serviceProviderRole,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          if (FirebaseAuth.instance.currentUser == null) ...[
            StroykaInputField(
              controller: emailController,
              hintText: s.email,
              prefixIcon: Icons.mail_outline,
            ),
            const SizedBox(height: 12),
            StroykaInputField(
              controller: passwordController,
              hintText: s.password,
              prefixIcon: Icons.lock_outline,
              isPassword: true,
            ),
          ] else
            Text(FirebaseAuth.instance.currentUser?.email ?? ''),
          ServiceProviderTermsConsent(
            accepted: providerTermsAccepted,
            onChanged: loading
                ? null
                : (value) =>
                      setState(() => providerTermsAccepted = value == true),
          ),
        ],
      );
    }
    final step = RegistrationWizardStep.values[registrationStep];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mobileStrings(context)
              .stepOf(registrationStep + 1, RegistrationWizardSteps.count),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: (registrationStep + 1) / RegistrationWizardSteps.count,
        ),
        const SizedBox(height: 18),
        Text(
          RegistrationWizardSteps.title(step, role),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        switch (step) {
          RegistrationWizardStep.accountType => DropdownButtonFormField<String>(
            initialValue: role,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: mobileStrings(context).accountType,
            ),
            items: [
              DropdownMenuItem(
                value: 'worker',
                child: Text(mobileStrings(context).worker),
              ),
              DropdownMenuItem(
                value: 'employer',
                child: Text(mobileStrings(context).employer),
              ),
              if (servicesAvailable)
                DropdownMenuItem(
                  value: serviceProviderRole,
                  child: Text(mobileStrings(context).serviceProviderRole),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                if (value == serviceProviderRole) draftSaveTimer?.cancel();
                setState(() {
                  role = value;
                  providerTermsAccepted = false;
                });
              }
            },
          ),
          RegistrationWizardStep.identity => Column(
            children: [
              StroykaInputField(
                controller: registrationNameController,
                hintText: mobileStrings(context).firstName,
                prefixIcon: Icons.person_outline,
              ),
              const SizedBox(height: 12),
              StroykaInputField(
                controller: registrationLastNameController,
                hintText: mobileStrings(context).lastName,
              ),
            ],
          ),
          RegistrationWizardStep.professionOrCompany =>
            role == 'employer'
                ? StroykaInputField(
                    controller: registrationCompanyController,
                    hintText: mobileStrings(context).companyName,
                    prefixIcon: Icons.business_outlined,
                  )
                : TradeSelector(
                    tradeIds: registrationTradeIds,
                    legacyTrade: registrationTradeController.text,
                    onChanged: (ids) {
                      setState(() {
                        registrationTradeIds = ids;
                        registrationTradeController.text = ids.isEmpty
                            ? ''
                            : JobTaxonomyService.roleFor(ids.first)!.canonical;
                      });
                      onRegistrationFieldChanged();
                    },
                  ),
          RegistrationWizardStep.address => UkPostalAddressForm(
            controllers: registrationAddressControllers(),
            lookupService: registrationAddressLookup,
            autoLookup: true,
            showManualEntryShortcut: true,
            postcodeLabel: mobileStrings(context).postcode,
            addressLine1Label: mobileStrings(context).addressLine1,
          ),
          RegistrationWizardStep.email => StroykaInputField(
            controller: emailController,
            hintText: mobileStrings(context).emailAddress,
            prefixIcon: Icons.mail_outline,
          ),
          RegistrationWizardStep.phone => StroykaInputField(
            controller: phoneController,
            hintText: mobileStrings(context).phoneNumber,
            prefixIcon: Icons.phone_outlined,
          ),
          RegistrationWizardStep.credentials =>
            registrationProvider != null
                ? Text(
                    mobileStrings(context)
                        .useProvider(registrationProvider!.name),
                  )
                : StroykaInputField(
                    controller: passwordController,
                    hintText: mobileStrings(context).password,
                    prefixIcon: Icons.lock_outline,
                    isPassword: true,
                  ),
        },
      ],
    );
  }

  Widget buildStartChoices() {
    Widget actionButton({
      bool primary = false,
      required String label,
      required VoidCallback onPressed,
    }) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: primary ? AppColors.action : AppColors.navigation.withValues(alpha: 0.58),
            foregroundColor: Colors.white,
            side: BorderSide(
              color: AppColors.blueprintLine.withValues(alpha: 0.92),
              width: 1.4,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            shadowColor: Colors.transparent,
          ),
          child: Text(label),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        actionButton(primary: true, label: mobileStrings(context).enter, onPressed: enter),
        const SizedBox(height: 12),
        actionButton(
          label: mobileStrings(context).registration,
          onPressed: () {
            unawaited(readServicesAvailability());
            setState(() {
              selectedAction = "register";
              isLogin = false;
              usePasswordFallback = true;
              registrationMethodSelected = false;
            });
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessionTitle = widget.sessionMode == AuthPreferenceMethod.biometric
        ? mobileStrings(context).biometricLogin
        : mobileStrings(context).simpleEnter;
    final sessionSubtitle = widget.sessionMode == AuthPreferenceMethod.biometric
        ? mobileStrings(context).biometricIntro
        : mobileStrings(context).secureSessionIntro;
    final isStartChoice = !showSessionGate && selectedAction == null;

    Widget authContent() {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isStartChoice) ...[
            if (MobileLocaleScope.maybeOf(context) != null)
              const Align(
                alignment: Alignment.centerRight,
                child: MobileLanguageMenu(),
              ),
            buildStartChoices(),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: loading
                      ? null
                      : !isLogin &&
                            registrationMethodSelected &&
                            registrationStep > 0
                      ? () => setState(() => registrationStep--)
                      : !isLogin &&
                            registrationMethodSelected &&
                            registrationProvider == null
                      ? () => setState(() => registrationMethodSelected = false)
                      : returnToAuthenticationMethods,
                  icon: const Icon(Icons.arrow_back),
                  label: Text(mobileStrings(context).back),
                ),
                if (!isLogin) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: TextButton(
                      onPressed: loading ? null : returnToAuthenticationMethods,
                      child: Text(
                        mobileStrings(context).cancelRegistration,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (showSessionGate) ...[
            Icon(
              widget.sessionMode == AuthPreferenceMethod.biometric
                  ? Icons.fingerprint
                  : Icons.login,
              size: 44,
              color: AppColors.greenDark,
            ),
            const SizedBox(height: 10),
            Text(
              sessionTitle,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              sessionSubtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
          ] else if (!isStartChoice) ...[
            if (!isLogin)
              registrationDraftLoading
                  ? const Center(child: CircularProgressIndicator())
                  : registrationMethodSelected
                  ? buildRegistrationWizardFields()
                  : buildRegistrationMethodChoices()
            else ...[
              StroykaInputField(
                controller: emailController,
                focusNode: loginEmailFocusNode,
                hintText: mobileStrings(context).email,
                prefixIcon: Icons.mail_outline,
              ),
              const SizedBox(height: 12),
              StroykaInputField(
                controller: passwordController,
                hintText: mobileStrings(context).password,
                prefixIcon: Icons.lock_outline,
                isPassword: true,
              ),
            ],
          ],
          if ((selectedAction != null || showSessionGate) &&
              (isLogin ||
                  (registrationMethodSelected &&
                      !registrationDraftLoading))) ...[
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: StroykaButton(
                onPressed: loading
                    ? null
                    : showSessionGate
                    ? (widget.sessionMode == AuthPreferenceMethod.biometric
                          ? enterWithBiometric
                          : enterWithSession)
                    : isLogin
                    ? submit
                    : nextRegistrationStep,
                width: double.infinity,
                child: loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        showSessionGate
                            ? (widget.sessionMode ==
                                      AuthPreferenceMethod.biometric
                                  ? mobileStrings(context).useFaceId
                                  : mobileStrings(context).enter)
                            : isLogin
                            ? mobileStrings(context).signInVariant
                            : role == serviceProviderRole &&
                                  registrationStep == 1
                            ? mobileStrings(context).createAccount
                            : registrationStep <
                                  RegistrationWizardSteps.count - 1
                            ? mobileStrings(context).next
                            : mobileStrings(context).createAccount,
                      ),
              ),
            ),
            const SizedBox(height: 8),
            if (isLogin && !showSessionGate)
              TextButton(
                onPressed: openPasswordRecovery,
                child: Text(mobileStrings(context).forgotPassword),
              ),
            const SizedBox(height: 6),
            if (showSessionGate)
              TextButton(
                onPressed: openPasswordLogin,
                child: Text(mobileStrings(context).signInEmailPassword),
              ),
            if (isLogin && !showSessionGate) socialActions(),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: widget.authPageBuilder == null
          ? null
          : Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.authPageBuilder == null)
            Image.asset(
              "assets/branding/login_background_stroyka.png",
              fit: BoxFit.cover,
            ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth < 380 || constraints.maxHeight < 520;
                final inset = compact ? 12.0 : 24.0;
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.all(inset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 2 * inset).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FractionalTranslation(
                          translation: Offset(
                            0,
                            isStartChoice &&
                                    !compact &&
                                    widget.authPageBuilder == null
                                ? 0.08
                                : 0,
                          ),
                          child: FractionallySizedBox(
                            widthFactor:
                                isStartChoice && widget.authPageBuilder == null
                                ? 0.88
                                : 1,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    widget.authPageBuilder == null && !isLogin
                                    ? 500
                                    : double.infinity,
                              ),
                              child: isStartChoice
                                  ? authContent()
                                  : StroykaSurface(
                                      padding: EdgeInsets.all(
                                        compact ? 16 : 20,
                                      ),
                                      texture: "assets/branding/texture_light_cloud.jpg",
                                      child: authContent(),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class BiometricFallbackDialog extends StatelessWidget {
  const BiometricFallbackDialog({
    super.key,
    required this.result,
    required this.onRetry,
    required this.onBack,
    required this.onPassword,
  });

  final BiometricLoginResult result;
  final VoidCallback onRetry;
  final VoidCallback onBack;
  final VoidCallback onPassword;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(mobileStrings(context).biometricUnavailable),
    content: Text(result.message),
    actions: [
      if (result.canRetry)
        TextButton(
          onPressed: onRetry,
          child: Text(mobileStrings(context).tryAgain),
        ),
      TextButton(onPressed: onBack, child: Text(mobileStrings(context).back)),
      TextButton(
        onPressed: onPassword,
        child: Text(mobileStrings(context).signInEmailPassword),
      ),
    ],
  );
}

class PasswordLoginScreen extends StatefulWidget {
  final String initialEmail;
  final VoidCallback? onSessionUnlocked;
  final bool webFramed;

  const PasswordLoginScreen({
    super.key,
    this.initialEmail = "",
    this.onSessionUnlocked,
    this.webFramed = false,
  });

  @override
  State<PasswordLoginScreen> createState() => _PasswordLoginScreenState();
}

class _PasswordLoginScreenState extends State<PasswordLoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final emailFocusNode = FocusNode();
  final authPreferences = AuthPreferencesService();
  bool loading = false;

  Future<void> signInSocial(SocialProvider provider) async {
    setState(() => loading = true);
    try {
      final result = await SocialAuthService().signIn(provider);
      if (result.cancelled) return;
      if (result.credential?.user == null) {
        throw StateError('Sign-in did not return an account.');
      }
      widget.onSessionUnlocked?.call();
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            SocialAuthService.errorMessage(error, provider: provider),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    emailController.text = widget.initialEmail;
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    emailFocusNode.dispose();
    super.dispose();
  }

  Future<void> enrollBiometricAfterPasswordLogin({
    required User user,
    required String email,
    required String password,
  }) async {
    if (kIsWeb) return;
    try {
      await authPreferences.enrollBiometricLoginForPasswordSession(
        user: user,
        email: email,
        password: password,
      );
    } catch (error) {
      debugPrint("Biometric enrollment skipped after password login: $error");
    }
  }

  Future<void> signIn() async {
    final email = authPreferences.normalizeEmail(emailController.text);
    final password = passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).enterEmailPassword)),
      );
      return;
    }

    setState(() => loading = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        try {
          await SocialAuthService.linkAfterVerifiedPasswordSignIn(user);
        } catch (error) {
          debugPrint('Optional social account link failed: $error');
        }
        await enrollBiometricAfterPasswordLogin(
          user: user,
          email: email,
          password: password,
        );
      }
      widget.onSessionUnlocked?.call();
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      if (Navigator.canPop(context)) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).signInError)),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> openPasswordRecovery() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PasswordRecoveryScreen(initialEmail: emailController.text),
      ),
    );
  }

  void returnToAuthenticationMethods() {
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) =>
            LoginScreen(onSessionUnlocked: widget.onSessionUnlocked),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.webFramed ? Colors.transparent : null,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!widget.webFramed)
            Image.asset(
              "assets/branding/login_background_stroyka.png",
              fit: BoxFit.cover,
            ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 72).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: Center(
                      child: FractionallySizedBox(
                        widthFactor:
                            widget.webFramed || constraints.maxWidth < 480
                            ? 1
                            : 0.88,
                        child: StroykaSurface(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                          texture: "assets/branding/texture_light_cloud.jpg",
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StroykaInputField(
                                controller: emailController,
                                focusNode: emailFocusNode,
                                hintText: mobileStrings(context).email,
                                prefixIcon: Icons.mail_outline,
                              ),
                              const SizedBox(height: 12),
                              StroykaInputField(
                                controller: passwordController,
                                hintText: mobileStrings(context).password,
                                prefixIcon: Icons.lock_outline,
                                isPassword: true,
                              ),
                              const SizedBox(height: 20),
                              StroykaButton(
                                onPressed: loading ? null : signIn,
                                width: double.infinity,
                                child: loading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(mobileStrings(context).signIn),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: openPasswordRecovery,
                                child: Text(
                                  mobileStrings(context).forgotPasswordVariant,
                                ),
                              ),
                              MobileSocialAuthButtons(
                                enabled: !loading,
                                onEmail: emailFocusNode.requestFocus,
                                onSelected: signInSocial,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 8, top: 6),
                child: IconButton(
                  onPressed: loading ? null : returnToAuthenticationMethods,
                  tooltip: mobileStrings(context).authenticationMethods,
                  icon: const Icon(Icons.exit_to_app, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
