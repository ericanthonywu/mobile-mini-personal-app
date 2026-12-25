import 'package:flutter/material.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';

/// Clean App Logo widget following DESIGN.md (ENERGY 1 / Obsidian & Emerald).
/// Uses solid surface framing and crisp typography without ambient neon glows
/// or rainbow/purple gradient text shaders.
class AppLogo extends StatelessWidget {
  final double size;
  final bool showGlow;
  final bool showTitle;
  final String? subtitle;
  final String? heroTag;

  const AppLogo({
    super.key,
    this.size = 80,
    this.showGlow = false,
    this.showTitle = false,
    this.subtitle,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    Widget logoIcon = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular((size * 0.24).clamp(12.0, 22.0)),
        border: Border.all(
          color: AppColors.borderStrong,
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/app_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: "Eric's Expense Tracker logo",
        errorBuilder: (context, error, stackTrace) => _buildFallbackIcon(size),
      ),
    );

    if (heroTag != null) {
      logoIcon = Hero(tag: heroTag!, child: logoIcon);
    }

    if (!showTitle) {
      return logoIcon;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        logoIcon,
        const SizedBox(height: AppTokens.spaceLg),
        Text(
          "Eric's Expense Tracker",
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: (size * 0.24).clamp(18.0, 22.0),
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppTokens.spaceXs),
          Text(
            subtitle!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFallbackIcon(double size) {
    return Container(
      color: AppColors.surfaceVariant,
      child: Center(
        child: Icon(
          Icons.account_balance_wallet_rounded,
          size: size * 0.48,
          color: AppColors.primaryLight,
        ),
      ),
    );
  }
}
