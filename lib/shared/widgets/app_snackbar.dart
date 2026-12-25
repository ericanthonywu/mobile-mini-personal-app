import 'package:flutter/material.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';

enum AppSnackBarTone { neutral, success, warning, error, travel }

/// High-contrast floating snackbar helper (WCAG AA >= 14:1 text contrast).
/// Uses dark obsidian surface with semantic icon + border rather than low-contrast
/// light text over bright green/amber/red fills.
class AppSnackBar {
  AppSnackBar._();

  static void show(
    BuildContext context,
    String message, {
    AppSnackBarTone tone = AppSnackBarTone.neutral,
    Duration duration = const Duration(seconds: 3),
  }) {
    final (accent, icon) = switch (tone) {
      AppSnackBarTone.success => (AppColors.success, Icons.check_circle_rounded),
      AppSnackBarTone.warning => (AppColors.warning, Icons.warning_amber_rounded),
      AppSnackBarTone.error => (AppColors.error, Icons.error_outline_rounded),
      AppSnackBarTone.travel => (AppColors.travel, Icons.flight_takeoff_rounded),
      AppSnackBarTone.neutral => (AppColors.primaryLight, Icons.info_outline_rounded),
    };

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          backgroundColor: AppColors.surfaceHighlight,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            side: BorderSide(color: accent.withValues(alpha: 0.65), width: 1),
          ),
          content: Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
