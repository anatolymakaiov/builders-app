import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/main.dart';
import 'package:test_app/models/service_provider.dart';
import 'package:test_app/screens/edit_profile_screen.dart';
import 'package:test_app/screens/home_screen.dart';
import 'package:test_app/screens/login_screen.dart';
import 'package:test_app/services/auth_session_resolver.dart';
import 'package:test_app/services/multi_account_service.dart';
import 'package:test_app/services/registration_lifecycle.dart';
import 'package:test_app/web_app/app/web_auth_gate.dart';
import 'package:test_app/web_app/portrait/portrait_web_auth.dart';
import 'package:test_app/web_app/portrait/portrait_web_shell.dart';
import 'package:test_app/web_app/shell/web_shell.dart';
import 'package:test_app/widgets/service_provider_unavailable.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'service-provider-test';
}

const provider = {
  'role': serviceProviderRole,
  'registrationFormComplete': false
};

void main() {
  test('the authoritative provider role wins over legacy draft and legal flow',
      () {
    final result = AuthSessionResolver.classify(
      profile: provider,
      draft: {'role': 'worker', 'registrationFormComplete': true},
      hasAcceptedLegal: (_, __) => fail('Employment legal must not run'),
    );
    expect(
        result.destination, AuthSessionDestination.serviceProviderUnavailable);
    expect(result.role, serviceProviderRole);
    expect(result.profile, provider);
    expect(RegistrationLifecycle.canDiscard(provider), isFalse);
    expect(
        AuthSessionResolver.classify(profile: provider, draft: null)
            .destination,
        AuthSessionDestination.serviceProviderUnavailable);
    expect(
        AuthSessionResolver.classify(
            profile: {...provider, 'accountDeleted': true}).destination,
        AuthSessionDestination.deleted);
    expect(
        AuthSessionResolver.classify(
            profile: {'role': 'worker', 'profileComplete': true},
            draft: provider,
            hasAcceptedLegal: (_, __) => true).destination,
        AuthSessionDestination.home);
  });

  test('existing role IDs and legacy role fallback still resolve as before',
      () {
    for (final (stored, resolved) in [
      ('worker', 'worker'),
      ('employer', 'employer'),
      ('company', 'worker'),
      ('admin', 'admin'),
      (null, 'worker'),
    ]) {
      final result = AuthSessionResolver.classify(
        profile: {'role': stored, 'profileComplete': true},
        hasAcceptedLegal: (_, __) => true,
      );
      expect(result.role, resolved);
      expect(result.destination, AuthSessionDestination.home);
    }
  });

  for (final (label, size, code) in [
    ('Mobile', const Size(320, 710), 'ru'),
    ('Desktop Web', const Size(1360, 800), 'en'),
    ('Portrait Web', const Size(390, 840), 'pl'),
    ('Mobile Ukrainian', const Size(360, 710), 'uk'),
  ]) {
    testWidgets('$label gates Services without an employment shell',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(MultiAccountState.resetForTesting);
      final user = _User();
      final changes = Stream<User?>.value(user);
      var signedOut = false;
      Future<void> signOut() async => signedOut = true;
      Future<AuthSessionResolution> resolve(User _) async =>
          AuthSessionResolver.classify(profile: provider);
      await tester.pumpWidget(MaterialApp(
        locale: Locale(code),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: label.startsWith('Mobile')
            ? AuthGate(authChanges: changes, resolve: resolve, signOut: signOut)
            : WebAuthGate(
                authChanges: changes, resolve: resolve, signOut: signOut),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(WebShell), findsNothing);
      expect(find.byType(PortraitWebShell), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(PortraitWebRegistration), findsNothing);
      expect(find.byType(ProfileScreen), findsNothing);
      final blocked = find.byType(ServiceProviderUnavailable);
      final strings = AppLocalizations.of(tester.element(blocked));
      expect(find.text(strings.serviceProviderRole), findsOneWidget);
      await tester.tap(find.text(strings.logout));
      await tester.pumpAndSettle();
      expect(signedOut, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
