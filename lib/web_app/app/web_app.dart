import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../l10n/mobile_locale.dart';
import '../theme/web_theme.dart';
import 'web_auth_gate.dart';
import '../../theme/stroyka_background.dart';

class StroykaWebApp extends StatelessWidget {
  const StroykaWebApp({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = MobileLocaleScope.maybeOf(context);
    if (controller != null) {
      return ValueListenableBuilder<Locale>(
        valueListenable: controller,
        builder: (_, locale, child) => _app(locale, child!),
        child: const WebAuthGate(),
      );
    }
    return _app(const Locale('en'), const WebAuthGate());
  }

  Widget _app(Locale locale, Widget home) {
    return MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      title: 'STROYKA Web',
      debugShowCheckedModeBanner: false,
      theme: WebTheme.light,
      builder: (context, child) => StroykaBackground(
        child: ColoredBox(
          color: WebTheme.page.withValues(alpha: 0.89),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: home,
    );
  }
}
