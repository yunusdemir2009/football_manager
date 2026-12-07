import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppShapes {
  AppShapes._();

  static const double cardRadius = 16;
  static const double buttonRadius = 14;
  static const double pillRadius = 999;
  static const double buttonHeight = 48;
  static const double navHeight = 64;
  static const double minTouch = 48;

  static BorderRadius get card => BorderRadius.circular(cardRadius);
  static BorderRadius get button => BorderRadius.circular(buttonRadius);
  static BorderRadius get pill => BorderRadius.circular(pillRadius);

  static RoundedRectangleBorder cardShape([Color border = AppColors.outline]) =>
      RoundedRectangleBorder(borderRadius: card, side: BorderSide(color: border));
}
