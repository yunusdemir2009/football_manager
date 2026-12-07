import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_shapes.dart';
import 'app_spacing.dart';
import 'app_typography.dart';
import 'component_styles.dart';

/// Pitch Console: Material 3 koyu tema (ana) + ayni rollerle sade acik tema.
class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: AppColors.brand,
      onPrimary: AppColors.onBrand,
      primaryContainer: AppColors.brandContainer,
      onPrimaryContainer: AppColors.textPrimary,
      secondary: AppColors.accent,
      onSecondary: AppColors.textPrimary,
      secondaryContainer: AppColors.surfaceHigh, // FilledButton.tonal bu rengi kullanir
      onSecondaryContainer: AppColors.textPrimary,
      tertiary: AppColors.warning,
      tertiaryContainer: AppColors.warningContainer,
      onTertiaryContainer: AppColors.warning,
      error: AppColors.danger,
      onError: AppColors.textPrimary,
      errorContainer: AppColors.dangerContainer,
      onErrorContainer: AppColors.danger,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.bg,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surfaceHigh,
      surfaceContainerHighest: AppColors.surfaceOverlay,
      outline: AppColors.outlineStrong,
      outlineVariant: AppColors.outline,
    );
    return _build(
      scheme: scheme,
      bg: AppColors.bg,
      surface: AppColors.surface,
      high: AppColors.surfaceHigh,
      overlay: AppColors.surfaceOverlay,
      outline: AppColors.outline,
      text: AppColors.textPrimary,
      text2: AppColors.textSecondary,
      brand: AppColors.brand,
      brandContainer: AppColors.brandContainer,
    );
  }

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.lightBrand,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD7F2E1),
      onPrimaryContainer: AppColors.lightTextPrimary,
      secondary: AppColors.accent,
      secondaryContainer: AppColors.lightSurfaceHigh,
      onSecondaryContainer: AppColors.lightTextPrimary,
      error: Color(0xFFC62828),
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextSecondary,
      surfaceContainerLowest: AppColors.lightBg,
      surfaceContainerLow: AppColors.lightSurface,
      surfaceContainer: AppColors.lightSurface,
      surfaceContainerHigh: AppColors.lightSurfaceHigh,
      surfaceContainerHighest: AppColors.lightSurfaceHigh,
      outline: AppColors.lightOutline,
      outlineVariant: AppColors.lightOutline,
    );
    return _build(
      scheme: scheme,
      bg: AppColors.lightBg,
      surface: AppColors.lightSurface,
      high: AppColors.lightSurfaceHigh,
      overlay: AppColors.lightSurface,
      outline: AppColors.lightOutline,
      text: AppColors.lightTextPrimary,
      text2: AppColors.lightTextSecondary,
      brand: AppColors.lightBrand,
      brandContainer: const Color(0xFFD7F2E1),
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color bg,
    required Color surface,
    required Color high,
    required Color overlay,
    required Color outline,
    required Color text,
    required Color text2,
    required Color brand,
    required Color brandContainer,
  }) {
    final tt = AppTypography.textTheme(text, text2);
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      fontFamily: AppTypography.fontFamily,
      textTheme: tt,
      splashFactory: InkRipple.splashFactory,
      dividerColor: outline,
      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
        shape: AppShapes.cardShape(outline),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: tt.titleLarge,
        shape: Border(bottom: BorderSide(color: outline)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: AppShapes.navHeight,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: brandContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => tt.labelSmall!.copyWith(
            color: s.contains(WidgetState.selected) ? brand : text2)),
        iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(size: 24, color: s.contains(WidgetState.selected) ? brand : text2)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: brand,
        unselectedItemColor: text2,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: tt.labelSmall!.copyWith(color: brand),
        unselectedLabelStyle: tt.labelSmall,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: brand,
        unselectedLabelColor: text2,
        labelStyle: tt.labelLarge,
        unselectedLabelStyle: tt.labelLarge!.copyWith(color: text2),
        indicatorColor: brand,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: outline,
      ),
      chipTheme: isDark ? ComponentStyles.chipTheme() : null,
      inputDecorationTheme: isDark
          ? ComponentStyles.inputTheme()
          : ComponentStyles.inputTheme(
              fill: surface, border: outline, focus: AppColors.lightTextSecondary, hint: AppColors.lightTextSecondary),
      filledButtonTheme: FilledButtonThemeData(
        // Renkler colorScheme'den gelir: FilledButton = marka, .tonal = surfaceHigh.
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, AppShapes.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          shape: RoundedRectangleBorder(borderRadius: AppShapes.button),
          textStyle: tt.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ComponentStyles.secondaryButton(fg: text, border: outline),
      ),
      textButtonTheme: TextButtonThemeData(style: ComponentStyles.ghostButton(fg: brand)),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppShapes.button)),
          side: WidgetStatePropertyAll(BorderSide(color: outline)),
          textStyle: WidgetStatePropertyAll(tt.labelMedium!.copyWith(color: null)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? brandContainer : Colors.transparent),
          foregroundColor:
              WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : text2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: AppShapes.cardShape(outline),
        titleTextStyle: tt.titleLarge,
        contentTextStyle: tt.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppShapes.cardRadius)),
          side: BorderSide(color: outline),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: overlay,
        contentTextStyle: tt.bodyMedium!.copyWith(color: text),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppShapes.button, side: BorderSide(color: outline)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: text2,
        textColor: text,
        titleTextStyle: tt.titleSmall,
        subtitleTextStyle: tt.bodySmall,
        minVerticalPadding: AppSpacing.sm,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: text2,
        collapsedIconColor: text2,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: brand,
        linearTrackColor: high,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 6,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : text2),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? brand : high),
        trackOutlineColor: WidgetStatePropertyAll(outline),
      ),
      iconTheme: IconThemeData(color: text2, size: 24),
    );
  }
}
