import 'package:flutter/material.dart';

/// Shared spacing, radius, motion, and typography tokens derived from DESIGN.md.
/// Dial: ENERGY 1 / RHYTHM 2 / MOTION 1.
class AppTokens {
  AppTokens._();

  // 4/8pt Spacing rhythm
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double spaceXxl = 24;
  static const double spaceSection = 28;

  // Deliberate 3-tier corner radius system
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusSheet = 20;
  static const double radiusPill = 999;

  // iOS minimum touch target (44x44pt)
  static const double minTapTarget = 44;

  // Motion tokens (respecting reduced motion via durationOf)
  static const Duration motionFast = Duration(milliseconds: 160);
  static const Duration motionNormal = Duration(milliseconds: 240);
  static const Duration motionSlow = Duration(milliseconds: 360);

  static Duration durationOf(BuildContext context, Duration base) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
  }

  /// Tabular numeral feature for aligned IDR currency figures and percentages.
  static const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

  /// Returns a WCAG-safe foreground color (dark ink or off-white) for any dynamic
  /// background color (e.g., user-chosen category colors in pie slices or chips).
  static Color contrastTextFor(Color background) {
    return background.computeLuminance() > 0.34
        ? const Color(0xFF090B0E)
        : const Color(0xFFF4F7FA);
  }
}
