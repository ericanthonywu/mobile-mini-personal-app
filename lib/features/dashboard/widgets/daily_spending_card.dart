import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/core/utils/date_formatter.dart';
import 'package:expense_tracker/features/dashboard/models/daily_summary_model.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_summary_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';

/// Card showing today's (WIB) total spending and top transactions.
/// Handles loading (shimmer), error (retry), and empty states explicitly.
class DailySpendingCard extends ConsumerWidget {
  const DailySpendingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dailySummaryProvider);

    return async.when(
      loading: () => _buildSkeleton(),
      error: (err, _) => AppErrorWidget(
        error: err,
        label: "Could not load today's spending.",
        onRetry: () => ref.invalidate(dailySummaryProvider),
      ),
      data: (summary) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: AppColors.border),
        ),
        child: _buildContent(context, summary),
      ),
    );
  }

  Widget _buildSkeleton() {
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(height: 14, width: 130, borderRadius: 6),
          const SizedBox(height: 10),
          const SkeletonBox(height: 28, width: 170, borderRadius: 6),
          const SizedBox(height: 16),
          ...List.generate(
            2,
            (_) => const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: SkeletonBox(height: 40, borderRadius: AppTokens.radiusSm),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, DailySummaryModel summary) {
    final dateParts = summary.date.split('-');
    String dateLabel = 'Today';
    if (dateParts.length == 3) {
      final dt = DateTime.tryParse(summary.date);
      if (dt != null) dateLabel = DateFormatter.date(dt);
    }

    return Padding(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Today's Spending",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              Text(
                CurrencyFormatter.format(summary.realSpent),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFeatures: AppTokens.tabularFigures,
                      color: summary.realSpent > 0
                          ? AppColors.primaryLight
                          : AppColors.textSecondary,
                    ),
              ),
            ],
          ),
          if (summary.topTransactions.isEmpty) ...[
            const SizedBox(height: AppTokens.spaceLg),
            const Divider(color: AppColors.divider, height: 1),
            const SizedBox(height: AppTokens.spaceMd),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: AppColors.success,
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: Text(
                    'No spending recorded today. Tap to browse recent transactions.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: AppTokens.spaceMd),
            const Divider(color: AppColors.divider, height: 1),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              'Top ${summary.topTransactions.length} today',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
            ),
            const SizedBox(height: 10),
            ...summary.topTransactions.asMap().entries.map((entry) {
              return _TopTransactionTile(
                rank: entry.key + 1,
                tx: entry.value,
                isLast: entry.key == summary.topTransactions.length - 1,
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _TopTransactionTile extends StatelessWidget {
  final int rank;
  final TopTransaction tx;
  final bool isLast;

  const _TopTransactionTile({
    required this.rank,
    required this.tx,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final catColor = tx.categoryColorValue ?? AppColors.textMuted;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '$rank.',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
                fontFeatures: AppTokens.tabularFigures,
              ),
            ),
          ),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: catColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.merchant,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  DateFormatter.relativeWithTime(tx.transactionDate),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          Text(
            CurrencyFormatter.format(tx.amount),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
        ],
      ),
    );
  }
}
