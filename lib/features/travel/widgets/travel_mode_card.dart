import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/shared/widgets/app_snackbar.dart';

/// Interactive Travel Mode toggle card.
/// When enabled, new expenses route directly to Travel and skip auto-tagging.
class TravelModeCard extends ConsumerWidget {
  const TravelModeCard({super.key});

  Future<void> _handleToggle(
    BuildContext context,
    WidgetRef ref,
    bool nextValue,
  ) async {
    HapticFeedback.mediumImpact();
    final err = await ref
        .read(travelModeProvider.notifier)
        .setTravelMode(enabled: nextValue);

    if (!context.mounted) return;
    if (err != null) {
      AppSnackBar.show(context, err, tone: AppSnackBarTone.error);
      return;
    }

    AppSnackBar.show(
      context,
      nextValue
          ? 'Travel Mode on: new expenses go directly to Travel.'
          : 'Travel Mode off: auto-categorization resumed.',
      tone: nextValue ? AppSnackBarTone.travel : AppSnackBarTone.neutral,
    );
  }

  void _showTripNameSheet(
    BuildContext context,
    WidgetRef ref,
    TravelModeModel mode,
  ) {
    final controller = TextEditingController(text: mode.tripName ?? '');
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusSheet),
        ),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 +
              MediaQuery.of(sheetCtx).viewInsets.bottom +
              MediaQuery.of(sheetCtx).padding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.flight_takeoff_rounded,
                      color: AppColors.travel,
                      size: 20,
                    ),
                    SizedBox(width: AppTokens.spaceSm),
                    Text(
                      'Trip Label (Optional)',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(sheetCtx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Expenses recorded while Travel Mode is active will be tagged with this trip name.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppTokens.spaceLg),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Trip Name',
                hintText: 'e.g. Tokyo Trip, Bali Getaway',
                prefixIcon: Icon(
                  Icons.luggage_rounded,
                  color: AppColors.travel,
                  size: 18,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            Row(
              children: [
                if (mode.tripName != null && mode.tripName!.isNotEmpty) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        Navigator.pop(sheetCtx);
                        await ref
                            .read(travelModeProvider.notifier)
                            .setTravelMode(enabled: true, tripName: '');
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Clear'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () async {
                      final name = controller.text.trim();
                      Navigator.pop(sheetCtx);
                      await ref
                          .read(travelModeProvider.notifier)
                          .setTravelMode(enabled: true, tripName: name);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.travel,
                      foregroundColor: AppColors.onTravel,
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Save Label'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modeAsync = ref.watch(travelModeProvider);
    final animDuration = AppTokens.durationOf(context, AppTokens.motionNormal);

    return modeAsync.when(
      loading: () => const SkeletonBox(
        height: 80,
        borderRadius: AppTokens.radiusLg,
      ),
      error: (err, _) => AppErrorWidget(
        error: err,
        label: 'Could not load Travel Mode status.',
        onRetry: () => ref.read(travelModeProvider.notifier).load(),
      ),
      data: (mode) {
        final isOn = mode.enabled;

        return AnimatedContainer(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            border: Border.all(
              color: isOn
                  ? AppColors.travel.withValues(alpha: 0.7)
                  : AppColors.border,
              width: isOn ? 1.3 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isOn
                          ? AppColors.travel.withValues(alpha: 0.16)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(
                        color: isOn
                            ? AppColors.travel.withValues(alpha: 0.5)
                            : AppColors.border,
                      ),
                    ),
                    child: Icon(
                      isOn
                          ? Icons.flight_takeoff_rounded
                          : Icons.flight_rounded,
                      size: 20,
                      color: isOn ? AppColors.travel : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Travel Mode',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: AppTokens.spaceSm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isOn
                                    ? AppColors.travel.withValues(alpha: 0.16)
                                    : AppColors.surfaceVariant,
                                borderRadius:
                                    BorderRadius.circular(AppTokens.radiusSm),
                                border: Border.all(
                                  color: isOn
                                      ? AppColors.travel.withValues(alpha: 0.7)
                                      : AppColors.border,
                                ),
                              ),
                              child: Text(
                                isOn ? 'ACTIVE' : 'OFF',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isOn
                                      ? AppColors.travel
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isOn
                              ? 'All new expenses → Travel (AI skipped)'
                              : 'Auto-assign new expenses to Travel',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    toggled: isOn,
                    label: 'Toggle Travel Mode',
                    child: Switch.adaptive(
                      value: isOn,
                      activeThumbColor: AppColors.travel,
                      activeTrackColor: AppColors.travel.withValues(alpha: 0.35),
                      inactiveThumbColor: AppColors.textSecondary,
                      inactiveTrackColor: AppColors.surfaceVariant,
                      onChanged: (val) => _handleToggle(context, ref, val),
                    ),
                  ),
                ],
              ),
              AnimatedCrossFade(
                duration: animDuration,
                crossFadeState: isOn
                    ? CrossFadeState.showFirst
                    : CrossFadeState.showSecond,
                firstChild: Padding(
                  padding: const EdgeInsets.only(top: AppTokens.spaceMd),
                  child: Semantics(
                    button: true,
                    label: 'Edit optional trip tag',
                    child: InkWell(
                      onTap: () => _showTripNameSheet(context, ref, mode),
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: AppTokens.minTapTarget,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusMd),
                          border: Border.all(
                            color: AppColors.travel.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.luggage_rounded,
                              size: 16,
                              color: AppColors.travel,
                            ),
                            const SizedBox(width: AppTokens.spaceSm),
                            Expanded(
                              child: Text(
                                mode.tripName != null &&
                                        mode.tripName!.isNotEmpty
                                    ? 'Trip Tag: ${mode.tripName}'
                                    : 'Add optional trip tag (e.g. Tokyo Trip)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: mode.tripName != null
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: mode.tripName != null
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: AppColors.travel,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                secondChild: const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }
}
