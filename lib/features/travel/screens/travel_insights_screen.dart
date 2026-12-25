import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/features/travel/widgets/travel_mode_card.dart';
import 'package:expense_tracker/features/travel/widgets/travel_expense_widget.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/shared/widgets/transaction_card.dart';

class TravelInsightsScreen extends ConsumerWidget {
  const TravelInsightsScreen({super.key});

  void _openFilteredMonth(
    BuildContext context,
    WidgetRef ref,
    TravelAnalyticsModel data,
    TravelMonthBreakdown m,
  ) {
    HapticFeedback.selectionClick();
    final start = DateTime(data.selectedYear, m.month, 1, 0, 0, 0);
    final end = DateTime(data.selectedYear, m.month + 1, 0, 23, 59, 59, 999);
    ref.read(transactionProvider.notifier).applyFilters(
          TransactionFilters(
            categoryId: data.categoryId.isNotEmpty ? data.categoryId : null,
            isIgnored: false,
            dateFrom: start,
            dateTo: end,
            dateBasis: 'budget',
          ),
          dateLabel: 'Travel · ${m.shortName} ${data.selectedYear}',
        );
    context.go('/transactions');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedYear = ref.watch(selectedTravelYearProvider);
    final analyticsAsync = ref.watch(travelAnalyticsProvider(selectedYear));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Travel',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Annual History & Monthly Breakdown',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh travel data',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(travelModeProvider.notifier).load();
              ref.invalidate(travelAnalyticsProvider(selectedYear));
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.travel,
        backgroundColor: AppColors.surface,
        onRefresh: () async {
          await ref.read(travelModeProvider.notifier).load();
          ref.invalidate(travelAnalyticsProvider(selectedYear));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            32 + MediaQuery.of(context).padding.bottom,
          ),
          children: [
            const TravelModeCard(),
            const SizedBox(height: AppTokens.spaceLg),
            const TravelExpenseWidget(),
            const SizedBox(height: AppTokens.spaceXl),
            analyticsAsync.when(
              loading: () => const Column(
                children: [
                  AppSkeleton(height: 112, borderRadius: AppTokens.radiusLg),
                  SizedBox(height: AppTokens.spaceMd),
                  AppSkeleton(height: 180, borderRadius: AppTokens.radiusLg),
                ],
              ),
              error: (err, _) => AppErrorWidget(
                error: err,
                onRetry: () =>
                    ref.invalidate(travelAnalyticsProvider(selectedYear)),
              ),
              data: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryStatsGrid(data),
                  const SizedBox(height: AppTokens.spaceXl),
                  _buildMonthBreakdownList(context, ref, data),
                  const SizedBox(height: AppTokens.spaceXl),
                  if (data.topMerchants.isNotEmpty) ...[
                    _buildTopMerchants(data),
                    const SizedBox(height: AppTokens.spaceXl),
                  ],
                  if (data.recentTransactions.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Recent Travel (${data.selectedYear})',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            final start = DateTime(data.selectedYear, 1, 1);
                            final end =
                                DateTime(data.selectedYear, 12, 31, 23, 59, 59);
                            ref
                                .read(transactionProvider.notifier)
                                .applyFilters(
                                  TransactionFilters(
                                    categoryId: data.categoryId.isNotEmpty
                                        ? data.categoryId
                                        : null,
                                    isIgnored: false,
                                    dateFrom: start,
                                    dateTo: end,
                                    dateBasis: 'budget',
                                  ),
                                  dateLabel: 'Travel · ${data.selectedYear}',
                                );
                            context.go('/transactions');
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.travel,
                          ),
                          child: const Text('All Travel'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    ...data.recentTransactions.map(
                      (tx) => TransactionCard(
                        transaction: tx,
                        showNotes: true,
                        onIgnoreToggle: null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryStatsGrid(TravelAnalyticsModel data) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatCard(
              icon: Icons.public_rounded,
              label: 'All-Time',
              value: CurrencyFormatter.compact(data.allTimeTotal),
              sublabel: '${data.yearlyHistory.length} yr tracked',
              color: AppColors.secondary,
            ),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          Expanded(
            child: _StatCard(
              icon: Icons.bar_chart_rounded,
              label: 'Avg / Month',
              value: CurrencyFormatter.compact(data.averagePerActiveMonth),
              sublabel: '${data.activeMonthsCount} mo in ${data.selectedYear}',
              color: AppColors.primaryLight,
            ),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          Expanded(
            child: _StatCard(
              icon: Icons.local_fire_department_rounded,
              label: 'Peak Month',
              value: data.peakMonth != null ? data.peakMonth!.shortName : '-',
              sublabel: data.peakMonth != null
                  ? CurrencyFormatter.compact(data.peakMonth!.totalSpent)
                  : 'No trips',
              color: AppColors.travel,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthBreakdownList(
    BuildContext context,
    WidgetRef ref,
    TravelAnalyticsModel data,
  ) {
    final activeMonths = data.activeMonths;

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Monthly Breakdown (${data.selectedYear})',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                '${activeMonths.length} active mo',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          if (activeMonths.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No travel expenses recorded for ${data.selectedYear}.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...activeMonths.map((m) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: InkWell(
                  onTap: () => _openFilteredMonth(context, ref, data, m),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.travel.withValues(alpha: 0.16),
                                    borderRadius:
                                        BorderRadius.circular(AppTokens.radiusSm),
                                  ),
                                  child: Text(
                                    m.shortName,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.travel,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.monthName,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${m.transactionCount} ${m.transactionCount == 1 ? 'transaction' : 'transactions'}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  CurrencyFormatter.format(m.totalSpent),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                                Text(
                                  '${m.percentage}%',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.travel,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (m.percentage / 100).clamp(0.0, 1.0),
                            minHeight: 5,
                            backgroundColor: AppColors.surfaceVariant,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.travel,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildTopMerchants(TravelAnalyticsModel data) {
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
          Row(
            children: [
              const Icon(
                Icons.storefront_rounded,
                size: 18,
                color: AppColors.travel,
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Text(
                'Top Travel Merchants (${data.selectedYear})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          ...data.topMerchants.asMap().entries.map((entry) {
            final idx = entry.key;
            final m = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '#${idx + 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.merchant,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${m.count} ${m.count == 1 ? 'transaction' : 'transactions'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(m.totalSpent),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String sublabel;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.sublabel,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
