import 'package:flutter/material.dart';

import 'app_blueprint.dart';
import 'app_colors.dart';
import 'app_spacing.dart';

class StroykaInputField extends StatelessWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;
  final IconData? prefixIcon;
  final bool isPassword;

  const StroykaInputField({
    super.key,
    this.controller,
    this.focusNode,
    required this.hintText,
    this.prefixIcon,
    this.isPassword = false,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const BlueprintDecorationPainter(
        fillColor: AppColors.surface,
        lineColor: Color(0xFF9FB4C1),
        gridColor: Color(0xFF1262B3),
        radius: 6,
        subtle: true,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          obscureText: isPassword,
          style: const TextStyle(
            color: Color(0xFF142B3D),
            fontSize: 16,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: AppColors.muted),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, color: const Color(0xFF142B3D))
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
      ),
    );
  }
}

class StroykaDropdown extends StatefulWidget {
  final List<String> items;
  final String value;
  final Function(String?) onChanged;

  const StroykaDropdown({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  @override
  State<StroykaDropdown> createState() => _StroykaDropdownState();
}

class _StroykaDropdownState extends State<StroykaDropdown> {
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const BlueprintDecorationPainter(
        fillColor: AppColors.surface,
        lineColor: Color(0xFF9FB4C1),
        gridColor: Color(0xFF1262B3),
        radius: 6,
        subtle: true,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: widget.value,
            isExpanded: true,
            menuMaxHeight: 320,
            borderRadius: BorderRadius.circular(8),
            itemHeight: null,
            icon: const Icon(
              Icons.keyboard_arrow_down,
              color: Color(0xFF142B3D),
            ),
            style: const TextStyle(
              color: Color(0xFF142B3D),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            dropdownColor: Colors.white,
            onChanged: widget.onChanged,
            items: widget.items.map<DropdownMenuItem<String>>((String value) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class StroykaInputBorder extends OutlineInputBorder {
  const StroykaInputBorder({
    super.borderSide = const BorderSide(
      color: Color(0xFFABB2BF),
      width: 0.5,
    ),
    super.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  OutlineInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) {
    return StroykaInputBorder(
      borderSide: borderSide ?? this.borderSide,
      borderRadius: borderRadius ?? this.borderRadius,
    );
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final painter = BlueprintDecorationPainter(
      fillColor: Colors.white.withValues(alpha: 0.04),
      lineColor: borderSide.color,
      gridColor: const Color(0xFF1262B3),
      radius: 6,
      subtle: true,
    );
    canvas.save();
    canvas.translate(rect.left, rect.top);
    painter.paint(canvas, rect.size);
    canvas.restore();
  }
}

class AppInputFields {
  static InputDecoration decoration({
    String? label,
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      contentPadding: AppSpacing.field,
    );
  }

  static InputDecorationTheme theme() {
    StroykaInputBorder border(Color color, {double width = 1}) {
      return StroykaInputBorder(
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      labelStyle: const TextStyle(
        color: Color(0xFF142B3D),
        fontWeight: FontWeight.w700,
      ),
      hintStyle: const TextStyle(
        color: Color(0xFF536979),
        fontWeight: FontWeight.w600,
      ),
      prefixIconColor: const Color(0xFF142B3D),
      suffixIconColor: const Color(0xFF142B3D),
      border: border(const Color(0xFFABB2BF), width: 0.5),
      enabledBorder: border(const Color(0xFFABB2BF), width: 0.5),
      focusedBorder: border(const Color(0xFF1262B3), width: 1.5),
      errorBorder: border(AppColors.danger.withValues(alpha: 0.72)),
      focusedErrorBorder: border(AppColors.danger, width: 1.4),
    );
  }
}
