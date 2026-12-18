import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';

/// Dashboard widget displaying:
/// - Total Travel expenses THIS YEAR (YTD)
/// - Interactive Monthly Breakdown bar chart (showing which months had travel expenses)
/// - Interactive Yearly History bar chart (multi-year comparison)
/// - Tappable active-month chips that jump straight into filtered Travel transactions
class TravelExpenseWidget extends ConsumerStatefulWidget {
  const TravelExpenseWidget({super.key});

  @override
  ConsumerState<TravelExpenseWidget> createState() =>
      _TravelExpenseWidgetState();
}

class _TravelExpenseWidgetState extends ConsumerState<TravelExpenseWidget> {
  /// 'monthly' | 'yearly'
  String _chartTab = 'monthly';

  void _openMonthTransactions(
    BuildContext context,
    TravelAnalyticsModel data,
    TravelMonthBreakdown monthItem,
  ) {
    HapticFeedback.selectionClick();
    final start = DateTime(data.selectedYear, monthItem.month, 1, 0, 0, 0);
    final end = DateTime(data.selectedYear, monthItem.month + 1, 0, 23, 59, 59, 999);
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
      loading: () => const SkeletonBox(height: 330, borderRadius: 20),
      error: (e, _) => AppErrorWidget(
        error: e,
        onRetry: () => ref.invalidate(travelAnalyticsProvider(selectedYear)),
      ),
      data: (data) => _buildCard(context, data),
    );
  }

  Widget _buildCard(BuildContext context, TravelAnalyticsModel data) {
    final canGoNextYear = data.selectedYear < data.currentYear;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.travel.withValues(alpha: 0.35),
        ),
        gradient: LinearGradient(
          colors: [
            AppColors.surface,
            AppColors.travel.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.travel.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.luggage_rounded,
                      size: 16,
                      color: AppColors.travel,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Travel Expenses',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${data.currentYear} Year-to-Date',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  context.push('/travel');
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                label: const Text('Details'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.travel,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── THIS YEAR Hero Total ──────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.travel.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'THIS YEAR (${data.currentYear})',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: AppColors.travel,
                            ),
                          ),
                        ),
                        if (data.thisYearSharePercent > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${data.thisYearSharePercent}% of annual spend',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      CurrencyFormatter.format(data.thisYearTotal),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.6,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Compact Metric Pills ──────────────────────────────────────────
          Wrap(
            spacing: 8,
            runSpacing: 6,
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
                  text: 'All-time: ${CurrencyFormatter.compact(data.allTimeTotal)}',
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 14),

          // ── Chart Tab Switcher + Year Selector ────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ChartTabPill(
                      label: 'By Month',
                      selected: _chartTab == 'monthly',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _chartTab = 'monthly');
                      },
                    ),
                    _ChartTabPill(
                      label: 'Yearly History',
                      selected: _chartTab == 'yearly',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _chartTab = 'yearly');
                      },
                    ),
                  ],
                ),
              ),

              if (_chartTab == 'monthly')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.border.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          ref.read(selectedTravelYearProvider.notifier).state =
                              data.selectedYear - 1;
                        },
                      ),
                      Text(
                        '${data.selectedYear}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: canGoNextYear
                              ? AppColors.textPrimary
                              : AppColors.textDisabled,
                        ),
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        padding: EdgeInsets.zero,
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
          ),
          const SizedBox(height: 16),

          // ── Chart Body ────────────────────────────────────────────────────
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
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
          color: AppColors.surfaceVariant.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.flight_land_rounded,
              size: 32,
              color: AppColors.textDisabled,
            ),
            const SizedBox(height: 8),
            Text(
              'No travel expenses in ${data.selectedYear}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Enable Travel Mode above before your next trip to log all travel spending automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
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
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                CurrencyFormatter.format(data.selectedYearTotal),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.travel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // 12-Month Bar Chart
        SizedBox(
          height: 165,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: interval,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.border,
                  strokeWidth: 0.5,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    interval: interval,
                    getTitlesWidget: (val, _) => Text(
                      CurrencyFormatter.compact(val.toInt()),
                      style: const TextStyle(
                        fontSize: 9,
                        color: AppColors.textDisabled,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= data.monthlyBreakdown.length) {
                        return const SizedBox.shrink();
                      }
                      final m = data.monthlyBreakdown[idx];
                      final hasSpend = m.totalSpent > 0;
                      return Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          m.shortName,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight:
                                hasSpend ? FontWeight.w700 : FontWeight.w400,
                            color: hasSpend
                                ? AppColors.travel
                                : AppColors.textDisabled,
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
                final isPeak = data.peakMonth?.month == m.month && m.totalSpent > 0;

                return BarChartGroupData(
                  x: idx,
                  barRods: [
                    BarChartRodData(
                      toY: m.totalSpent.toDouble(),
                      width: 14,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                      gradient: m.totalSpent > 0
                          ? LinearGradient(
                              colors: isPeak
                                  ? [AppColors.travel, const Color(0xFFFFD166)]
                                  : [
                                      AppColors.travel.withValues(alpha: 0.75),
                                      AppColors.travelLight,
                                    ],
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                            )
                          : null,
                      color: m.totalSpent > 0 ? null : Colors.transparent,
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.surfaceVariant.withValues(alpha: 0.7),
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
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // ── Active Travel Months Breakdown Chips ──────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Travel Months in ${data.selectedYear}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const Text(
              'Tap to view expenses',
              style: TextStyle(fontSize: 10, color: AppColors.textDisabled),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: activeMonths.map((m) {
            final isPeak = data.peakMonth?.month == m.month;
            return InkWell(
              onTap: () => _openMonthTransactions(context, data, m),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isPeak
                      ? AppColors.travel.withValues(alpha: 0.16)
                      : AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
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
                        fontSize: 11.5,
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
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '(${m.transactionCount})',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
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
          color: AppColors.surfaceVariant.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: const Column(
          children: [
            Icon(Icons.timeline_rounded, size: 32, color: AppColors.textDisabled),
            SizedBox(height: 8),
            Text(
              'No yearly travel history yet',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Your annual travel spending history will appear here once recorded.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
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
          height: 165,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: interval,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.border,
                  strokeWidth: 0.5,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    interval: interval,
                    getTitlesWidget: (val, _) => Text(
                      CurrencyFormatter.compact(val.toInt()),
                      style: const TextStyle(
                        fontSize: 9,
                        color: AppColors.textDisabled,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= history.length) {
                        return const SizedBox.shrink();
                      }
                      final item = history[idx];
                      final isSelected = item.year == data.selectedYear;
                      return Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          '${item.year}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isSelected
                                ? AppColors.travel
                                : AppColors.textSecondary,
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
                      width: history.length <= 4 ? 32 : 20,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                      color: isSelected
                          ? AppColors.travel
                          : AppColors.primary.withValues(alpha: 0.7),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.surfaceVariant.withValues(alpha: 0.7),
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
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Yearly History Rows (tappable to drill into that year's monthly chart)
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Annual History',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              'Tap a year for monthly view',
              style: TextStyle(fontSize: 10, color: AppColors.textDisabled),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...history.reversed.map((y) {
          final isSelected = y.year == data.selectedYear;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(selectedTravelYearProvider.notifier).state = y.year;
                setState(() => _chartTab = 'monthly');
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.travel.withValues(alpha: 0.12)
                      : AppColors.surfaceVariant.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.travel.withValues(alpha: 0.5)
                        : AppColors.border.withValues(alpha: 0.6),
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
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? AppColors.travel
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (y.year == data.currentYear) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.travel.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'YTD',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.travel,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          '${y.activeMonths} mo · ${y.transactionCount} tx',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          CurrencyFormatter.format(y.totalSpent),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: AppColors.textDisabled,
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
    final magnitude = math
        .pow(10, (math.log(targetInterval) / math.ln10).floor())
        .toDouble();
    final fraction = targetInterval / magnitude;

    double niceFraction;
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.travel),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.travel : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.black : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
