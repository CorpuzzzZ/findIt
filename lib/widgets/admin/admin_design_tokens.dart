import 'package:flutter/material.dart';

/// Design and motion tokens for the redesigned FindIt Admin interface.
/// Anchored to FindIt primary blue (#1864AB) with motion curves and durations
/// derived from the installed design-engineering and animation skills.
class AdminTokens {
  AdminTokens._();

  // Brand & Surface Colors
  static const Color primary = Color(0xFF1864AB);
  static const Color primaryDeep = Color(0xFF0F4C81);
  static const Color primaryTint = Color(0xFFEBF4FF);
  static const Color canvas = Color(0xFFF6F8FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F5F9);
  static const Color border = Color(0xFFE2E8F0);

  // Typography Colors
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);

  // Semantic Status Colors
  static const Color warning = Color(0xFFD97706);
  static const Color warningTint = Color(0xFFFEF3C7);
  static const Color teal = Color(0xFF0D9488);
  static const Color tealTint = Color(0xFFCCFBF1);
  static const Color success = Color(0xFF16A34A);
  static const Color successTint = Color(0xFFDCFCE7);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerTint = Color(0xFFFEE2E2);
  static const Color purple = Color(0xFF6D28D9);
  static const Color purpleTint = Color(0xFFEDE9FE);
}

/// Motion curves and durations following Emil Kowalski's animation philosophy:
/// - Strong ease-out (0.23, 1, 0.32, 1) for entrances, exits, and button feedback
/// - Strong ease-in-out (0.77, 0, 0.175, 1) for on-screen movement / steppers
/// - UI animations under 300ms; celebrations up to 420ms
class AdminMotion {
  AdminMotion._();

  static const Curve easeOut = Cubic(0.23, 1.0, 0.32, 1.0);
  static const Curve easeInOut = Cubic(0.77, 0.0, 0.175, 1.0);

  static const Duration pressDuration = Duration(milliseconds: 130);
  static const Duration uiDuration = Duration(milliseconds: 220);
  static const Duration ringDuration = Duration(milliseconds: 280);
  static const Duration celebrationDuration = Duration(milliseconds: 420);

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }
}
