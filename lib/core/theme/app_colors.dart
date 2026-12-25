import 'package:flutter/material.dart';

/// App-wide color tokens — Refined Obsidian & Emerald Finance (DESIGN.md).
/// All text/background pairs are verified >= 4.5:1 WCAG AA via contrast-check.py.
class AppColors {
  AppColors._();

  // Neutral OLED Obsidian Surfaces (3 clear tiers + tooltip highlight)
  static const Color background = Color(0xFF090B0E);
  static const Color surface = Color(0xFF13171F);
  static const Color surfaceVariant = Color(0xFF1B212C);
  static const Color surfaceHighlight = Color(0xFF242C3A);

  // Kept as semantic aliases to avoid surface proliferation
  static const Color pillBackground = surfaceVariant;
  static const Color cardSurface = surface;

  // Single Deliberate Brand Accent: Emerald Finance
  static const Color primary = Color(0xFF22C55E); // Solid CTA fill (8.28:1 with onPrimary)
  static const Color onPrimary = Color(0xFF05140E); // Ink on solid primary fills
  static const Color primaryLight = Color(0xFF34D399); // High-contrast ink/icons on dark (9.34:1)
  static const Color primaryDark = Color(0xFF15803D);

  // Secondary / Credit Card Cycle Accent (calm steel blue, 7.06:1 on surface)
  static const Color secondary = Color(0xFF60A5FA);
  static const Color onSecondary = Color(0xFF071324);

  // Semantic Status Tokens
  static const Color success = Color(0xFF34D399); // 9.34:1 on surface
  static const Color onSuccess = Color(0xFF05140E);
  static const Color warning = Color(0xFFFBBF24); // 10.75:1 on surface
  static const Color onWarning = Color(0xFF140E02); // 11.50:1 on warning
  static const Color error = Color(0xFFF87171); // 6.49:1 ink/icon on surface
  static const Color errorFill = Color(0xFFB91C1C); // 6.47:1 with white on destructive buttons
  static const Color onError = Color(0xFFFFFFFF);

  // Advisor / Analytics Accent (unified into primary/secondary system — no purple-cyan bloat)
  static const Color advisorAccent = primaryLight;

  // Travel Domain Accent (warm amber, used strictly for Travel Mode & Analytics)
  static const Color travel = Color(0xFFF59E0B); // 8.36:1 on surface
  static const Color onTravel = Color(0xFF140D02); // 8.99:1 on travel fill
  static const Color travelLight = Color(0xFFFCD34D);

  // Text Hierarchy (all readable levels >= 5.53:1 WCAG AA on all 3 surfaces)
  static const Color textPrimary = Color(0xFFF4F7FA); // 16.69:1 on surface
  static const Color textSecondary = Color(0xFF9BA7BA); // 7.38:1 on surface
  static const Color textMuted = Color(0xFF8B98AD); // 6.15:1 on surface, 5.53:1 on surfaceVariant
  static const Color textDisabled = Color(0xFF5B6678); // Strictly for non-interactive disabled controls

  // Borders & Dividers
  static const Color border = Color(0xFF2B3444); // Structural card separation
  static const Color borderStrong = Color(0xFF63758F); // >= 3.44:1 non-text contrast for inputs/controls
  static const Color divider = Color(0xFF222938); // Quiet row separator

  // Category preset colors (readable with contrastTextFor on slices/chips)
  static const List<Color> categoryPresets = [
    Color(0xFFEF6C6C), // Food
    Color(0xFF2DD4BF), // Online Shopping
    Color(0xFF38BDF8), // Online Groceries
    Color(0xFF4ADE80), // Offline Groceries
    Color(0xFFF59E0B), // Travel
    Color(0xFF94A3B8), // Others
    Color(0xFFFB7185),
    Color(0xFFFBBF24),
    Color(0xFF60A5FA),
    Color(0xFFA78BFA),
    Color(0xFFEAB308),
  ];
}
