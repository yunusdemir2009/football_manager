import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// Tipografi olcegi (sp). Ek paket yok: sistem fontu (Roboto) + tabular rakamlar.
/// Inter istenirse assets'e eklenip [fontFamily] degistirilir.
class AppTypography {
  AppTypography._();

  static const String? fontFamily = null;
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle _s(double size, FontWeight w, {double? ls, double h = 1.3}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: w,
        letterSpacing: ls,
        height: h,
        fontFeatures: tabular,
      );

  static TextTheme textTheme(Color primary, Color secondary) {
    TextStyle c(TextStyle s, [Color? col]) => s.copyWith(color: col ?? primary);
    return TextTheme(
      displayLarge: c(_s(34, FontWeight.w700, ls: -0.5, h: 1.15)),
      displayMedium: c(_s(30, FontWeight.w700, h: 1.15)),
      displaySmall: c(_s(26, FontWeight.w700, h: 1.2)),
      headlineMedium: c(_s(22, FontWeight.w600, h: 1.25)),
      headlineSmall: c(_s(20, FontWeight.w600, h: 1.25)),
      titleLarge: c(_s(17, FontWeight.w600)),
      titleMedium: c(_s(15, FontWeight.w600)),
      titleSmall: c(_s(14, FontWeight.w600)),
      bodyLarge: c(_s(15, FontWeight.w400, h: 1.45)),
      bodyMedium: c(_s(14, FontWeight.w400, h: 1.45), secondary),
      bodySmall: c(_s(12, FontWeight.w400, h: 1.4), secondary),
      labelLarge: c(_s(14, FontWeight.w600)),
      labelMedium: c(_s(12, FontWeight.w600, ls: 0.5), secondary),
      labelSmall: c(_s(11, FontWeight.w600, ls: 0.6), secondary),
    );
  }

  /// Buyuk harfli kucuk etiket (SIRADAKI MAC, BUTCE...). Turkce i/İ icin [upper] kullan.
  static String upper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
}
