import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_shapes.dart';
import 'app_spacing.dart';

/// Buton, input, cip ve liste stilleri tek yerde.
class ComponentStyles {
  ComponentStyles._();

  static ButtonStyle primaryButton() => FilledButton.styleFrom(
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.onBrand,
        disabledBackgroundColor: AppColors.brand.withValues(alpha: 0.35),
        disabledForegroundColor: AppColors.onBrand.withValues(alpha: 0.6),
        minimumSize: const Size(64, AppShapes.buttonHeight),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: RoundedRectangleBorder(borderRadius: AppShapes.button),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      );

  /// Ikincil: seffaf zemin + ince kenar. Tonal dugmeler de bunu kullanir.
  static ButtonStyle secondaryButton({Color fg = AppColors.textPrimary, Color border = AppColors.outline}) =>
      OutlinedButton.styleFrom(
        foregroundColor: fg,
        backgroundColor: Colors.transparent,
        side: BorderSide(color: border),
        minimumSize: const Size(64, AppShapes.buttonHeight),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: RoundedRectangleBorder(borderRadius: AppShapes.button),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      );

  static ButtonStyle ghostButton({Color fg = AppColors.brand}) => TextButton.styleFrom(
        foregroundColor: fg,
        minimumSize: const Size(AppShapes.minTouch, AppShapes.minTouch),
        shape: RoundedRectangleBorder(borderRadius: AppShapes.button),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      );

  static InputDecorationTheme inputTheme({
    Color fill = AppColors.surface,
    Color border = AppColors.outline,
    Color focus = AppColors.outlineStrong,
    Color hint = AppColors.textTertiary,
  }) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: AppShapes.button,
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecorationTheme(
      filled: true,
      fillColor: fill,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      hintStyle: TextStyle(color: hint, fontSize: 14),
      border: b(border),
      enabledBorder: b(border),
      focusedBorder: b(focus, 1.5),
      errorBorder: b(AppColors.danger),
      focusedErrorBorder: b(AppColors.danger, 1.5),
    );
  }

  static ChipThemeData chipTheme() => ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.brandContainer,
        disabledColor: AppColors.surface,
        side: const BorderSide(color: AppColors.outline),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: AppColors.brand, fontSize: 12, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        showCheckmark: false,
      );
}
