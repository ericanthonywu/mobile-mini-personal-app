import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/features/travel/widgets/travel_mode_card.dart';
import 'package:expense_tracker/features/travel/widgets/travel_expense_widget.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/shared/widgets/transaction_card.dart';

/// Full-page Travel Insights view with:
/// - Travel Mode toggle + optional Trip Tag
/// - YTD & All-time summary stats
/// - Monthly & Yearly interactive charts
/// - Detailed month-by-month travel timeline
/// - Top Travel Merchants & recent Travel expenses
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: 'Back',
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Travel Insights',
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
            tooltip: 'Refresh',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(travelModeProvider.notifier).load();
              ref.invalidate(travelAnalyticsProvider(selectedYear));
            },
          ),
          const SizedBox(width: 8),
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            // Live Travel Mode Control
            const TravelModeCard(),
            const SizedBox(height: 16),

            // Interactive Monthly / Yearly Chart Widget
            const TravelExpenseWidget(),
            const SizedBox(height: 20),

            analyticsAsync.when(
              loading: () => const Column(
                children: [
                  AppSkeleton(height: 110, borderRadius: 16),
                  SizedBox(height: 14),
                  AppSkeleton(height: 180, borderRadius: 16),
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
                  // Summary Stat Grid
                  _buildSummaryStatsGrid(data),
                  const SizedBox(height: 20),

                  // Detailed Monthly Breakdown List
                  _buildMonthBreakdownList(context, ref, data),
                  const SizedBox(height: 20),

                  // Top Travel Merchants
                  if (data.topMerchants.isNotEmpty) ...[
                    _buildTopMerchants(data),
                    const SizedBox(height: 20),
                  ],

                  // Recent Travel Transactions
                  if (data.recentTransactions.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Recent Travel Expenses (${data.selectedYear})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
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
                                  ),
                                  dateLabel: 'Travel · ${data.selectedYear}',
                                );
                            context.go('/transactions');
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.travel,
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('View All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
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
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Icons.public_rounded,
            label: 'All-Time Travel',
            value: CurrencyFormatter.compact(data.allTimeTotal),
            sublabel: '${data.yearlyHistory.length} yr tracked',
            color: AppColors.secondary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            icon: Icons.bar_chart_rounded,
            label: 'Avg / Travel Mo',
            value: CurrencyFormatter.compact(data.averagePerActiveMonth),
            sublabel: '${data.activeMonthsCount} active in ${data.selectedYear}',
            color: AppColors.primaryLight,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            icon: Icons.local_fire_department_rounded,
            label: 'Peak Month',
            value: data.peakMonth != null ? data.peakMonth!.shortName : '—',
            sublabel: data.peakMonth != null
                ? CurrencyFormatter.compact(data.peakMonth!.totalSpent)
                : 'No trips',
            color: AppColors.travel,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthBreakdownList(
    BuildContext context,
    WidgetRef ref,
    TravelAnalyticsModel data,
  ) {
    final activeMonths = data.activeMonths;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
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
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '${activeMonths.length} active mo',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (activeMonths.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No travel expenses recorded in any month for this year.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            )
          else
            ...activeMonths.map((m) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => _openFilteredMonth(context, ref, data, m),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.travel.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  m.shortName,
                                  style: const TextStyle(
                                    fontSize: 11,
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
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${m.transactionCount} ${m.transactionCount == 1 ? 'transaction' : 'transactions'}',
                                    style: const TextStyle(
                                      fontSize: 11,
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
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '${m.percentage}%',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.travel,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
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
              );
            }),
        ],
      ),
    );
  }

  Widget _buildTopMerchants(TravelAnalyticsModel data) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_rounded,
                  size: 18, color: AppColors.travel),
              const SizedBox(width: 8),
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
          const SizedBox(height: 14),
          ...data.topMerchants.asMap().entries.map((entry) {
            final idx = entry.key;
            final m = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Text(
                    '#${idx + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDisabled,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.merchant,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${m.count} ${m.count == 1 ? 'transaction' : 'transactions'}',
                          style: const TextStyle(
                            fontSize: 11,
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              color: AppColors.textDisabled,
            ),
          ),
        ],
      ),
    );
  }
}
