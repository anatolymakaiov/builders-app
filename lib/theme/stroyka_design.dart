import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Shared component defaults. Desktop retains its compact toolbar metrics.
abstract final class StroykaDesign {
  static const radius = 10.0;
  static const button = 8.0;
  static const paper = BorderRadius.all(Radius.circular(radius));
  static const outline = BorderSide(color: AppColors.border);
  static const shape = RoundedRectangleBorder(
    borderRadius: paper,
    side: outline,
  );
  static const control = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(button)),
  );

  static const navigation = NavigationBarThemeData(
    height: 68,
    backgroundColor: AppColors.navigation,
    surfaceTintColor: Colors.transparent,
    indicatorColor: Color(0xFF174568),
    iconTheme: WidgetStateProperty<IconThemeData>.fromMap({
      WidgetState.selected: IconThemeData(
        color: AppColors.navigationActive,
        size: 23,
      ),
      WidgetState.any: IconThemeData(color: AppColors.navigationRest, size: 23),
    }),
    labelTextStyle: WidgetStateProperty<TextStyle>.fromMap({
      WidgetState.selected: TextStyle(
        fontSize: 12,
        color: AppColors.navigationActive,
        fontWeight: FontWeight.w700,
      ),
      WidgetState.any: TextStyle(
        fontSize: 12,
        color: AppColors.navigationRest,
        fontWeight: FontWeight.w500,
      ),
    }),
  );

  static ThemeData components(ThemeData base) {
    return base.copyWith(
      navigationBarTheme: navigation,
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.selected,
        selectedIconTheme: IconThemeData(color: AppColors.action),
        unselectedIconTheme: IconThemeData(color: AppColors.muted),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        elevation: 4,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        contentTextStyle: TextStyle(
          fontSize: 16,
          height: 1.4,
          color: AppColors.ink,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        dragHandleColor: AppColors.muted,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.action,
        linearTrackColor: AppColors.selected,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.navigation,
        actionTextColor: AppColors.navigationActive,
        contentTextStyle: TextStyle(
          fontSize: 15,
          color: Colors.white,
          height: 1.35,
        ),
        shape: control,
        behavior: SnackBarBehavior.floating,
      ),
      menuTheme: const MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(AppColors.surface),
          surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(shape),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.surfaceAlt,
        selectedColor: AppColors.selected,
        side: outline,
        shape: control,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) &&
                  !states.contains(WidgetState.disabled)
              ? AppColors.action
              : null,
        ),
      ),
    );
  }
}
