import 'package:flutter/material.dart';
import 'package:expense_tracker/core/network/api_client.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';

/// Reusable error card showing contextual icon, cause, and a 44pt+ Retry action.
/// Respects system Reduce Motion preferences.
class AppErrorWidget extends StatefulWidget {
  final Object error;
  final VoidCallback onRetry;
  final String? label;

  const AppErrorWidget({
    super.key,
    required this.error,
    required this.onRetry,
    this.label,
  });

  @override
  State<AppErrorWidget> createState() => _AppErrorWidgetState();
}

class _AppErrorWidgetState extends State<AppErrorWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppTokens.motionNormal,
    );
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final apiError = parseApiError(widget.error);
    final config = _ErrorConfig.from(apiError.type);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final content = Container(
      margin: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: config.borderColor.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: config.iconColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(config.icon, size: 24, color: config.iconColor),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            config.title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            widget.label ?? apiError.message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppTokens.spaceLg),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: widget.onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: config.iconColor,
                minimumSize: const Size(double.infinity, AppTokens.minTapTarget),
                side: BorderSide(color: config.borderColor.withValues(alpha: 0.65)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (reduceMotion) return content;

    return FadeTransition(
      opacity: _fadeAnim,
      child: content,
    );
  }
}

class _ErrorConfig {
  final IconData icon;
  final Color iconColor;
  final Color borderColor;
  final String title;

  const _ErrorConfig({
    required this.icon,
    required this.iconColor,
    required this.borderColor,
    required this.title,
  });

  factory _ErrorConfig.from(ApiErrorType type) {
    switch (type) {
      case ApiErrorType.connection:
        return const _ErrorConfig(
          icon: Icons.wifi_off_rounded,
          iconColor: AppColors.warning,
          borderColor: AppColors.warning,
          title: 'No Connection',
        );
      case ApiErrorType.timeout:
        return const _ErrorConfig(
          icon: Icons.timer_off_rounded,
          iconColor: AppColors.secondary,
          borderColor: AppColors.secondary,
          title: 'Connection Timed Out',
        );
      case ApiErrorType.serverError:
        return const _ErrorConfig(
          icon: Icons.dns_rounded,
          iconColor: AppColors.error,
          borderColor: AppColors.error,
          title: 'Server Error',
        );
      case ApiErrorType.clientError:
        return const _ErrorConfig(
          icon: Icons.block_rounded,
          iconColor: AppColors.warning,
          borderColor: AppColors.warning,
          title: 'Request Failed',
        );
      case ApiErrorType.unauthorized:
        return const _ErrorConfig(
          icon: Icons.lock_clock_outlined,
          iconColor: AppColors.warning,
          borderColor: AppColors.warning,
          title: 'Session Expired',
        );
      case ApiErrorType.unknown:
        return const _ErrorConfig(
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.error,
          borderColor: AppColors.error,
          title: 'Could Not Load Data',
        );
    }
  }
}
