import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';

/// Travel expenses card showing YTD totals, monthly breakdown bar chart,
/// yearly history comparison, and tappable active-month chips.
class TravelExpenseWidget extends ConsumerStatefulWidget {
  const TravelExpenseWidget({super.key});

  @override
  ConsumerState<TravelExpenseWidget> createState() =>
      _TravelExpenseWidgetState();
}

class _TravelExpenseWidgetState extends ConsumerState<TravelExpenseWidget> {
  String _chartTab = 'monthly';

  void _openMonthTransactions(
    BuildContext context,
    TravelAnalyticsModel data,
    TravelMonthBreakdown monthItem,
  ) {
    HapticFeedback.selectionClick();
    final start = DateTime(data.selectedYear, monthItem.month, 1, 0, 0, 0);
    final end =
        DateTime(data.selectedYear, monthItem.month + 1, 0, 23, 59, 59, 999);
    ref.read(transactionProvider.notifier).applyFilters(
          TransactionFilters(
            categoryId: data.categoryId.isNotEmpty ? data.categoryId : null,
            isIgnored: false,
            dateFrom: start,
            dateTo: end,
          ),
          dateLabel: 'Travel · ${monthItem.shortName} ${data.selectedYear}',
        );
    context.go('/transactions');
  }

  @override
  Widget build(BuildContext context) {
    final selectedYear = ref.watch(selectedTravelYearProvider);
    final analyticsAsync = ref.watch(travelAnalyticsProvider(selectedYear));

    return analyticsAsync.when(
      loading: () => const SkeletonBox(
        height: 320,
        borderRadius: AppTokens.radiusLg,
      ),
      error: (e, _) => AppErrorWidget(
        error: e,
        label: 'Could not load travel analytics.',
        onRetry: () => ref.invalidate(travelAnalyticsProvider(selectedYear)),
      ),
      data: (data) => _buildCard(context, data),
    );
  }

  Widget _buildCard(BuildContext context, TravelAnalyticsModel data) {
    final canGoNextYear = data.selectedYear < data.currentYear;
    final switchDuration = AppTokens.durationOf(context, AppTokens.motionNormal);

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
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.luggage_rounded,
                      size: 18,
                      color: AppColors.travel,
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Travel Expenses',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${data.currentYear} Year-to-Date',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),

          // YTD Total + Share
          Text(
            CurrencyFormatter.format(data.thisYearTotal),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          if (data.thisYearSharePercent > 0) ...[
            const SizedBox(height: 2),
            Text(
              '${data.thisYearSharePercent}% of ${data.currentYear} total spend',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFeatures: AppTokens.tabularFigures,
                  ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),

          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceSm,
            children: [
              _MetricPill(
                icon: Icons.receipt_outlined,
                text:
                    '${data.thisYearCount} ${data.thisYearCount == 1 ? 'expense' : 'expenses'}',
              ),
              _MetricPill(
                icon: Icons.calendar_month_outlined,
                text:
                    '${data.thisYearActiveMonths} active ${data.thisYearActiveMonths == 1 ? 'month' : 'months'}',
              ),
              if (data.allTimeTotal > data.thisYearTotal)
                _MetricPill(
                  icon: Icons.history_rounded,
                  text:
                      'All-time ${CurrencyFormatter.compact(data.allTimeTotal)}',
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: AppTokens.spaceMd),

          // Chart Tab Switcher + Year Navigator
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ChartTabPill(
                          label: 'By Month',
                          selected: _chartTab == 'monthly',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _chartTab = 'monthly');
                          },
                        ),
                      ),
                      Expanded(
                        child: _ChartTabPill(
                          label: 'Yearly History',
                          selected: _chartTab == 'yearly',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _chartTab = 'yearly');
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_chartTab == 'monthly') ...[
            const SizedBox(height: AppTokens.spaceMd),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded, size: 20),
                    tooltip: 'Previous travel year',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      ref.read(selectedTravelYearProvider.notifier).state =
                          data.selectedYear - 1;
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '${data.selectedYear}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: canGoNextYear
                          ? AppColors.textPrimary
                          : AppColors.textDisabled,
                    ),
                    tooltip: 'Next travel year',
                    onPressed: canGoNextYear
                        ? () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(selectedTravelYearProvider.notifier)
                                .state = data.selectedYear + 1;
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceLg),

          AnimatedSwitcher(
            duration: switchDuration,
            child: _chartTab == 'monthly'
                ? _buildMonthlyChartSection(context, data)
                : _buildYearlyChartSection(context, data),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyChartSection(
    BuildContext context,
    TravelAnalyticsModel data,
  ) {
    final activeMonths = data.activeMonths;

    if (activeMonths.isEmpty) {
      return Container(
        key: ValueKey('monthly-empty-${data.selectedYear}'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.flight_land_rounded,
              size: 32,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              'No travel expenses in ${data.selectedYear}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Turn on Travel Mode before your next trip to log travel spending automatically.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final peakAmount = data.peakMonth?.totalSpent ?? 0;
    final maxY = (peakAmount > 0 ? peakAmount * 1.2 : 100.0).toDouble();
    final interval = _calculateNiceInterval(maxY);

    return Column(
      key: ValueKey('monthly-${data.selectedYear}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.selectedYear != data.currentYear) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${data.selectedYear} Total Travel',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Text(
                CurrencyFormatter.format(data.selectedYearTotal),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.travel,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],

        SizedBox(
          height: 172,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: interval,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.divider,
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    interval: interval,
                    getTitlesWidget: (val, _) => Text(
                      CurrencyFormatter.compact(val.toInt()),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= data.monthlyBreakdown.length) {
                        return const SizedBox.shrink();
                      }
                      final m = data.monthlyBreakdown[idx];
                      final hasSpend = m.totalSpent > 0;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          m.shortName[0],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                hasSpend ? FontWeight.w700 : FontWeight.w400,
                            color: hasSpend
                                ? AppColors.travel
                                : AppColors.textMuted,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              barGroups: data.monthlyBreakdown.asMap().entries.map((entry) {
                final idx = entry.key;
                final m = entry.value;
                final isPeak =
                    data.peakMonth?.month == m.month && m.totalSpent > 0;

                return BarChartGroupData(
                  x: idx,
                  barRods: [
                    BarChartRodData(
                      toY: m.totalSpent.toDouble(),
                      width: 14,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                      color: m.totalSpent > 0
                          ? (isPeak
                              ? AppColors.travelLight
                              : AppColors.travel)
                          : Colors.transparent,
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.surfaceVariant,
                      ),
                    ),
                  ],
                );
              }).toList(),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.surfaceHighlight,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (groupIndex < 0 ||
                        groupIndex >= data.monthlyBreakdown.length) {
                      return null;
                    }
                    final m = data.monthlyBreakdown[groupIndex];
                    return BarTooltipItem(
                      '${m.monthName} ${data.selectedYear}\n'
                      '${CurrencyFormatter.format(m.totalSpent)}\n'
                      '${m.transactionCount} tx',
                      const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Travel Months in ${data.selectedYear}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
            ),
            Text(
              'Tap to filter',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceSm),
        Wrap(
          spacing: AppTokens.spaceSm,
          runSpacing: AppTokens.spaceSm,
          children: activeMonths.map((m) {
            final isPeak = data.peakMonth?.month == m.month;
            return Semantics(
              button: true,
              label:
                  'Filter ${m.monthName} ${data.selectedYear} travel expenses',
              child: InkWell(
                onTap: () => _openMonthTransactions(context, data, m),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isPeak
                        ? AppColors.travel.withValues(alpha: 0.14)
                        : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(
                      color: isPeak
                          ? AppColors.travel.withValues(alpha: 0.6)
                          : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        m.shortName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isPeak
                              ? AppColors.travel
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        CurrencyFormatter.compact(m.totalSpent),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '(${m.transactionCount})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildYearlyChartSection(
    BuildContext context,
    TravelAnalyticsModel data,
  ) {
    final history = data.yearlyHistory;
    final hasAnySpend = history.any((y) => y.totalSpent > 0);

    if (!hasAnySpend) {
      return Container(
        key: const ValueKey('yearly-empty'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.timeline_rounded,
              size: 32,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              'No yearly travel history yet',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Annual travel totals will appear once travel expenses are logged.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final maxSpent = history.fold<int>(
      0,
      (prev, item) => item.totalSpent > prev ? item.totalSpent : prev,
    );
    final maxY = (maxSpent > 0 ? maxSpent * 1.2 : 100.0).toDouble();
    final interval = _calculateNiceInterval(maxY);

    return Column(
      key: const ValueKey('yearly-chart'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 172,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: interval,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.divider,
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    interval: interval,
                    getTitlesWidget: (val, _) => Text(
                      CurrencyFormatter.compact(val.toInt()),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= history.length) {
                        return const SizedBox.shrink();
                      }
                      final item = history[idx];
                      final isSelected = item.year == data.selectedYear;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${item.year}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? AppColors.travel
                                : AppColors.textSecondary,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              barGroups: history.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final isSelected = item.year == data.selectedYear;
                return BarChartGroupData(
                  x: idx,
                  barRods: [
                    BarChartRodData(
                      toY: item.totalSpent.toDouble(),
                      width: history.length <= 4 ? 30 : 20,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                      color: isSelected
                          ? AppColors.travel
                          : AppColors.secondary.withValues(alpha: 0.75),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.surfaceVariant,
                      ),
                    ),
                  ],
                );
              }).toList(),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.surfaceHighlight,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (groupIndex < 0 || groupIndex >= history.length) {
                      return null;
                    }
                    final y = history[groupIndex];
                    return BarTooltipItem(
                      '${y.year}\n'
                      '${CurrencyFormatter.format(y.totalSpent)}\n'
                      '${y.activeMonths} mo · ${y.transactionCount} tx',
                      const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Annual History',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
            ),
            Text(
              'Tap a year for monthly view',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceSm),
        ...history.reversed.map((y) {
          final isSelected = y.year == data.selectedYear;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(selectedTravelYearProvider.notifier).state = y.year;
                setState(() => _chartTab = 'monthly');
              },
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
                  color: isSelected
                      ? AppColors.travel.withValues(alpha: 0.12)
                      : AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.travel.withValues(alpha: 0.55)
                        : AppColors.border,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${y.year}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTokens.tabularFigures,
                            color: isSelected
                                ? AppColors.travel
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (y.year == data.currentYear) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.travel.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'YTD',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.travel,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          '${y.activeMonths} mo · ${y.transactionCount} tx',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          CurrencyFormatter.format(y.totalSpent),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  static double _calculateNiceInterval(double maxVal) {
    if (maxVal <= 0) return 1.0;
    final targetInterval = maxVal / 4;
    final magnitude =
        math.pow(10, (math.log(targetInterval) / math.ln10).floor()).toDouble();
    final fraction = targetInterval / magnitude;
    final double niceFraction;
    if (fraction <= 1.0) {
      niceFraction = 1.0;
    } else if (fraction <= 2.5) {
      niceFraction = 2.5;
    } else if (fraction <= 5.0) {
      niceFraction = 5.0;
    } else {
      niceFraction = 10.0;
    }
    return niceFraction * magnitude;
  }
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MetricPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.travel),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChartTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: AnimatedContainer(
          duration: AppTokens.durationOf(context, AppTokens.motionFast),
          constraints: const BoxConstraints(minHeight: 38),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.travel : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.onTravel : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
