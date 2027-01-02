import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/l10n/generated/app_localizations.dart';
import 'package:test_app/screens/password_recovery_screen.dart';
import 'package:test_app/theme/app_theme.dart';

void main() {
  testWidgets('Russian reset action has room for the whole label at 320px',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: const PasswordRecoveryScreen(),
    ));
    await tester.pumpAndSettle();
    final button = find.byType(StroykaButton);
    final label = AppLocalizations.of(tester.element(button)).sendResetEmail;
    final text = find.text(label);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    final paragraph = tester.renderObject<RenderBox>(text);
    final available = paragraph.size;
    expect(available.height,
        greaterThanOrEqualTo(paragraph.getMaxIntrinsicHeight(available.width)));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('recovery Back returns to sign-in without losing email',
      (tester) async {
    final loginEmail = TextEditingController(text: 'worker@example.com');
    addTearDown(loginEmail.dispose);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) {
          return Column(children: [
            TextField(controller: loginEmail),
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PasswordRecoveryScreen(
                  initialEmail: loginEmail.text,
                ),
              )),
              child: const Text('Open recovery'),
            ),
          ]);
        }),
      ),
    ));

    await tester.tap(find.text('Open recovery'));
    await tester.pumpAndSettle();
    expect(find.text('Password recovery'), findsOneWidget);
    expect(find.text('worker@example.com'), findsOneWidget);

    await tester.tap(find.text('SMS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Open recovery'), findsOneWidget);
    expect(loginEmail.text, 'worker@example.com');
  });
}
