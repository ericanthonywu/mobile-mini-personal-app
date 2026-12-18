import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';

/// Interactive Travel Mode toggle card.
/// When enabled, all new expenses (email & manual) are routed directly
/// into the Travel category and bypass AI auto-categorization.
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.error),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextValue
              ? 'Travel Mode ON — new expenses go directly to Travel'
              : 'Travel Mode OFF — AI auto-categorization resumed',
        ),
        backgroundColor:
            nextValue ? AppColors.travel : AppColors.surfaceHighlight,
        behavior: SnackBarBehavior.floating,
      ),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.of(sheetCtx).viewInsets.bottom,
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
                    Icon(Icons.flight_takeoff_rounded,
                        color: AppColors.travel, size: 20),
                    SizedBox(width: 8),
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
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(sheetCtx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'New expenses while Travel Mode is active will be tagged with this trip name in their notes.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Trip Name',
                hintText: 'e.g. Tokyo Trip, Bali Getaway',
                prefixIcon: Icon(Icons.luggage_rounded,
                    color: AppColors.travel, size: 18),
              ),
            ),
            const SizedBox(height: 14),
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
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Save Label',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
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

    return modeAsync.when(
      loading: () => const SkeletonBox(height: 76, borderRadius: 18),
      error: (_, __) => const SizedBox.shrink(),
      data: (mode) {
        final isOn = mode.enabled;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isOn
                  ? AppColors.travel.withValues(alpha: 0.65)
                  : AppColors.border,
              width: isOn ? 1.3 : 1.0,
            ),
            gradient: isOn
                ? LinearGradient(
                    colors: [
                      AppColors.travel.withValues(alpha: 0.16),
                      AppColors.surface,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            boxShadow: isOn
                ? [
                    BoxShadow(
                      color: AppColors.travel.withValues(alpha: 0.14),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isOn
                          ? AppColors.travel.withValues(alpha: 0.22)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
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
                      color:
                          isOn ? AppColors.travel : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Travel Mode',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isOn
                                    ? AppColors.travel.withValues(alpha: 0.2)
                                    : AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isOn
                                      ? AppColors.travel
                                      : AppColors.border,
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                isOn ? 'ACTIVE' : 'OFF',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: isOn
                                      ? AppColors.travel
                                      : AppColors.textDisabled,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isOn
                              ? 'All new expenses → Travel (AI skipped)'
                              : 'Auto-assign all new expenses to Travel',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: isOn,
                    activeThumbColor: AppColors.travel,
                    activeTrackColor:
                        AppColors.travel.withValues(alpha: 0.35),
                    inactiveThumbColor: AppColors.textSecondary,
                    inactiveTrackColor: AppColors.surfaceVariant,
                    onChanged: (val) => _handleToggle(context, ref, val),
                  ),
                ],
              ),

              // Trip label bar when Travel Mode is ON
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 250),
                crossFadeState: isOn
                    ? CrossFadeState.showFirst
                    : CrossFadeState.showSecond,
                firstChild: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _showTripNameSheet(context, ref, mode),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant
                                  .withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    AppColors.travel.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.luggage_rounded,
                                  size: 14,
                                  color: AppColors.travel,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    mode.tripName != null &&
                                            mode.tripName!.isNotEmpty
                                        ? 'Trip Tag: ${mode.tripName}'
                                        : 'Add optional trip tag (e.g. Tokyo Trip)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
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
                                  size: 13,
                                  color: AppColors.travel,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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
