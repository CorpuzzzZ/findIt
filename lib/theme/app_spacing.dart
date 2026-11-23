import 'package:flutter/material.dart';

class AppSpacing {
  AppSpacing._();

  // 8pt grid base units
  static const double xs = 4.0;   // 0.5x
  static const double sm = 8.0;   // 1x (8pt base)
  static const double md = 16.0;  // 2x
  static const double lg = 24.0;  // 3x
  static const double xl = 32.0;  // 4x
  static const double xxl = 40.0; // 5x
  static const double xxxl = 48.0;// 6x

  // Corner radius (12px rounded cards)
  static const double radiusXs = 4.0;
  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 24.0;

  static const double cardRadius = 12.0;
  static const double buttonRadius = 12.0;
  static const double inputRadius = 12.0;
  static const double chipRadius = 20.0;
  static const double tileRadius = 16.0;

  // Insets
  static const EdgeInsets pagePadding = EdgeInsets.symmetric(horizontal: md, vertical: sm);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets dialogPadding = EdgeInsets.all(lg);
}
