import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/core/utils/date_formatter.dart';
import 'package:expense_tracker/features/budget/models/spending_summary_model.dart';
import 'package:expense_tracker/features/dashboard/providers/spending_summary_provider.dart';
import 'package:expense_tracker/features/dashboard/models/daily_chart_model.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_chart_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';

/// Interactive spending pace bar chart with Daily, Weekly, and Monthly views.
class SpendingSummaryChart extends ConsumerStatefulWidget {
  const SpendingSummaryChart({super.key});

  @override
  ConsumerState<SpendingSummaryChart> createState() =>
      _SpendingSummaryChartState();
}

class _SpendingSummaryChartState extends ConsumerState<SpendingSummaryChart>
    with SingleTickerProviderStateMixin {
  String _mode = 'daily';
  late int _selectedYear;
  late int _selectedMonth;
  int? _selectedWeek;

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;
  double _weekScrollOffset = 0.0;

  static const List<String> _monthShortNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  bool get _canGoNextMonth {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    if (_selectedYear < now.year) return true;
    if (_selectedYear == now.year && _selectedMonth < now.month) return true;
    return false;
  }

  bool get _canGoNextYear {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    return _selectedYear < now.year;
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _selectedWeek = _currentWeekNumber(now);

    _fadeController = AnimationController(
      vsync: this,
      duration: AppTokens.motionNormal,
    );
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
  }

  static int _currentWeekNumber(DateTime date) {
    final firstDayOfMonth = DateTime(date.year, date.month, 1);
    final firstMonday =
        firstDayOfMonth.subtract(Duration(days: firstDayOfMonth.weekday - 1));
    final today = DateTime(date.year, date.month, date.day);
    return ((today.difference(firstMonday).inDays) ~/ 7) + 1;
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  void _replayFade() {
    if (!MediaQuery.disableAnimationsOf(context)) {
      _fadeController
        ..reset()
        ..forward();
    }
  }

  void _switchMode(String mode) {
    if (_mode == mode) return;
    HapticFeedback.selectionClick();
    setState(() => _mode = mode);
    _replayFade();
  }

  void _changeMonth(int delta) {
    HapticFeedback.selectionClick();
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    setState(() {
      final newMonth = _selectedMonth + delta;
      if (newMonth < 1) {
        _selectedMonth = 12;
        _selectedYear--;
      } else if (newMonth > 12) {
        _selectedMonth = 1;
        _selectedYear++;
      } else {
        _selectedMonth = newMonth;
      }
      _selectedWeek =
          (_selectedYear == now.year && _selectedMonth == now.month)
              ? _currentWeekNumber(now)
              : null;
      _weekScrollOffset = 0.0;
    });
    _replayFade();
  }

  void _changeYear(int delta) {
    HapticFeedback.selectionClick();
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    setState(() {
      _selectedYear += delta;
      _selectedWeek =
          (_selectedYear == now.year && _selectedMonth == now.month)
              ? _currentWeekNumber(now)
              : null;
      _weekScrollOffset = 0.0;
    });
    _replayFade();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final body = _mode == 'daily'
        ? _buildDailyChartContent()
        : _buildSummaryChartContent();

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
          Text(
            'Spending Pace by Period',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          // Full-width segmented mode switcher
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
                  child: _ModeTab(
                    label: 'Daily',
                    selected: _mode == 'daily',
                    onTap: () => _switchMode('daily'),
                  ),
                ),
                Expanded(
                  child: _ModeTab(
                    label: 'Weekly',
                    selected: _mode == 'weekly',
                    onTap: () => _switchMode('weekly'),
                  ),
                ),
                Expanded(
                  child: _ModeTab(
                    label: 'Monthly',
                    selected: _mode == 'monthly',
                    onTap: () => _switchMode('monthly'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          // Period navigator (44pt touch targets)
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
                  tooltip: _mode == 'monthly' ? 'Previous year' : 'Previous month',
                  onPressed: () => _mode == 'monthly'
                      ? _changeYear(-1)
                      : _changeMonth(-1),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    _mode == 'monthly'
                        ? '$_selectedYear'
                        : '${_monthShortNames[_selectedMonth - 1]} $_selectedYear',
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
                    color: (_mode == 'monthly' ? _canGoNextYear : _canGoNextMonth)
                        ? AppColors.textPrimary
                        : AppColors.textDisabled,
                  ),
                  tooltip: _mode == 'monthly' ? 'Next year' : 'Next month',
                  onPressed: (_mode == 'monthly' ? _canGoNextYear : _canGoNextMonth)
                      ? () => _mode == 'monthly'
                          ? _changeYear(1)
                          : _changeMonth(1)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          reduceMotion
              ? body
              : FadeTransition(opacity: _fadeAnimation, child: body),
        ],
      ),
    );
  }

  Widget _buildDailyChartContent() {
    final params = DailyChartParams(
      year: _selectedYear,
      month: _selectedMonth,
      week: _selectedWeek,
    );
    final async = ref.watch(dailyChartProvider(params));

    return async.when(
      loading: () => const SkeletonBox(height: 220, borderRadius: AppTokens.radiusMd),
      error: (e, _) => AppErrorWidget(
        error: e,
        label: 'Could not load daily spending bars.',
        onRetry: () => ref.invalidate(dailyChartProvider(params)),
      ),
      data: (data) => _DailyChartWidget(
        data: data,
        selectedWeek: _selectedWeek,
        initialScrollOffset: _weekScrollOffset,
        onScrollOffsetChanged: (offset) => _weekScrollOffset = offset,
        onWeekSelected: (week) {
          HapticFeedback.selectionClick();
          setState(() => _selectedWeek = week);
        },
      ),
    );
  }

  Widget _buildSummaryChartContent() {
    final params = SpendingSummaryParams(
      mode: _mode == 'weekly' ? 'week' : 'month',
      year: _selectedYear,
      month: _mode == 'weekly' ? _selectedMonth : null,
    );
    final async = ref.watch(spendingSummaryProvider(params));

    return async.when(
      loading: () => const SkeletonBox(height: 200, borderRadius: AppTokens.radiusMd),
      error: (e, _) => AppErrorWidget(
        error: e,
        label: 'Could not load spending summary.',
        onRetry: () => ref.invalidate(spendingSummaryProvider(params)),
      ),
      data: (summary) => _SummaryBarChart(summary: summary),
    );
  }
}

class _DailyChartWidget extends StatefulWidget {
  final DailyChartModel data;
  final int? selectedWeek;
  final double initialScrollOffset;
  final ValueChanged<double> onScrollOffsetChanged;
  final ValueChanged<int> onWeekSelected;

  const _DailyChartWidget({
    required this.data,
    required this.selectedWeek,
    required this.initialScrollOffset,
    required this.onScrollOffsetChanged,
    required this.onWeekSelected,
  });

  @override
  State<_DailyChartWidget> createState() => _DailyChartWidgetState();
}

class _DailyChartWidgetState extends State<_DailyChartWidget> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController =
        ScrollController(initialScrollOffset: widget.initialScrollOffset);
    _scrollController.addListener(() {
      widget.onScrollOffsetChanged(_scrollController.offset);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _formatWeekLabel(DailyChartWeekInfo info) {
    if (info.startDate.isEmpty || info.endDate.isEmpty) {
      return 'Week ${info.week}';
    }
    final s = DateTime.tryParse(info.startDate);
    final e = DateTime.tryParse(info.endDate);
    if (s != null && e != null) {
      return 'W${info.week} (${DateFormatter.short(s)} - ${DateFormatter.short(e)})';
    }
    return 'Week ${info.week}';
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

  @override
  Widget build(BuildContext context) {
    final days = widget.data.days;
    final budget = widget.data.budget;
    final totalReal = days.fold<int>(0, (sum, d) => sum + d.realSpent);
    final maxY = days.fold<double>(
      budget.toDouble() > 0 ? budget.toDouble() * 1.15 : 100.0,
      (prev, e) =>
          e.realSpent.toDouble() > prev ? e.realSpent.toDouble() * 1.15 : prev,
    );
    final interval = _calculateNiceInterval(maxY);
    final wibNow = DateTime.now().toUtc().add(const Duration(hours: 7));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.data.availableWeeks.isNotEmpty) ...[
          SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: widget.data.availableWeeks.map((w) {
                bool isFuture = false;
                if (w.startDate.isNotEmpty) {
                  final start = DateTime.tryParse(w.startDate);
                  if (start != null) isFuture = start.isAfter(wibNow);
                }
                final isSelected =
                    (widget.selectedWeek ?? widget.data.week) == w.week;

                return Padding(
                  padding: const EdgeInsets.only(right: AppTokens.spaceSm),
                  child: ChoiceChip(
                    label: Text(
                      _formatWeekLabel(w),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isFuture
                            ? AppColors.textDisabled
                            : (isSelected
                                ? AppColors.onPrimary
                                : AppColors.textSecondary),
                      ),
                    ),
                    selected: isSelected && !isFuture,
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surfaceVariant,
                    side: BorderSide(
                      color: isFuture
                          ? AppColors.border.withValues(alpha: 0.4)
                          : (isSelected
                              ? AppColors.primary
                              : AppColors.border),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected:
                        isFuture ? null : (_) => widget.onWeekSelected(w.week),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Week ${widget.data.week} total',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            Text(
              CurrencyFormatter.format(totalReal),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryLight,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceMd),

        if (days.isEmpty)
          const SizedBox(
            height: 160,
            child: Center(
              child: Text(
                'No spending recorded for this week.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          )
        else
          SizedBox(
            height: 184,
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
                      reservedSize: 52,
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
                      reservedSize: 26,
                      getTitlesWidget: (val, _) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= days.length) {
                          return const SizedBox.shrink();
                        }
                        final d = DateTime.tryParse(days[idx].date);
                        final label =
                            d != null ? DateFormatter.dayName(d) : 'Day';
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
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
                barGroups: days.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final day = entry.value;
                  return BarChartGroupData(
                    x: idx,
                    barRods: [
                      BarChartRodData(
                        toY: day.realSpent.toDouble(),
                        color: AppColors.primaryLight,
                        width: 22,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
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
                      final day = days[groupIndex];
                      final dt = DateTime.tryParse(day.date);
                      final dayStr =
                          dt != null ? DateFormatter.short(dt) : day.date;
                      return BarTooltipItem(
                        '$dayStr\n${CurrencyFormatter.format(day.realSpent)}',
                        const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryBarChart extends StatelessWidget {
  final SpendingSummaryModel summary;

  const _SummaryBarChart({required this.summary});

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

  @override
  Widget build(BuildContext context) {
    final entries = summary.entries;
    final isWeekly = summary.mode == 'week';
    final budget = summary.budget;
    final wibNow = DateTime.now().toUtc().add(const Duration(hours: 7));

    final validEntries = entries.where((e) {
      if (!isWeekly || e.startDate == null || e.startDate!.isEmpty) {
        if (!isWeekly) {
          if (summary.year > wibNow.year) return false;
          if (summary.year == wibNow.year && e.index > wibNow.month) {
            return false;
          }
        }
        return true;
      }
      final start = DateTime.tryParse(e.startDate!);
      if (start == null) return true;
      return !start.isAfter(wibNow);
    }).toList();

    final hasData = validEntries.any((e) => e.realSpent > 0);
    if (!hasData) {
      return SizedBox(
        height: 170,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                size: 36,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 8),
              Text(
                'No spending recorded for this period.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    final maxY = validEntries.fold<double>(
      budget.toDouble() > 0 ? budget.toDouble() * 1.15 : 100.0,
      (prev, e) =>
          e.realSpent.toDouble() > prev ? e.realSpent.toDouble() * 1.15 : prev,
    );
    final interval = _calculateNiceInterval(maxY);

    final barGroups = validEntries.asMap().entries.map((mapEntry) {
      final idx = mapEntry.key;
      final e = mapEntry.value;
      final isOver = budget > 0 && e.realSpent > budget;
      final color = isOver ? AppColors.error : AppColors.primaryLight;

      return BarChartGroupData(
        x: idx,
        barRods: [
          BarChartRodData(
            toY: e.realSpent.toDouble(),
            color: color,
            width: isWeekly ? 30 : 18,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            backDrawRodData: BackgroundBarChartRodData(
              show: true,
              toY: maxY,
              color: AppColors.surfaceVariant,
            ),
          ),
        ],
      );
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (budget > 0) ...[
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Within budget',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 14),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Over ${CurrencyFormatter.compact(budget)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        SizedBox(
          height: 184,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              extraLinesData: budget > 0
                  ? ExtraLinesData(
                      horizontalLines: [
                        HorizontalLine(
                          y: budget.toDouble(),
                          color: AppColors.error.withValues(alpha: 0.7),
                          strokeWidth: 1.3,
                          dashArray: [5, 4],
                        ),
                      ],
                    )
                  : const ExtraLinesData(),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.surfaceHighlight,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (groupIndex < 0 || groupIndex >= validEntries.length) {
                      return null;
                    }
                    final entry = validEntries[groupIndex];
                    final isOver = budget > 0 && entry.realSpent > budget;
                    final label = isWeekly
                        ? 'Week ${entry.index}'
                        : _monthName(entry.index);
                    return BarTooltipItem(
                      '$label\n${CurrencyFormatter.compact(entry.realSpent)}',
                      TextStyle(
                        color: isOver
                            ? AppColors.error
                            : AppColors.primaryLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 52,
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
                    reservedSize: 26,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= validEntries.length) {
                        return const SizedBox.shrink();
                      }
                      final label = isWeekly
                          ? 'W${validEntries[idx].index}'
                          : _monthAbbr(validEntries[idx].index);
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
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
              barGroups: barGroups,
            ),
          ),
        ),
      ],
    );
  }

  static String _monthName(int m) {
    const names = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return m >= 1 && m <= 12 ? names[m] : '';
  }

  static String _monthAbbr(int m) {
    const abbrs = [
      '', 'J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'
    ];
    return m >= 1 && m <= 12 ? abbrs[m] : '';
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label pace view',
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
