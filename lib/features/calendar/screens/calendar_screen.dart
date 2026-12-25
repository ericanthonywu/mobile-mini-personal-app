import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/calendar/models/calendar_model.dart';
import 'package:expense_tracker/features/calendar/providers/calendar_provider.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/transaction_card.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  static const List<String> _dayNames = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  static const List<String> _weekDayLabels = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
  ];

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const List<String> _monthShortNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  String _formatDateKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  void _refreshCurrentView() {
    HapticFeedback.lightImpact();
    final mode = ref.read(selectedCalendarModeProvider);
    switch (mode) {
      case CalendarViewMode.daily:
        final date = ref.read(selectedCalendarDateProvider);
        ref.invalidate(calendarDailyProvider(_formatDateKey(date)));
        break;
      case CalendarViewMode.monthly:
        final y = ref.read(selectedCalendarYearProvider);
        final m = ref.read(selectedCalendarMonthProvider);
        ref.invalidate(calendarMonthlyProvider((year: y, month: m)));
        break;
      case CalendarViewMode.yearly:
        final y = ref.read(selectedCalendarYearProvider);
        ref.invalidate(calendarYearlyProvider(y));
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(selectedCalendarModeProvider);
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        leading: canPop
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => Navigator.of(context).maybePop(),
                tooltip: 'Back',
              )
            : null,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Expense Calendar',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Daily, Monthly & Yearly Averages',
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
            onPressed: _refreshCurrentView,
            tooltip: 'Refresh calendar',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _buildModeSwitcher(mode),
          Expanded(
            child: switch (mode) {
              CalendarViewMode.daily => _buildDailyView(),
              CalendarViewMode.monthly => _buildMonthlyView(),
              CalendarViewMode.yearly => _buildYearlyView(),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitcher(CalendarViewMode activeMode) {
    final animDuration = AppTokens.durationOf(context, AppTokens.motionFast);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: CalendarViewMode.values.map((mode) {
          final isSelected = mode == activeMode;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: '${mode.label} calendar view',
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(selectedCalendarModeProvider.notifier).state = mode;
                },
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: AnimatedContainer(
                  duration: animDuration,
                  curve: Curves.easeInOut,
                  constraints: const BoxConstraints(minHeight: 40),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    mode.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? AppColors.onPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ===========================================================================
  // 1. DAILY VIEW
  // ===========================================================================
  Widget _buildDailyView() {
    final selectedDate = ref.watch(selectedCalendarDateProvider);
    final dateKey = _formatDateKey(selectedDate);
    final dailyAsync = ref.watch(calendarDailyProvider(dateKey));

    final now = DateTime.now();
    final isToday = selectedDate.year == now.year &&
        selectedDate.month == now.month &&
        selectedDate.day == now.day;

    return RefreshIndicator(
      color: AppColors.primaryLight,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        ref.invalidate(calendarDailyProvider(dateKey));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _buildDayNavBar(selectedDate, isToday),
          const SizedBox(height: AppTokens.spaceMd),
          dailyAsync.when(
            loading: () => const Column(
              children: [
                AppSkeleton(height: 140, borderRadius: AppTokens.radiusLg),
                SizedBox(height: AppTokens.spaceLg),
                AppSkeleton(height: 70, borderRadius: AppTokens.radiusLg),
                SizedBox(height: AppTokens.spaceSm),
                AppSkeleton(height: 70, borderRadius: AppTokens.radiusLg),
              ],
            ),
            error: (err, _) => AppErrorWidget(
              error: err,
              onRetry: () => ref.invalidate(calendarDailyProvider(dateKey)),
            ),
            data: (daily) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDailyHeroCard(daily, isToday),
                const SizedBox(height: AppTokens.spaceXl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Transactions (${daily.transactionCount})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                    ),
                    if (daily.transactionCount > 0)
                      TextButton(
                        onPressed: () {
                          final from = DateTime(selectedDate.year,
                              selectedDate.month, selectedDate.day, 0, 0, 0);
                          final to = DateTime(
                              selectedDate.year,
                              selectedDate.month,
                              selectedDate.day,
                              23,
                              59,
                              59,
                              999);
                          ref.read(transactionProvider.notifier).applyFilters(
                                ref.read(transactionProvider).filters.copyWith(
                                      dateFrom: from,
                                      dateTo: to,
                                      isIgnored: false,
                                    ),
                                dateLabel: daily.formattedDate,
                              );
                          context.go('/transactions');
                        },
                        child: const Text('Open in Transactions'),
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm),
                if (daily.transactions.isEmpty)
                  _buildEmptyDayCard()
                else
                  ...daily.transactions.map(
                    (tx) => TransactionCard(
                      transaction: tx,
                      onIgnoreToggle: null,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayNavBar(DateTime selectedDate, bool isToday) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(
              Icons.chevron_left_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(selectedCalendarDateProvider.notifier).state =
                  selectedDate.subtract(const Duration(days: 1));
            },
            tooltip: 'Previous Day',
          ),
          Expanded(
            child: InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.dark(
                          primary: AppColors.primary,
                          onPrimary: AppColors.onPrimary,
                          surface: AppColors.surface,
                          onSurface: AppColors.textPrimary,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) {
                  ref.read(selectedCalendarDateProvider.notifier).state =
                      picked;
                }
              },
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: AppTokens.minTapTarget,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: AppColors.primaryLight,
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    Flexible(
                      child: Text(
                        '${_dayNames[selectedDate.weekday - 1]}, ${selectedDate.day} ${_monthShortNames[selectedDate.month - 1]} ${selectedDate.year}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isToday)
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                ref.read(selectedCalendarDateProvider.notifier).state =
                    DateTime.now();
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(44, 44),
              ),
              child: const Text('Today'),
            ),
          IconButton(
            icon: const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(selectedCalendarDateProvider.notifier).state =
                  selectedDate.add(const Duration(days: 1));
            },
            tooltip: 'Next Day',
          ),
        ],
      ),
    );
  }

  Widget _buildDailyHeroCard(CalendarDailyModel daily, bool isToday) {
    final diffFromAvg = daily.totalSpent - daily.monthDailyAverage;
    final isAboveAvg = diffFromAvg > 0;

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
                isToday ? "Today's Spending" : 'Daily Spending',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${daily.transactionCount} ${daily.transactionCount == 1 ? 'tx' : 'txs'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            CurrencyFormatter.format(daily.totalSpent),
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: AppTokens.spaceMd),
          Row(
            children: [
              Icon(
                daily.totalSpent == 0
                    ? Icons.check_circle_outline_rounded
                    : (isAboveAvg
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded),
                size: 16,
                color: daily.totalSpent == 0
                    ? AppColors.success
                    : (isAboveAvg ? AppColors.warning : AppColors.success),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  daily.totalSpent == 0
                      ? 'Zero-spend day. Monthly daily avg: ${CurrencyFormatter.compact(daily.monthDailyAverage)}'
                      : (isAboveAvg
                          ? '+${CurrencyFormatter.compact(diffFromAvg)} above daily average (${CurrencyFormatter.compact(daily.monthDailyAverage)})'
                          : '${CurrencyFormatter.compact(diffFromAvg.abs())} below daily average (${CurrencyFormatter.compact(daily.monthDailyAverage)})'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFeatures: AppTokens.tabularFigures,
                    color: daily.totalSpent == 0
                        ? AppColors.success
                        : (isAboveAvg ? AppColors.warning : AppColors.success),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyDayCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.event_available_rounded,
            size: 40,
            color: AppColors.textMuted,
          ),
          SizedBox(height: AppTokens.spaceMd),
          Text(
            'No Spending',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'No transactions recorded on this date.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. MONTHLY VIEW
  // ===========================================================================
  Widget _buildMonthlyView() {
    final year = ref.watch(selectedCalendarYearProvider);
    final month = ref.watch(selectedCalendarMonthProvider);
    final selectedGridDay = ref.watch(selectedCalendarGridDayProvider);
    final monthlyAsync =
        ref.watch(calendarMonthlyProvider((year: year, month: month)));

    return RefreshIndicator(
      color: AppColors.primaryLight,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        ref.invalidate(calendarMonthlyProvider((year: year, month: month)));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _buildMonthNavBar(year, month),
          const SizedBox(height: AppTokens.spaceMd),
          monthlyAsync.when(
            loading: () => const Column(
              children: [
                AppSkeleton(height: 130, borderRadius: AppTokens.radiusLg),
                SizedBox(height: AppTokens.spaceLg),
                AppSkeleton(height: 280, borderRadius: AppTokens.radiusLg),
              ],
            ),
            error: (err, _) => AppErrorWidget(
              error: err,
              onRetry: () => ref.invalidate(
                calendarMonthlyProvider((year: year, month: month)),
              ),
            ),
            data: (monthly) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMonthHeroCard(monthly),
                const SizedBox(height: AppTokens.spaceLg),
                _buildMonthCalendarGrid(monthly, selectedGridDay),
                const SizedBox(height: AppTokens.spaceXl),
                _buildSelectedDayDetail(monthly, selectedGridDay),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthNavBar(int year, int month) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(
              Icons.chevron_left_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              if (month == 1) {
                ref.read(selectedCalendarMonthProvider.notifier).state = 12;
                ref.read(selectedCalendarYearProvider.notifier).state =
                    year - 1;
              } else {
                ref.read(selectedCalendarMonthProvider.notifier).state =
                    month - 1;
              }
              ref.read(selectedCalendarGridDayProvider.notifier).state = null;
            },
            tooltip: 'Previous Month',
          ),
          Text(
            '${_monthNames[month - 1]} $year',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              if (month == 12) {
                ref.read(selectedCalendarMonthProvider.notifier).state = 1;
                ref.read(selectedCalendarYearProvider.notifier).state =
                    year + 1;
              } else {
                ref.read(selectedCalendarMonthProvider.notifier).state =
                    month + 1;
              }
              ref.read(selectedCalendarGridDayProvider.notifier).state = null;
            },
            tooltip: 'Next Month',
          ),
        ],
      ),
    );
  }

  Widget _buildMonthHeroCard(CalendarMonthlyModel monthly) {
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
                'Total for ${monthly.monthName}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${monthly.transactionCount} ${monthly.transactionCount == 1 ? 'tx' : 'txs'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            CurrencyFormatter.format(monthly.totalSpent),
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: AppTokens.spaceLg),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildMiniStat(
                    label: 'Avg / Day',
                    value: CurrencyFormatter.compact(monthly.averageDailySpent),
                    icon: Icons.bar_chart_rounded,
                    iconColor: AppColors.secondary,
                  ),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: _buildMiniStat(
                    label: 'Active Days',
                    value:
                        '${monthly.activeDays} ${monthly.activeDays == 1 ? 'day' : 'days'}',
                    icon: Icons.event_repeat_rounded,
                    iconColor: AppColors.primaryLight,
                  ),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: _buildMiniStat(
                    label: 'Peak Day',
                    value: monthly.highestDay != null
                        ? 'Day ${monthly.highestDay!.day} (${CurrencyFormatter.compact(monthly.highestDay!.amount)})'
                        : '-',
                    icon: Icons.trending_up_rounded,
                    iconColor: AppColors.warning,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: iconColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthCalendarGrid(
    CalendarMonthlyModel monthly,
    String? selectedGridDay,
  ) {
    if (monthly.days.isEmpty) return const SizedBox.shrink();

    final firstDayOfWeek = monthly.days.first.dayOfWeek;
    final leadingEmptyCells = firstDayOfWeek - 1;
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final cellAnim = AppTokens.durationOf(context, AppTokens.motionFast);

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: _weekDayLabels.map((lbl) {
              final isWeekend = lbl == 'Sat' || lbl == 'Sun';
              return Expanded(
                child: Center(
                  child: Text(
                    lbl,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isWeekend
                          ? AppColors.secondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingEmptyCells + monthly.days.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 4,
              mainAxisSpacing: 6,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, index) {
              if (index < leadingEmptyCells) {
                return const SizedBox.shrink();
              }

              final dayItem = monthly.days[index - leadingEmptyCells];
              final isSelected = dayItem.date == selectedGridDay;
              final isCurrentToday = dayItem.date == todayStr;
              final hasExpense = dayItem.totalSpent > 0;

              return Semantics(
                button: true,
                selected: isSelected,
                label:
                    'Day ${dayItem.day}, spent ${CurrencyFormatter.format(dayItem.totalSpent)}',
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(selectedCalendarGridDayProvider.notifier).state =
                        isSelected ? null : dayItem.date;
                  },
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  child: AnimatedContainer(
                    duration: cellAnim,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : (hasExpense
                              ? AppColors.surfaceVariant
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : (isCurrentToday
                                ? AppColors.secondary
                                : (hasExpense
                                    ? AppColors.border
                                    : Colors.transparent)),
                        width: isSelected || isCurrentToday ? 1.4 : 1.0,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 2,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${dayItem.day}',
                          style: TextStyle(
                            fontSize: 12,
                            fontFeatures: AppTokens.tabularFigures,
                            fontWeight: isCurrentToday || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? AppColors.onPrimary
                                : (isCurrentToday
                                    ? AppColors.secondary
                                    : (hasExpense
                                        ? AppColors.textPrimary
                                        : AppColors.textMuted)),
                          ),
                        ),
                        if (hasExpense)
                          Text(
                            CurrencyFormatter.compact(dayItem.totalSpent),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTokens.tabularFigures,
                              color: isSelected
                                  ? AppColors.onPrimary
                                  : AppColors.primaryLight,
                            ),
                          )
                        else
                          const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDayDetail(
    CalendarMonthlyModel monthly,
    String? selectedGridDay,
  ) {
    if (selectedGridDay == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            Icon(Icons.touch_app_rounded, size: 20, color: AppColors.secondary),
            SizedBox(width: AppTokens.spaceMd),
            Expanded(
              child: Text(
                'Tap any date on the calendar to inspect its transactions.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    final dayTxs = monthly.transactions.where((tx) {
      final txDateStr = DateFormat('yyyy-MM-dd').format(tx.transactionDate);
      return txDateStr == selectedGridDay;
    }).toList();

    final dayTotal = dayTxs.fold<int>(0, (sum, tx) => sum + tx.netAmount);
    final parsedDate = DateTime.tryParse(selectedGridDay) ?? DateTime.now();
    final formattedDay =
        '${parsedDate.day} ${_monthNames[parsedDate.month - 1]} ${parsedDate.year}';

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formattedDay,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${CurrencyFormatter.format(dayTotal)} · ${dayTxs.length} ${dayTxs.length == 1 ? 'tx' : 'txs'}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryLight,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: () {
                  ref.read(selectedCalendarDateProvider.notifier).state =
                      parsedDate;
                  ref.read(selectedCalendarModeProvider.notifier).state =
                      CalendarViewMode.daily;
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppTokens.minTapTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: const Text('Daily View'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: AppTokens.spaceMd),
          if (dayTxs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'No transactions recorded on this date.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            ...dayTxs.map(
              (tx) => TransactionCard(
                transaction: tx,
                onIgnoreToggle: null,
              ),
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. YEARLY VIEW
  // ===========================================================================
  Widget _buildYearlyView() {
    final year = ref.watch(selectedCalendarYearProvider);
    final yearlyAsync = ref.watch(calendarYearlyProvider(year));

    return RefreshIndicator(
      color: AppColors.primaryLight,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        ref.invalidate(calendarYearlyProvider(year));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _buildYearNavBar(year),
          const SizedBox(height: AppTokens.spaceMd),
          yearlyAsync.when(
            loading: () => const Column(
              children: [
                AppSkeleton(height: 156, borderRadius: AppTokens.radiusLg),
                SizedBox(height: AppTokens.spaceLg),
                AppSkeleton(height: 250, borderRadius: AppTokens.radiusLg),
              ],
            ),
            error: (err, _) => AppErrorWidget(
              error: err,
              onRetry: () => ref.invalidate(calendarYearlyProvider(year)),
            ),
            data: (yearly) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildYearlyHeroCard(yearly),
                const SizedBox(height: AppTokens.spaceXl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '12-Month Breakdown',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      'Tap a month',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...yearly.months.map((m) => _buildYearMonthTile(yearly, m)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYearNavBar(int year) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(
              Icons.chevron_left_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(selectedCalendarYearProvider.notifier).state = year - 1;
            },
            tooltip: 'Previous Year',
          ),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                size: 16,
                color: AppColors.primaryLight,
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Text(
                'Year $year',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(selectedCalendarYearProvider.notifier).state = year + 1;
            },
            tooltip: 'Next Year',
          ),
        ],
      ),
    );
  }

  Widget _buildYearlyHeroCard(CalendarYearlyModel yearly) {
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
          const Row(
            children: [
              Icon(
                Icons.analytics_rounded,
                size: 18,
                color: AppColors.secondary,
              ),
              SizedBox(width: AppTokens.spaceSm),
              Text(
                'Average Monthly Spending',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                CurrencyFormatter.format(yearly.averageMonthlySpent),
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
              ),
              const SizedBox(width: 6),
              const Text(
                '/ month',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Calculated from ${CurrencyFormatter.compact(yearly.totalSpent)} across ${yearly.elapsedMonths} ${yearly.elapsedMonths == 1 ? 'month' : 'months'}.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: AppTokens.spaceLg),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: AppTokens.spaceLg),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildMiniStat(
                    label: 'Annual',
                    value: CurrencyFormatter.compact(yearly.totalSpent),
                    icon: Icons.account_balance_wallet_rounded,
                    iconColor: AppColors.primaryLight,
                  ),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: _buildMiniStat(
                    label: 'Highest',
                    value: yearly.highestMonth != null
                        ? '${yearly.highestMonth!.monthName.substring(0, 3)} (${CurrencyFormatter.compact(yearly.highestMonth!.amount)})'
                        : '-',
                    icon: Icons.trending_up_rounded,
                    iconColor: AppColors.warning,
                  ),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: _buildMiniStat(
                    label: 'Lowest',
                    value: yearly.lowestMonth != null
                        ? '${yearly.lowestMonth!.monthName.substring(0, 3)} (${CurrencyFormatter.compact(yearly.lowestMonth!.amount)})'
                        : '-',
                    icon: Icons.trending_down_rounded,
                    iconColor: AppColors.success,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYearMonthTile(CalendarYearlyModel yearly, CalendarYearMonth m) {
    final avg = yearly.averageMonthlySpent;
    final ratio = avg > 0 ? (m.totalSpent / avg).clamp(0.0, 2.0) : 0.0;
    final isAboveAvg = m.diffFromAvg > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          side: BorderSide(
            color: m.totalSpent > 0
                ? AppColors.border
                : AppColors.border.withValues(alpha: 0.6),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(selectedCalendarMonthProvider.notifier).state = m.month;
            ref.read(selectedCalendarModeProvider.notifier).state =
                CalendarViewMode.monthly;
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 32,
                          decoration: BoxDecoration(
                            color: m.totalSpent > 0
                                ? AppColors.primary.withValues(alpha: 0.14)
                                : AppColors.surfaceVariant,
                            borderRadius:
                                BorderRadius.circular(AppTokens.radiusSm),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            m.shortName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: m.totalSpent > 0
                                  ? AppColors.primaryLight
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceMd),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.monthName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${m.transactionCount} ${m.transactionCount == 1 ? 'Transaction' : 'Transactions'}',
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
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTokens.tabularFigures,
                            color: m.totalSpent > 0
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (m.totalSpent > 0 && avg > 0)
                          Row(
                            children: [
                              Icon(
                                isAboveAvg
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                                size: 16,
                                color: isAboveAvg
                                    ? AppColors.warning
                                    : AppColors.success,
                              ),
                              Text(
                                isAboveAvg
                                    ? '+${CurrencyFormatter.compact(m.diffFromAvg)}'
                                    : '-${CurrencyFormatter.compact(m.diffFromAvg.abs())}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: AppTokens.tabularFigures,
                                  color: isAboveAvg
                                      ? AppColors.warning
                                      : AppColors.success,
                                ),
                              ),
                            ],
                          )
                        else
                          const Text(
                            '-',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                if (m.totalSpent > 0 && avg > 0) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (ratio / 1.5).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: AppColors.surfaceVariant,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isAboveAvg ? AppColors.warning : AppColors.primaryLight,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
