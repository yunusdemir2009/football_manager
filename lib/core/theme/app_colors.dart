import 'package:flutter/material.dart';

/// Pitch Console renk rolleri. Ekran dosyalarinda Color(0xFF...) kullanma; buradan al.
class AppColors {
  AppColors._();

  static const Color bg = Color(0xFF0B0F14);
  static const Color surface = Color(0xFF121821);
  static const Color surfaceHigh = Color(0xFF1A222D);
  static const Color surfaceOverlay = Color(0xFF202A36);
  static const Color outline = Color(0xFF2A3441);
  static const Color outlineStrong = Color(0xFF3B4756);

  static const Color textPrimary = Color(0xFFF2F5F8);
  static const Color textSecondary = Color(0xFF9AA7B4);
  static const Color textTertiary = Color(0xFF6B7784);

  static const Color brand = Color(0xFF00C853);
  static const Color brandContainer = Color(0xFF0E3B24);
  static const Color onBrand = Color(0xFF04140C);

  static const Color accent = Color(0xFF3D8BFF);
  static const Color accentContainer = Color(0xFF10263F);

  static const Color warning = Color(0xFFFFB300);
  static const Color warningContainer = Color(0xFF3A2E08);

  static const Color danger = Color(0xFFFF5252);
  static const Color dangerContainer = Color(0xFF3A1518);

  static const Color success = Color(0xFF00E676);
  static const Color successContainer = Color(0xFF0E3B24);

  // Acik tema (yalnizca Ayarlar'dan secilirse); ayni roller, ayni vurgu.
  static const Color lightBg = Color(0xFFF4F6F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEAEEF2);
  static const Color lightOutline = Color(0xFFD3DAE1);
  static const Color lightTextPrimary = Color(0xFF0B0F14);
  static const Color lightTextSecondary = Color(0xFF4A5663);
  static const Color lightBrand = Color(0xFF00873A);
}
