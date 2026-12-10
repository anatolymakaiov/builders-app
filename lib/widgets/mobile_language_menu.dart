import 'package:flutter/material.dart';

import '../l10n/mobile_locale.dart';
import '../l10n/mobile_strings.dart';

class MobileLanguageMenu extends StatelessWidget {
  const MobileLanguageMenu({super.key});

  static const languages = {
    'en': 'English',
    'ru': 'Русский',
    'uk': 'Українська',
    'pl': 'Polski',
  };

  @override
  Widget build(BuildContext context) {
    final controller = MobileLocaleScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    final selected = Localizations.localeOf(context).languageCode;
    final strings = mobileStrings(context);
    return PopupMenuButton<String>(
      tooltip: strings.labelValue(
          strings.chooseLanguage, languages[selected] ?? languages['en']!),
      icon: _Flag(selected),
      itemBuilder: (_) => [
        for (final language in languages.entries)
          PopupMenuItem(
            value: language.key,
            child: Row(
              children: [
                _Flag(language.key),
                const SizedBox(width: 12),
                Expanded(child: Text(language.value)),
                if (selected == language.key) const Icon(Icons.check, size: 18),
              ],
            ),
          ),
      ],
      onSelected: (code) async {
        try {
          await controller.select(Locale(code));
        } catch (_) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mobileStrings(context).languageNotSaved)),
          );
        }
      },
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag(this.code);

  final String code;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 24,
        child: ClipOval(
          child: CustomPaint(painter: _FlagPainter(code)),
        ),
      );
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.code);

  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final paint = Paint();
    final bands = switch (code) {
      'ru' => const [Color(0xFFFFFFFF), Color(0xFF0039A6), Color(0xFFD52B1E)],
      'uk' => const [Color(0xFF0057B7), Color(0xFFFFD700)],
      'pl' => const [Color(0xFFFFFFFF), Color(0xFFDC143C)],
      _ => const [Color(0xFF012169)],
    };
    for (var i = 0; i < bands.length; i++) {
      canvas.drawRect(
        Rect.fromLTRB(0, i * height / bands.length, width,
            (i + 1) * height / bands.length),
        paint..color = bands[i],
      );
    }
    if (code == 'en') {
      void cross(Color color, double diagonal, double straight) {
        paint
          ..color = color
          ..strokeWidth = diagonal * width;
        canvas.drawLine(Offset.zero, Offset(width, height), paint);
        canvas.drawLine(Offset(width, 0), Offset(0, height), paint);
        paint.strokeWidth = straight * width;
        canvas.drawLine(Offset(width / 2, 0), Offset(width / 2, height), paint);
        canvas.drawLine(
            Offset(0, height / 2), Offset(width, height / 2), paint);
      }

      cross(Colors.white, .18, .29);
      cross(const Color(0xFFC8102E), .065, .16);
    }
    canvas.drawCircle(
      Offset(width / 2, height / 2),
      width / 2 - .5,
      paint
        ..color = const Color(0x40000000)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) => oldDelegate.code != code;
}
