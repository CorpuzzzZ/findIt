import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Specified Palette
  static const Color primaryBlue = Color(0xFF1864AB);
  static const Color darkBlue = Color(0xFF114B83);
  static const Color lightSurface = Color(0xFFEAF3FC);
  static const Color pageBackground = Color(0xFFFAFBFD);
  static const Color headingText = Color(0xFF202A35);
  static const Color inactiveGrey = Color(0xFF667281);
  static const Color success = Color(0xFF2B8A3E);
  static const Color warning = Color(0xFFF2B84B);
  static const Color danger = Color(0xFFE03131);

  // Convenient Aliases
  static const Color primary = primaryBlue;
  static const Color primaryDark = darkBlue;
  static const Color primarySurface = lightSurface;
  static const Color background = pageBackground;
  static const Color textHeading = headingText;
  static const Color textSecondary = inactiveGrey;
  static const Color surfaceWhite = white;
  static const Color borderLight = cardBorder;
  static const Color surfaceVariant = chipBackground;

  // Neutral & Functional Palette
  static const Color white = Colors.white;
  static const Color cardBorder = Color(0xFFE5EDF5);
  static const Color subtleText = Color(0xFF8A97A6);
  static const Color inputBorder = Color(0xFFD0DCE7);
  static const Color inputBackground = Color(0xFFFFFFFF);
  static const Color chipBackground = Color(0xFFF0F4F8);
  static const Color divider = Color(0xFFEAEFF5);
  static const Color shadow = Color(0x0D000000);
}
