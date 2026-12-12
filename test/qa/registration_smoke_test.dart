import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/screens/login_screen.dart';
import 'package:test_app/services/address_lookup_service.dart';
import 'package:test_app/web_app/app/web_auth_gate.dart';
import 'package:test_app/web_app/portrait/portrait_web_auth.dart';
import 'package:test_app/widgets/legal_documents.dart';
import 'package:test_app/widgets/service_provider_workspace_view.dart';

import 'qa_client.dart';

const _password = 'Local-emulator-only-7';
final _fields = find.byType(TextField);
final _captureKey = GlobalKey();

class _LocalAddresses extends RegistrationAddressLookupService {
  @override
  Future<List<PostalAddress>> lookupAddresses(String postcode) async => [];
}

Future<void> _wait(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 120; attempt++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
  }
  final error = tester.takeException();
  if (error != null) {
    debugPrint('QA UI error while waiting for $finder: $error');
    throw StateError('QA UI error while waiting for $finder.');
  }
  final message =
      'Timed out waiting for $finder. Visible labels: '
      '${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data).whereType<String>().take(24).join(" / ")}';
  print(message); // ignore: avoid_print
  throw StateError(message);
}

Future<void> _mount(WidgetTester tester, Widget app) async {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    debugPrintSynchronously('QA Flutter error: ${details.exceptionAsString()}');
    previous?.call(details);
  };
  try {
    await tester.pumpWidget(RepaintBoundary(key: _captureKey, child: app));
  } finally {
    FlutterError.onError = previous;
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _wait(tester, finder);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _withDiagnostics(
  Future<void> Function(WidgetTester) body,
  WidgetTester tester,
) async {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    debugPrintSynchronously('QA Flutter error: ${details.exceptionAsString()}');
    previous?.call(details);
  };
  try {
    await body(tester);
  } catch (error) {
    debugPrintSynchronously('QA case failure: $error');
    await tester.runAsync(() async {
      final boundary = _captureKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary || boundary.debugNeedsPaint) {
        return;
      }
      try {
        final image = await boundary.toImage(pixelRatio: 1);
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) return;
          final name = 'failure-${DateTime.now().microsecondsSinceEpoch}';
          await http
              .post(
                Uri.parse('http://127.0.0.1:14557/screenshot/$name.png'),
                headers: {'Content-Type': 'image/png'},
                body: png.buffer.asUint8List(),
              )
              .timeout(const Duration(seconds: 5));
        } finally {
          image.dispose();
        }
      } catch (_) {
        debugPrintSynchronously('QA screenshot unavailable for this frame.');
      }
    });
    rethrow;
  } finally {
    FlutterError.onError = previous;
  }
}

Future<void> _fill(WidgetTester tester, Finder finder, String value) async {
  await _wait(tester, finder);
  await tester.ensureVisible(finder);
  await tester.enterText(finder, value);
  await tester.pump();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      (widget.decoration?.labelText == label ||
          widget.decoration?.hintText == label),
);

Widget _app(Widget page) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: page,
);

void _size(WidgetTester tester, int width, int height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUpAll(() async {
    if (qaEnabled) await initQaClient();
  });
  for (final role in ['Worker', 'Employer', 'Service Provider']) {
    testWidgets(
      '$role email registration persists in emulator',
      (tester) => _withDiagnostics((tester) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => FirebaseAuth.instance.signOut());
        _size(tester, 1440, 960);
        final email =
            '${role.toLowerCase().replaceAll(' ', '-')}-new@example.invalid';
        await _mount(
          tester,
          _app(
            LoginScreen(
              initialRegistration: true,
              registrationAddressLookup: _LocalAddresses(),
              postRegistrationHomeBuilder: (_) => const WebAuthGate(),
            ),
          ),
        );
        await _tap(tester, find.text('Register with email'));
        if (role == 'Service Provider') {
          // The availability callable is asynchronous even on loopback.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 400)),
          );
          await tester.pump();
        }
        if (role != 'Worker') {
          await _tap(tester, find.byType(DropdownButtonFormField<String>));
          await _tap(tester, find.text(role).last);
        }
        await _tap(tester, find.text('Next'));
        if (role == 'Service Provider') {
          await _fill(tester, _field('Email'), email);
        } else {
          await _fill(tester, _field('First name'), 'Synthetic');
          await _fill(tester, _field('Last name'), role);
          await _tap(tester, find.text('Next'));
          if (role == 'Worker') {
            await _fill(tester, _field('Primary trade'), 'Dryliner');
            await _tap(tester, find.text('Dryliner').last);
          } else {
            await _fill(tester, _field('Company name'), 'Synthetic QA Company');
          }
          await _tap(tester, find.text('Next'));
          await _fill(tester, _field('Postcode'), 'M1 1AE');
          await _fill(tester, _field('Address Line 1'), '1 QA Street');
          await _fill(tester, _field('Town / City'), 'Manchester');
          await _tap(tester, find.text('Next'));
          await _fill(tester, _field('Email address'), email);
          await _tap(tester, find.text('Next'));
          await _fill(
            tester,
            _field('Phone number'),
            role == 'Worker' ? '+447700900031' : '+447700900032',
          );
          await _tap(tester, find.text('Next'));
        }
        await _fill(tester, _field('Password'), _password);
        await _tap(tester, find.text('Create account').last);
        await _wait(
          tester,
          role == 'Service Provider'
              ? find.byType(ServiceProviderWorkspaceView)
              : find.byType(LegalAcceptanceScreen),
        );
        await tester.runAsync(() async {
          final auth = FirebaseAuth.instance;
          final uid = auth.currentUser!.uid;
          expect(auth.currentUser!.email, email);
          expect(auth.currentUser!.emailVerified, isFalse);
          await auth.signOut();
          final result = await auth.signInWithEmailAndPassword(
            email: email,
            password: _password,
          );
          expect(result.user!.uid, uid);
          final firestore = FirebaseFirestore.instance;
          const server = GetOptions(source: Source.server);
          if (role == 'Service Provider') {
            expect(
              (await firestore.doc('users/$uid').get(server)).get('role'),
              'service_provider',
            );
            expect(
              (await firestore
                      .doc('service_provider_accounts/$uid')
                      .get(server))
                  .get('providerId'),
              uid,
            );
          } else {
            final draft = await firestore
                .doc('pending_registrations/$uid')
                .get(server);
            expect(draft.get('role'), role.toLowerCase());
            expect(draft.get('registrationLastName'), role);
            expect(draft.get('townCity'), 'Manchester');
          }
        });
      }, tester),
      skip: !qaEnabled,
      timeout: const Timeout(Duration(seconds: 100)),
    );
  }

  for (final width in [390, 430, 768, 1440]) {
    testWidgets(
      'authenticated Web Provider session at ${width}px',
      (tester) => _withDiagnostics((tester) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => FirebaseAuth.instance.signOut());
        _size(tester, width, width == 1440 ? 900 : 960);
        await _mount(tester, _app(const WebAuthGate()));
        if (width != 1440) {
          await _wait(tester, find.byType(PortraitWebLanding));
          await _tap(
            tester,
            find
                .descendant(
                  of: find.byType(PortraitWebLanding),
                  matching: find.text('Enter'),
                )
                .first,
          );
          await _wait(tester, find.byType(PortraitWebPasswordLogin));
        } else {
          await _wait(tester, find.byType(WebLoginPage));
        }
        if (_fields.evaluate().isEmpty) await _tap(tester, find.text('Enter'));
        await _fill(
          tester,
          _field('Email').last,
          'provider-basic@example.invalid',
        );
        await _fill(tester, _field('Password').last, _password);
        final submit = find.text('Sign in');
        if (submit.evaluate().isNotEmpty) {
          await _tap(tester, submit.last);
        } else {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();
        }
        await _wait(tester, find.byType(ServiceProviderWorkspaceView));
        expect(FirebaseAuth.instance.currentUser!.uid, 'provider-basic');
        expect(tester.takeException(), isNull);
      }, tester),
      skip: !qaEnabled,
      timeout: const Timeout(Duration(seconds: 100)),
    );
  }
}
