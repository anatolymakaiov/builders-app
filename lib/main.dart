import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';
import 'l10n/generated/app_localizations.dart';
import 'l10n/mobile_locale.dart';
import 'services/app_navigation.dart';
import 'services/notification_service.dart';
import 'services/multi_account_service.dart';
import 'services/post_registration_refresh_service.dart';
import 'services/auth_session_resolver.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';
import 'theme/stroyka_background.dart';
import 'widgets/legal_documents.dart';
import 'widgets/auth_session_gate.dart';
import 'widgets/service_provider_unavailable.dart';
import 'widgets/service_provider_workspace_view.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }
  final auth = FirebaseAuth.instance;
  final locale = MobileLocale(
    accounts: auth.authStateChanges().map((user) => user?.uid),
    initialAccount: auth.currentUser?.uid,
  );
  await locale.ready;
  runApp(MobileLocaleScope(controller: locale, child: const JobApp()));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeNotifications());
  });
}

Future<void> _initializeNotifications() async {
  try {
    await NotificationService().init();
  } catch (error, stackTrace) {
    debugPrint('Notification startup initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

class JobApp extends StatelessWidget {
  const JobApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = MobileLocaleScope.maybeOf(context);
    if (locale == null) return _app(const Locale('en'));
    return ValueListenableBuilder<Locale>(
      valueListenable: locale,
      builder: (_, selected, child) => _app(selected, home: child),
      child: const AuthGate(),
    );
  }

  Widget _app(Locale locale, {Widget? home}) {
    return MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      title: 'STROYKA',
      navigatorKey: appNavigatorKey,
      navigatorObservers: [KeyboardDismissNavigatorObserver()],
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: StroykaBackground(child: child ?? const SizedBox()),
        );
      },
      home: home ?? const AuthGate(),
    );
  }
}

class KeyboardDismissNavigatorObserver extends NavigatorObserver {
  void dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    dismissKeyboard();
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    dismissKeyboard();
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    dismissKeyboard();
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    dismissKeyboard();
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.authChanges, this.resolve, this.signOut});

  final Stream<User?>? authChanges;
  final Future<AuthSessionResolution> Function(User)? resolve;
  final Future<void> Function()? signOut;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  late final postRegistrationRefresh = PostRegistrationRefreshService();
  String? _lastReadyUid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 🔥 ONLINE / OFFLINE
  Future<void> updateStatus(bool isOnline) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _lastReadyUid != user.uid) return;

    try {
      await FirebaseFirestore.instance.collection("users").doc(user.uid).update(
        {"isOnline": isOnline, "lastSeen": FieldValue.serverTimestamp()},
      );
    } catch (_) {
      // New registrations may not have a Firestore profile document yet.
    }
  }

  /// 🔥 lifecycle
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      updateStatus(true); // 🟢 online
    } else {
      updateStatus(false); // 🔴 offline
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthSessionGate(
      authChanges: widget.authChanges,
      resolve: widget.resolve,
      signedOut: (_) {
        _lastReadyUid = null;
        return LoginScreen(
          postRegistrationHomeBuilder: (_) => const AuthGate(),
        );
      },
      resolved: (context, user, resolution, refresh) {
        final settings = resolution.profile['settings'];
        final legacyChoice =
            (settings is Map ? settings['language'] : null) ??
            resolution.profile['language'];
        final onboarding =
            resolution.destination == AuthSessionDestination.registration ||
            resolution.destination == AuthSessionDestination.legal ||
            resolution.destination ==
                AuthSessionDestination.serviceProviderStart ||
            resolution.destination ==
                AuthSessionDestination.serviceProviderWorkspace ||
            resolution.destination == AuthSessionDestination.profile;
        if (legacyChoice is String || onboarding) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              MobileLocaleScope.read(context)?.restoreAccountChoice(
                user.uid,
                legacyChoice: legacyChoice is String ? legacyChoice : null,
                onboarding: onboarding,
              );
            }
          });
        }
        switch (resolution.destination) {
          case AuthSessionDestination.serviceProviderStart:
          case AuthSessionDestination.serviceProviderWorkspace:
            _lastReadyUid = null;
            return ServiceProviderWorkspaceView(
              initialWorkspace: resolution.initialWorkspace,
              key: ValueKey('services:${user.uid}'),
              uid: user.uid,
              resumeCreation:
                  resolution.destination ==
                  AuthSessionDestination.serviceProviderStart,
              onSignOut: widget.signOut ?? FirebaseAuth.instance.signOut,
            );
          case AuthSessionDestination.serviceProviderUnavailable:
            _lastReadyUid = null;
            return ServiceProviderUnavailable(
              onSignOut: widget.signOut ?? FirebaseAuth.instance.signOut,
            );
          case AuthSessionDestination.registration:
            return LoginScreen(
              key: ValueKey('registration:${user.uid}'),
              initialRegistration: true,
              resumeRegistration: true,
              postRegistrationHomeBuilder: (_) => const AuthGate(),
            );
          case AuthSessionDestination.legal:
            return LegalAcceptanceScreen(
              role: resolution.role,
              userId: user.uid,
              onAccepted: (_) async => refresh(),
            );
          case AuthSessionDestination.profile:
            return ProfileScreen(
              onProfileSaved: () async {
                await postRegistrationRefresh.refreshAfterRegistration(
                  user.uid,
                );
                refresh();
              },
            );
          case AuthSessionDestination.home:
            if (_lastReadyUid != user.uid) {
              _lastReadyUid = user.uid;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted ||
                    FirebaseAuth.instance.currentUser?.uid != user.uid) {
                  return;
                }
                updateStatus(true);
                MultiAccountState.markShellRefreshed(user.uid);
                MultiAccountService()
                    .completePendingNewAccountLink()
                    .catchError(
                      (error) => debugPrint(
                        'Pending account link could not be completed: $error',
                      ),
                    );
              });
            }
            return HomeScreen(key: ValueKey('home:${user.uid}'));
          case AuthSessionDestination.deleted:
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
        }
      },
    );
  }
}
