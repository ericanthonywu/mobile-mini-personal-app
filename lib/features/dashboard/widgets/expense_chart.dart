import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/core/utils/date_formatter.dart';
import 'package:expense_tracker/features/budget/models/budget_model.dart';

/// Cumulative spending curve compared against the active period's budget limit.
class ExpenseChart extends StatefulWidget {
  final BudgetChartModel chart;

  const ExpenseChart({super.key, required this.chart});

  @override
  State<ExpenseChart> createState() => _ExpenseChartState();
}

class _ExpenseChartState extends State<ExpenseChart>
    with TickerProviderStateMixin {
  int _selectedPeriodIndex = 0;

  ChartPeriod get _currentPeriod {
    if (_selectedPeriodIndex == 0) return widget.chart.weekly;
    if (_selectedPeriodIndex == 1) return widget.chart.monthly;
    return widget.chart.creditCard ?? widget.chart.monthly;
  }

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;
  late final AnimationController _totalLineController;
  late final Animation<double> _totalLineAnimation;
  bool _showTotal = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: AppTokens.motionNormal,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();

    _totalLineController = AnimationController(
      vsync: this,
      duration: AppTokens.motionNormal,
    );
    _totalLineAnimation = CurvedAnimation(
      parent: _totalLineController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _totalLineController.dispose();
    super.dispose();
  }

  void _switchPeriod(int index) {
    if (_selectedPeriodIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedPeriodIndex = index);
    if (!MediaQuery.disableAnimationsOf(context)) {
      _fadeController
        ..reset()
        ..forward();
    }
  }

  void _toggleTotal() {
    HapticFeedback.selectionClick();
    setState(() => _showTotal = !_showTotal);
    if (MediaQuery.disableAnimationsOf(context)) {
      _totalLineController.value = _showTotal ? 1.0 : 0.0;
    } else if (_showTotal) {
      _totalLineController.forward();
    } else {
      _totalLineController.reverse();
    }
  }

  double _calculateNiceInterval(double maxVal) {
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

  @override
  Widget build(BuildContext context) {
    final period = _currentPeriod;
    final isWeekly = _selectedPeriodIndex == 0;
    final days = period.days;
    final budget = period.budget;

    final realPoints = <FlSpot>[];
    final totalPoints = <FlSpot>[];
    int realCumulative = 0;
    int totalCumulative = 0;

    final now = DateTime.now();
    final todayStr =
        "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    for (int i = 0; i < days.length; i++) {
      realCumulative += days[i].realSpent;
      totalCumulative += days[i].totalSpent;
      realPoints.add(FlSpot(i.toDouble(), realCumulative.toDouble()));
      totalPoints.add(FlSpot(i.toDouble(), totalCumulative.toDouble()));
      if (days[i].date.compareTo(todayStr) >= 0) break;
    }

    if (realPoints.isEmpty) {
      realPoints.add(const FlSpot(0, 0));
      totalPoints.add(const FlSpot(0, 0));
    }

    final isOverBudget = realCumulative > budget;
    final lineColor = isOverBudget
        ? AppColors.error
        : (_selectedPeriodIndex == 2
            ? AppColors.secondary
            : AppColors.primaryLight);

    final effectiveMax =
        _showTotal ? totalCumulative.toDouble() : realCumulative.toDouble();
    final double maxY = () {
      final maxVal = effectiveMax > budget ? effectiveMax : budget.toDouble();
      if (maxVal <= 0) return 100.0;
      return maxVal * 1.15;
    }()
        .clamp(1.0, double.infinity);

    String periodSubtitle = '';
    if (_selectedPeriodIndex == 2 &&
        period.cycleLabel != null &&
        period.cycleLabel!.isNotEmpty) {
      periodSubtitle = 'Cycle: ${period.cycleLabel!}';
    } else if (days.isNotEmpty) {
      final first = DateTime.tryParse(days.first.date);
      final last = DateTime.tryParse(days.last.date);
      if (first != null && last != null) {
        periodSubtitle =
            '${DateFormatter.short(first)} to ${DateFormatter.short(last)}';
      }
    }

    final leftInterval = _calculateNiceInterval(maxY);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final chartWidget = AnimatedBuilder(
      animation: _totalLineAnimation,
      builder: (context, _) {
        final totalOpacity = _totalLineAnimation.value;
        return SizedBox(
          height: 192,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: isWeekly
                  ? 6.0
                  : (days.length - 1).toDouble().clamp(1, double.infinity),
              minY: 0,
              maxY: maxY,
              clipData: const FlClipData.all(),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: leftInterval,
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
                    reservedSize: 52,
                    interval: leftInterval,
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
                    reservedSize: 26,
                    interval:
                        isWeekly ? 1 : (days.length / 6).ceilToDouble(),
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (isWeekly) {
                        if (idx < 0 || idx > 6) return const SizedBox.shrink();
                        const weekdayAbbrs = [
                          'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
                        ];
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            weekdayAbbrs[idx],
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        );
                      } else {
                        if (idx < 0 || idx >= days.length) {
                          return const SizedBox.shrink();
                        }
                        final parts = days[idx].date.split('-');
                        if (parts.length < 3) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            parts[2],
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                        );
                      }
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
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: budget.toDouble(),
                    color: AppColors.error.withValues(alpha: 0.8),
                    strokeWidth: 1.5,
                    dashArray: [6, 4],
                    label: HorizontalLineLabel(
                      show: true,
                      alignment: Alignment.topRight,
                      padding: const EdgeInsets.only(right: 4, bottom: 2),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                      labelResolver: (_) =>
                          'Limit ${CurrencyFormatter.compact(budget)}',
                    ),
                  ),
                ],
              ),
              lineBarsData: [
                if (totalOpacity > 0)
                  LineChartBarData(
                    spots: totalPoints,
                    isCurved: true,
                    curveSmoothness: 0.25,
                    color: AppColors.textMuted.withValues(
                      alpha: totalOpacity * 0.9,
                    ),
                    barWidth: 1.6,
                    dashArray: [5, 4],
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(show: false),
                  ),
                LineChartBarData(
                  spots: realPoints,
                  isCurved: true,
                  curveSmoothness: 0.25,
                  color: lineColor,
                  barWidth: 2.5,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      if (index != realPoints.length - 1) {
                        return FlDotCirclePainter(
                          radius: 0,
                          color: Colors.transparent,
                        );
                      }
                      return FlDotCirclePainter(
                        radius: 4.5,
                        color: lineColor,
                        strokeColor: AppColors.surface,
                        strokeWidth: 2,
                      );
                    },
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      colors: [
                        lineColor.withValues(alpha: 0.18),
                        lineColor.withValues(alpha: 0.0),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ],
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppColors.surfaceHighlight,
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final isRealLine = totalOpacity == 0
                          ? spot.barIndex == 0
                          : spot.barIndex == 1;
                      return LineTooltipItem(
                        CurrencyFormatter.compact(spot.y.toInt()),
                        TextStyle(
                          color: isRealLine
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
            ),
          ),
        );
      },
    );

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(
          color: isOverBudget
              ? AppColors.error.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Question-led title + date range
          Text(
            'Cumulative Spend vs. Budget',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (periodSubtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              periodSubtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),

          // Full-width segmented period selector (44pt height)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _PeriodTab(
                    label: 'Week',
                    selected: _selectedPeriodIndex == 0,
                    onTap: () => _switchPeriod(0),
                  ),
                ),
                Expanded(
                  child: _PeriodTab(
                    label: 'Month',
                    selected: _selectedPeriodIndex == 1,
                    onTap: () => _switchPeriod(1),
                  ),
                ),
                Expanded(
                  child: _PeriodTab(
                    label: 'CC Bill',
                    selected: _selectedPeriodIndex == 2,
                    onTap: () => _switchPeriod(2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          // Status summary line + legend
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isOverBudget
                        ? Icons.trending_up_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 14,
                    color: isOverBudget ? AppColors.error : AppColors.success,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isOverBudget
                        ? 'Over by ${CurrencyFormatter.compact(realCumulative - budget)}'
                        : '${CurrencyFormatter.compact(realCumulative)} / ${CurrencyFormatter.compact(budget)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isOverBudget ? AppColors.error : AppColors.success,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ],
              ),
              _LegendItem(color: lineColor, label: 'Actual'),
              _LegendItem(
                color: AppColors.error,
                label: 'Limit',
                dashed: true,
              ),
              Semantics(
                toggled: _showTotal,
                button: true,
                label: 'Toggle ignored transactions line',
                child: InkWell(
                  onTap: _toggleTotal,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _showTotal
                          ? AppColors.surfaceHighlight
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: _showTotal
                            ? AppColors.borderStrong
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showTotal
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_outlined,
                          size: 14,
                          color: _showTotal
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Incl. ignored',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _showTotal
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),

          reduceMotion
              ? chartWidget
              : FadeTransition(opacity: _fadeAnimation, child: chartWidget),
        ],
      ),
    );
  }
}

class _PeriodTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label period',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: AnimatedContainer(
          duration: AppTokens.durationOf(context, AppTokens.motionFast),
          constraints: const BoxConstraints(minHeight: 38),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.onPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;

  const _LegendItem({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 16,
          height: 12,
          child: CustomPaint(
            painter: _LinePainter(color: color, dashed: dashed),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  final Color color;
  final bool dashed;

  _LinePainter({required this.color, required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 1.5 : 2.5
      ..strokeCap = StrokeCap.round;

    if (!dashed) {
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        paint,
      );
    } else {
      const dashWidth = 3.5;
      const gap = 2.5;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(
          Offset(x, size.height / 2),
          Offset((x + dashWidth).clamp(0, size.width), size.height / 2),
          paint,
        );
        x += dashWidth + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.color != color || old.dashed != dashed;
}
