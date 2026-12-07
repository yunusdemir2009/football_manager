import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/theme/app_colors.dart';
import 'package:football_manager/core/theme/app_theme.dart';
import 'package:football_manager/core/theme/app_typography.dart';

double _lum(Color c) => c.computeLuminance();
double contrast(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  return (l1 > l2 ? l1 + 0.05 : l2 + 0.05) / (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
}

void main() {
  test('koyu tema rolleri', () {
    final t = AppTheme.dark;
    expect(t.useMaterial3, isTrue);
    expect(t.scaffoldBackgroundColor, AppColors.bg);
    expect(t.colorScheme.primary, AppColors.brand);
    expect(t.cardTheme.elevation, 0);
    expect(t.textTheme.displayLarge!.fontSize, 34);
    expect(t.textTheme.labelSmall!.fontSize, greaterThanOrEqualTo(11));
  });

  test('tum metin boyutlari en az 11 sp', () {
    final tt = AppTheme.dark.textTheme;
    for (final s in [tt.bodySmall, tt.labelSmall, tt.labelMedium, tt.bodyMedium, tt.titleLarge]) {
      expect(s!.fontSize, greaterThanOrEqualTo(11));
    }
  });

  test('okunur metin kontrasti (kucuk metin 4.5:1)', () {
    for (final bg in [AppColors.bg, AppColors.surface, AppColors.surfaceHigh]) {
      expect(contrast(AppColors.textPrimary, bg), greaterThan(4.5));
      expect(contrast(AppColors.textSecondary, bg), greaterThan(4.5));
    }
    expect(contrast(AppColors.onBrand, AppColors.brand), greaterThan(4.5));
  });

  test('rakamlar tabular', () {
    expect(AppTheme.dark.textTheme.titleLarge!.fontFeatures, AppTypography.tabular);
  });
}
