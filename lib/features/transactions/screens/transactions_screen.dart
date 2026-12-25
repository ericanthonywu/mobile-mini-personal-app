import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/core/utils/date_formatter.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/features/transactions/models/transaction_model.dart';
import 'package:expense_tracker/features/categories/providers/category_provider.dart';
import 'package:expense_tracker/features/breakdown/providers/breakdown_provider.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/shared/widgets/app_snackbar.dart';
import 'package:expense_tracker/shared/widgets/transaction_card.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> with AutomaticKeepAliveClientMixin {
  final _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;
  bool? _isIgnoredFilter;
  String? _categoryFilter;

  DateTime? _selectedDateFrom;
  DateTime? _selectedDateTo;

  // Track selections for persistent sheet state
  String _tempFilterType = 'month'; // 'month', 'week', 'cc', 'custom'
  int _tempYear = DateTime.now().year;
  int _tempMonth = DateTime.now().month;
  DateTime? _tempCustomFrom;
  DateTime? _tempCustomTo;

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const List<String> _monthShortNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  @override
  void initState() {
    super.initState();
    // Retrieve persistent filter values from global state
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final state = ref.read(transactionProvider);
        setState(() {
          _selectedDateFrom = state.filters.dateFrom;
          _selectedDateTo = state.filters.dateTo;
          _isIgnoredFilter = state.filters.isIgnored;
          _categoryFilter = state.filters.categoryId;
          if (state.filters.search != null) {
            _searchController.text = state.filters.search!;
          }
          // Set temp date selectors in sheet to match selected filter
          if (_selectedDateFrom != null) {
            _tempYear = _selectedDateFrom!.year;
            _tempMonth = _selectedDateFrom!.month;
            _tempCustomFrom = _selectedDateFrom;
            _tempCustomTo = _selectedDateTo;
            if (_selectedDateFrom!.day == 4 && _selectedDateTo != null && _selectedDateTo!.day == 3) {
              _tempFilterType = 'cc';
            }
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Generates Mon–Sun calendar weeks that cover the given month.
  List<Map<String, dynamic>> _getWeeksOfMonth(int year, int month) {
    final weeks = <Map<String, dynamic>>[];
    final firstDayOfMonth = DateTime(year, month, 1);
    final lastDayOfMonth = DateTime(year, month + 1, 0); // last day of month

    // Find the Monday on or before the 1st of the month
    final firstDow = firstDayOfMonth.weekday; // 1=Mon, 7=Sun
    final daysToMonday = firstDow - 1; // how many days back to reach Monday
    DateTime weekStart = firstDayOfMonth.subtract(Duration(days: daysToMonday));

    int weekIndex = 1;
    while (weekStart.isBefore(lastDayOfMonth) || weekStart.isAtSameMomentAs(lastDayOfMonth)) {
      final weekEnd = weekStart.add(const Duration(days: 6));

      weeks.add({
        'index': weekIndex,
        'start': DateTime(weekStart.year, weekStart.month, weekStart.day, 0, 0, 0),
        'end': DateTime(weekEnd.year, weekEnd.month, weekEnd.day, 23, 59, 59, 999),
      });

      weekIndex++;
      weekStart = weekStart.add(const Duration(days: 7));
    }
    return weeks;
  }

  /// Returns the Monday of the week that [date] belongs to.
  static DateTime _weekStart(DateTime date) {
    final daysFromMonday = date.weekday - 1; // Monday=1, so offset = weekday - 1
    return DateTime(date.year, date.month, date.day).subtract(Duration(days: daysFromMonday));
  }

  /// Builds a human-readable label for the Mon–Sun week that contains [monday].
  /// Format: "Week N of Mon YYYY" — if the week spans months:
  /// "Week 5 29 Jun – Week 1 5 Jul 2026"
  String _weekLabel(DateTime monday) {
    final sunday = monday.add(const Duration(days: 6));

    final sameMonth = monday.month == sunday.month;
    final sameYear = monday.year == sunday.year;

    if (sameMonth && sameYear) {
      // Calculate week-of-month index (1-based)
      final firstDayOfMonth = DateTime(monday.year, monday.month, 1);
      final firstDow = firstDayOfMonth.weekday; // 1=Mon
      final daysToMonday = firstDow - 1;
      final firstMonday = firstDayOfMonth.subtract(Duration(days: daysToMonday));
      final weekIndex = ((monday.difference(firstMonday).inDays) ~/ 7) + 1;
      return 'Week $weekIndex of ${_monthNames[monday.month - 1]} ${monday.year}';
    } else {
      // Cross-month week: compute week index in Monday's month & Sunday's month
      final firstDayMonMonth = DateTime(monday.year, monday.month, 1);
      final firstDowMon = firstDayMonMonth.weekday; // 1=Mon
      final firstMondayMon = firstDayMonMonth.subtract(Duration(days: firstDowMon - 1));
      final mondayWeekIdx = ((monday.difference(firstMondayMon).inDays) ~/ 7) + 1;

      final firstDaySunMonth = DateTime(sunday.year, sunday.month, 1);
      final firstDowSun = firstDaySunMonth.weekday; // 1=Mon
      final firstMondaySun = firstDaySunMonth.subtract(Duration(days: firstDowSun - 1));
      final sundayWeekIdx = ((monday.difference(firstMondaySun).inDays) ~/ 7) + 1;

      final monStr = 'Week $mondayWeekIdx ${monday.day} ${_monthShortNames[monday.month - 1]}';
      final sunStr = 'Week $sundayWeekIdx ${sunday.day} ${_monthShortNames[sunday.month - 1]}';
      if (sameYear) {
        return '$monStr – $sunStr ${sunday.year}';
      } else {
        return '$monStr ${monday.year} – $sunStr ${sunday.year}';
      }
    }
  }

  String _formatWeekRange(DateTime start, DateTime end) {
    final startStr = "${start.day} ${_monthShortNames[start.month - 1]}";
    final endStr = "${end.day} ${_monthShortNames[end.month - 1]}";
    return "$startStr - $endStr";
  }

  String _formatCustomRangeLabel(DateTime from, DateTime to) {
    final fromStr = "${from.day} ${_monthShortNames[from.month - 1]}";
    final toStr = "${to.day} ${_monthShortNames[to.month - 1]}";
    if (from.year == to.year) {
      return "$fromStr - $toStr ${from.year}";
    } else {
      return "$fromStr ${from.year} - $toStr ${to.year}";
    }
  }

  static bool _isSameCalendarDay(DateTime a, DateTime b) {
    final al = a.toLocal();
    final bl = b.toLocal();
    return al.year == bl.year && al.month == bl.month && al.day == bl.day;
  }

  void _applyDateFilter(DateTime? from, DateTime? to, String? label) {
    setState(() {
      _selectedDateFrom = from;
      _selectedDateTo = to;
    });

    final notifier = ref.read(transactionProvider.notifier);
    final state = ref.read(transactionProvider);
    if (from == null || to == null) {
      notifier.applyFilters(state.filters.copyWith(clearDate: true), clearDateLabel: true);
    } else {
      notifier.applyFilters(
        state.filters.copyWith(dateFrom: from, dateTo: to, dateBasis: 'transaction'),
        dateLabel: label,
      );
    }
  }

  void _showDateFilterPicker(BuildContext context) {
    final now = DateTime.now();
    final currentYear = now.year;
    final currentMonth = now.month;

    // Sync local picker state from the live provider state so the sheet
    // correctly reflects any filter applied externally (e.g. from dashboard).
    final providerState = ref.read(transactionProvider);
    if (providerState.filters.dateFrom != null) {
      _selectedDateFrom = providerState.filters.dateFrom;
      _selectedDateTo = providerState.filters.dateTo;
      _tempYear = providerState.filters.dateFrom!.year;
      _tempMonth = providerState.filters.dateFrom!.month;
      _tempCustomFrom = providerState.filters.dateFrom;
      _tempCustomTo = providerState.filters.dateTo;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final weeks = _getWeeksOfMonth(_tempYear, _tempMonth);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20, 20, 20,
                20 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Filter Date', style: Theme.of(context).textTheme.titleLarge),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Segmented Tabs
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(color: AppColors.border),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        for (final tab in const [
                          ('month', 'Month'),
                          ('week', 'Week'),
                          ('cc', 'CC Bill'),
                          ('custom', 'Custom'),
                        ])
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => _tempFilterType = tab.$1),
                              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 40),
                                decoration: BoxDecoration(
                                  color: _tempFilterType == tab.$1 ? AppColors.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  tab.$2,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: _tempFilterType == tab.$1 ? AppColors.onPrimary : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // TAB CONTENT
                  if (_tempFilterType == 'month') ...[
                    // Year selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textPrimary),
                          tooltip: 'Previous year',
                          onPressed: () => setModalState(() => _tempYear--),
                        ),
                        Text(
                          '$_tempYear',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color: _tempYear >= currentYear
                                ? AppColors.textDisabled
                                : AppColors.textPrimary,
                          ),
                          tooltip: 'Next year',
                          onPressed: _tempYear >= currentYear
                              ? null
                              : () => setModalState(() => _tempYear++),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Month Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.1,
                      ),
                      itemCount: 12,
                      itemBuilder: (context, index) {
                        final monthNum = index + 1;
                        final isFutureMonth = _tempYear > currentYear ||
                            (_tempYear == currentYear && monthNum > currentMonth);

                        final isSelected = _selectedDateFrom != null &&
                            _selectedDateFrom!.year == _tempYear &&
                            _selectedDateFrom!.month == monthNum &&
                            _selectedDateTo!.year == _tempYear &&
                            _selectedDateTo!.month == monthNum &&
                            _selectedDateFrom!.day == 1 &&
                            _selectedDateTo!.day == DateTime(_tempYear, monthNum + 1, 0).day;

                        return InkWell(
                          onTap: isFutureMonth
                              ? null
                              : () {
                                  final start = DateTime(_tempYear, monthNum, 1, 0, 0, 0);
                                  final end = DateTime(_tempYear, monthNum + 1, 0, 23, 59, 59, 999);
                                  _tempMonth = monthNum;
                                  _applyDateFilter(start, end, "${_monthNames[index]} $_tempYear");
                                  Navigator.pop(context);
                                },
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : isFutureMonth
                                      ? AppColors.surfaceVariant.withValues(alpha: 0.4)
                                      : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : AppColors.border,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _monthShortNames[index],
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? AppColors.onPrimary
                                    : isFutureMonth
                                        ? AppColors.textDisabled
                                        : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ] else if (_tempFilterType == 'week') ...[
                    // Month & Year Selector for Weeks
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textPrimary),
                          tooltip: 'Previous month',
                          onPressed: () {
                            setModalState(() {
                              if (_tempMonth == 1) {
                                _tempMonth = 12;
                                _tempYear--;
                              } else {
                                _tempMonth--;
                              }
                            });
                          },
                        ),
                        Text(
                          "${_monthNames[_tempMonth - 1]} $_tempYear",
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color: (_tempYear > currentYear ||
                                    (_tempYear == currentYear && _tempMonth >= currentMonth))
                                ? AppColors.textDisabled
                                : AppColors.textPrimary,
                          ),
                          tooltip: 'Next month',
                          onPressed: (_tempYear > currentYear ||
                                  (_tempYear == currentYear && _tempMonth >= currentMonth))
                              ? null
                              : () {
                                  setModalState(() {
                                    if (_tempMonth == 12) {
                                      _tempMonth = 1;
                                      _tempYear++;
                                    } else {
                                      _tempMonth++;
                                    }
                                  });
                                },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Weeks List
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: weeks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final wk = weeks[index];
                        final wkStart = wk['start'] as DateTime;
                        final wkEnd = wk['end'] as DateTime;
                        final wkIdx = wk['index'] as int;

                        final isFutureWeek = wkStart.isAfter(now);

                        final isSelected = _selectedDateFrom != null &&
                            _selectedDateFrom!.isAtSameMomentAs(wkStart) &&
                            _selectedDateTo!.isAtSameMomentAs(wkEnd);

                        return InkWell(
                          onTap: isFutureWeek
                              ? null
                              : () {
                                  _applyDateFilter(
                                    wkStart,
                                    wkEnd,
                                    "Wk $wkIdx, ${_monthShortNames[_tempMonth - 1]} $_tempYear",
                                  );
                                  Navigator.pop(context);
                                },
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: AppTokens.minTapTarget),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : isFutureWeek
                                      ? AppColors.surfaceVariant.withValues(alpha: 0.4)
                                      : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : AppColors.border,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Week $wkIdx",
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? AppColors.onPrimary
                                        : isFutureWeek
                                            ? AppColors.textDisabled
                                            : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  _formatWeekRange(wkStart, wkEnd),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontFeatures: AppTokens.tabularFigures,
                                    color: isSelected
                                        ? AppColors.onPrimary.withValues(alpha: 0.85)
                                        : isFutureWeek
                                            ? AppColors.textDisabled
                                            : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ] else if (_tempFilterType == 'cc') ...[
                    // Year selector for CC Cycle
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textPrimary),
                          tooltip: 'Previous year',
                          onPressed: () => setModalState(() => _tempYear--),
                        ),
                        Text(
                          '$_tempYear',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color: _tempYear >= currentYear
                                ? AppColors.textDisabled
                                : AppColors.textPrimary,
                          ),
                          tooltip: 'Next year',
                          onPressed: _tempYear >= currentYear
                              ? null
                              : () => setModalState(() => _tempYear++),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Center(
                      child: Text(
                        'Billing cycle: 4th of selected month to 3rd of next month',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Month Grid for CC Cycle
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.65,
                      ),
                      itemCount: 12,
                      itemBuilder: (context, index) {
                        final monthNum = index + 1;
                        final start = DateTime(_tempYear, monthNum, 4, 0, 0, 0);
                        final nextMonthDate = DateTime(_tempYear, monthNum + 1, 1);
                        final end = DateTime(nextMonthDate.year, nextMonthDate.month, 3, 23, 59, 59, 999);

                        final isFutureCycle = start.isAfter(now);

                        final isSelected = _selectedDateFrom != null &&
                            _selectedDateFrom!.year == _tempYear &&
                            _selectedDateFrom!.month == monthNum &&
                            _selectedDateFrom!.day == 4 &&
                            _selectedDateTo != null &&
                            _selectedDateTo!.day == 3;

                        final rangeSubtext = '4 ${_monthShortNames[monthNum - 1]} - 3 ${_monthShortNames[nextMonthDate.month - 1]}';

                        return InkWell(
                          onTap: isFutureCycle
                              ? null
                              : () {
                                  _tempMonth = monthNum;
                                  final label = 'CC: $rangeSubtext $_tempYear';
                                  _applyDateFilter(start, end, label);
                                  Navigator.pop(context);
                                },
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : isFutureCycle
                                      ? AppColors.surfaceVariant.withValues(alpha: 0.4)
                                      : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : AppColors.border,
                              ),
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _monthShortNames[index],
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: isSelected
                                        ? AppColors.onPrimary
                                        : isFutureCycle
                                            ? AppColors.textDisabled
                                            : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  rangeSubtext,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: AppTokens.tabularFigures,
                                    color: isSelected
                                        ? AppColors.onPrimary.withValues(alpha: 0.85)
                                        : isFutureCycle
                                            ? AppColors.textDisabled
                                            : AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ] else if (_tempFilterType == 'custom') ...[
                    // Custom date range picker trigger
                    InkWell(
                      onTap: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          initialDateRange: _tempCustomFrom != null && _tempCustomTo != null
                              ? DateTimeRange(start: _tempCustomFrom!, end: _tempCustomTo!)
                              : null,
                          firstDate: DateTime(2020),
                          lastDate: now,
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
                          setModalState(() {
                            _tempCustomFrom = picked.start;
                            _tempCustomTo = picked.end;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          border: Border.all(color: AppColors.borderStrong),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.date_range_rounded, color: AppColors.primaryLight),
                            const SizedBox(width: 10),
                            Text(
                              _tempCustomFrom != null && _tempCustomTo != null
                                  ? _formatCustomRangeLabel(_tempCustomFrom!, _tempCustomTo!)
                                  : 'Select Date Range',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _tempCustomFrom != null ? AppColors.textPrimary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_tempCustomFrom != null && _tempCustomTo != null) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () {
                            final start = DateTime(
                              _tempCustomFrom!.year,
                              _tempCustomFrom!.month,
                              _tempCustomFrom!.day,
                              0, 0, 0,
                            );
                            final end = DateTime(
                              _tempCustomTo!.year,
                              _tempCustomTo!.month,
                              _tempCustomTo!.day,
                              23, 59, 59, 999,
                            );
                            _applyDateFilter(
                              start,
                              end,
                              _formatCustomRangeLabel(start, end),
                            );
                            Navigator.pop(context);
                          },
                          child: const Text('Apply Date Range'),
                        ),
                      ),
                    ],
                  ],

                  if (_selectedDateFrom != null) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () {
                          _applyDateFilter(null, null, null);
                          Navigator.pop(context);
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                          minimumSize: const Size(double.infinity, 46),
                        ),
                        child: const Text('Clear Date Filter'),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _applySearch(String value) {
    setState(() {});
    final notifier = ref.read(transactionProvider.notifier);
    notifier.applyFilters(
      ref.read(transactionProvider).filters.copyWith(search: value, clearSearch: value.isEmpty),
    );
  }

  void _resetAllFilters() {
    _searchController.clear();
    setState(() {
      _isIgnoredFilter = null;
      _categoryFilter = null;
      _selectedDateFrom = null;
      _selectedDateTo = null;
    });
    ref.read(transactionProvider.notifier).applyFilters(
      const TransactionFilters(),
      clearDateLabel: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = ref.watch(transactionProvider);
    final categories = ref.watch(categoriesProvider).valueOrNull ?? [];
    final travelMode = ref.watch(travelModeProvider).valueOrNull;
    final aiCatState = ref.watch(aiCategorizationProvider);
    final isTravelModeOn = travelMode?.enabled ?? false;

    final hasDateFilter = state.filters.dateFrom != null || state.filters.dateTo != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add manual transaction',
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        onPressed: () => _showAddTransactionSheet(context),
        child: const Icon(Icons.add_rounded),
      ),
      body: RefreshIndicator(
        color: AppColors.primaryLight,
        backgroundColor: AppColors.surface,
        onRefresh: () => ref.read(transactionProvider.notifier).fetch(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: AppColors.background,
              scrolledUnderElevation: 0,
              title: Text('Transactions', style: Theme.of(context).textTheme.headlineSmall),
              actions: [
                if (isTravelModeOn)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: InkWell(
                      onTap: () => context.go('/travel'),
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 36),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.travel.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          border: Border.all(
                            color: AppColors.travel.withValues(alpha: 0.65),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.flight_takeoff_rounded,
                                size: 14, color: AppColors.travel),
                            SizedBox(width: 5),
                            Text(
                              'Travel Mode',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.travel,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Auto-categorize uncategorized transactions',
                  icon: aiCatState.isCategorizing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryLight,
                          ),
                        )
                      : const Icon(Icons.category_rounded, color: AppColors.primaryLight),
                  onPressed: aiCatState.isCategorizing
                      ? null
                      : () async {
                          HapticFeedback.mediumImpact();
                          final count = await ref.read(aiCategorizationProvider.notifier).categorizeAll();
                          if (!context.mounted) return;
                          if (count > 0) {
                            AppSnackBar.show(
                              context,
                              'Categorized $count transaction(s).',
                              tone: AppSnackBarTone.success,
                            );
                          } else {
                            final err = ref.read(aiCategorizationProvider).errorMessage;
                            AppSnackBar.show(
                              context,
                              err ?? 'All transactions are already categorized.',
                              tone: err != null ? AppSnackBarTone.error : AppSnackBarTone.neutral,
                            );
                          }
                        },
                ),
                const SizedBox(width: 4),
              ],
              bottom: PreferredSize(
                preferredSize: Size.fromHeight(hasDateFilter ? 162 : 114),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(
                    children: [
                      // Search
                      TextField(
                        controller: _searchController,
                        onChanged: _applySearch,
                        decoration: InputDecoration(
                          hintText: 'Search merchant...',
                          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    _applySearch('');
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Filter chips row
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChip(
                              label: 'All',
                              selected: _isIgnoredFilter == null,
                              onTap: () {
                                setState(() => _isIgnoredFilter = null);
                                ref.read(transactionProvider.notifier).applyFilters(
                                  state.filters.copyWith(clearIgnored: true),
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            _FilterChip(
                              label: 'Active',
                              selected: _isIgnoredFilter == false,
                              onTap: () {
                                setState(() => _isIgnoredFilter = false);
                                ref.read(transactionProvider.notifier).applyFilters(
                                  state.filters.copyWith(isIgnored: false),
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            _FilterChip(
                              label: 'Ignored',
                              selected: _isIgnoredFilter == true,
                              onTap: () {
                                setState(() => _isIgnoredFilter = true);
                                ref.read(transactionProvider.notifier).applyFilters(
                                  state.filters.copyWith(isIgnored: true),
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            _DateFilterChip(
                              label: state.dateLabel ?? 'Date',
                              isSelected: state.filters.dateFrom != null,
                              onTap: () => _showDateFilterPicker(context),
                              onClear: state.filters.dateFrom != null
                                  ? () => _applyDateFilter(null, null, null)
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            _SortFilterChip(
                              sortBy: state.filters.sortBy,
                              sortOrder: state.filters.sortOrder,
                              onSelected: (sortBy, sortOrder) {
                                ref.read(transactionProvider.notifier).applyFilters(
                                  state.filters.copyWith(sortBy: sortBy, sortOrder: sortOrder),
                                );
                              },
                            ),
                            if (categories.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              _CategoryFilterChip(
                                categories: categories,
                                selectedId: _categoryFilter,
                                onSelected: (id) {
                                  setState(() => _categoryFilter = id);
                                  ref.read(transactionProvider.notifier).applyFilters(
                                    id == null
                                        ? state.filters.copyWith(clearCategory: true)
                                        : state.filters.copyWith(categoryId: id),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (hasDateFilter) ...[
                        const SizedBox(height: 10),
                        // Summary Widget
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.receipt_long_rounded, size: 15, color: AppColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${state.total} Transaction(s)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                      fontFeatures: AppTokens.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                CurrencyFormatter.format(state.totalAmount),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryLight,
                                  fontFeatures: AppTokens.tabularFigures,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            ..._buildTransactionSlivers(state),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildTransactionSlivers(TransactionListState state) {
    if (state.isLoading) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, __) => const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: SkeletonTransactionTile(),
              ),
              childCount: 8,
            ),
          ),
        ),
      ];
    }

    if (state.error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: AppErrorWidget(
                error: state.error!,
                label: state.error!,
                onRetry: () => ref.read(transactionProvider.notifier).fetch(),
              ),
            ),
          ),
        ),
      ];
    }

    if (state.transactions.isEmpty) {
      final hasFilters = state.filters.dateFrom != null ||
          state.filters.categoryId != null ||
          state.filters.isIgnored != null ||
          (state.filters.search != null && state.filters.search!.isNotEmpty);

      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 48,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    hasFilters
                        ? 'No matching transactions'
                        : 'No transactions recorded yet',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasFilters
                        ? 'Try clearing your active search or date/category filters.'
                        : 'Sync your BCA emails from Dashboard or tap + to add one manually.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (hasFilters) ...[
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _resetAllFilters,
                      child: const Text('Reset Filters'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ];
    }

    // ── Group transactions by Mon–Sun week ─────────────────────────────────
    final bool groupByWeek = state.filters.sortBy == 'date';
    final groups = <({String? label, List<TransactionModel> txs})>[];

    if (!groupByWeek) {
      groups.add((label: null, txs: state.transactions));
    } else {
      DateTime? currentMonday;
      var currentGroup = <TransactionModel>[];
      String? currentLabel;

      for (final tx in state.transactions) {
        final monday = _weekStart(tx.transactionDate);
        if (currentMonday == null || monday != currentMonday) {
          if (currentGroup.isNotEmpty) {
            groups.add((label: currentLabel, txs: List.unmodifiable(currentGroup)));
          }
          currentMonday = monday;
          currentLabel = _weekLabel(monday);
          currentGroup = [tx];
        } else {
          currentGroup.add(tx);
        }
      }
      if (currentGroup.isNotEmpty) {
        groups.add((label: currentLabel, txs: List.unmodifiable(currentGroup)));
      }
    }

    final hasMore = state.filters.page < state.totalPages;
    final slivers = <Widget>[
      const SliverPadding(padding: EdgeInsets.only(top: 4)),
    ];

    for (final group in groups) {
      final groupSlivers = <Widget>[];

      if (group.label != null) {
        groupSlivers.add(SliverPersistentHeader(
          pinned: true,
          delegate: _WeekStickyHeaderDelegate(label: group.label!),
        ));
      }

      groupSlivers.add(SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final tx = group.txs[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TransactionCard(
                  transaction: tx,
                  showIgnoreSlide: true,
                  showNotes: true,
                  onTap: () => _showSplitPaymentSheet(context, tx),
                  onIgnoreToggle: (isIgnored) {
                    ref.read(transactionProvider.notifier).updateTransaction(
                      tx.id,
                      isIgnored: isIgnored,
                    );
                  },
                  onCategoryTap: () => _showCategoryPicker(context, tx),
                  onAmountTap: () => _showAmountEditor(context, tx),
                  onDateTap: () => _showDateEditor(context, tx),
                  onDelete: () => _confirmDelete(context, tx),
                  onAiCategorize: tx.category == null
                      ? () async {
                          HapticFeedback.lightImpact();
                          final ok = await ref
                              .read(aiCategorizationProvider.notifier)
                              .categorizeSingle(tx.id);
                          if (ok && context.mounted) {
                            AppSnackBar.show(
                              context,
                              'Transaction categorized.',
                              tone: AppSnackBarTone.success,
                            );
                          }
                        }
                      : null,
                ),
              );
            },
            childCount: group.txs.length,
          ),
        ),
      ));

      slivers.add(SliverMainAxisGroup(slivers: groupSlivers));
    }

    if (hasMore) {
      slivers.add(SliverToBoxAdapter(
        child: Builder(builder: (context) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(transactionProvider.notifier).loadMore();
          });
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: AppColors.primaryLight),
            ),
          );
        }),
      ));
    }

    // Reserve clearance above the floating '+' button
    slivers.add(const SliverPadding(padding: EdgeInsets.only(bottom: 96)));
    return slivers;
  }

  Future<void> _confirmDelete(BuildContext context, TransactionModel tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          side: const BorderSide(color: AppColors.border),
        ),
        title: const Text('Delete Transaction'),
        content: Text(
          'Permanently delete "${tx.merchant}"? This cannot be undone.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.errorFill,
              foregroundColor: AppColors.onError,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final error = await ref.read(transactionProvider.notifier).deleteTransaction(tx.id);
    if (!mounted) return;
    AppSnackBar.show(
      context,
      error ?? 'Transaction deleted.',
      tone: error != null ? AppSnackBarTone.error : AppSnackBarTone.success,
    );
  }

  void _showAddTransactionSheet(BuildContext context) {
    final categories = ref.read(categoriesProvider).valueOrNull ?? [];
    final travelMode = ref.read(travelModeProvider).valueOrNull;
    final isTravelModeOn = travelMode?.enabled ?? false;
    final merchantController = TextEditingController();
    final amountController = TextEditingController();
    final notesController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    DateTime? selectedBudgetDate;
    String? selectedCategoryId =
        (isTravelModeOn && travelMode != null && travelMode.categoryId.isNotEmpty)
            ? travelMode.categoryId
            : null;
    bool submitting = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final dateLabel =
                "${selectedDate.day} ${_monthShortNames[selectedDate.month - 1]} ${selectedDate.year}";

            Future<void> submit() async {
              final merchant = merchantController.text.trim();
              final amount = int.tryParse(amountController.text);
              if (merchant.isEmpty || amount == null || amount <= 0) {
                AppSnackBar.show(
                  context,
                  'Enter a merchant and a valid amount.',
                  tone: AppSnackBarTone.error,
                );
                return;
              }

              setModalState(() => submitting = true);
              final effectiveBudgetDate = (selectedBudgetDate != null &&
                      !_isSameCalendarDay(selectedBudgetDate!, selectedDate))
                  ? selectedBudgetDate
                  : null;
              final error = await ref.read(transactionProvider.notifier).createTransaction(
                    merchant: merchant,
                    amount: amount,
                    date: selectedDate,
                    budgetDate: effectiveBudgetDate,
                    categoryId: selectedCategoryId,
                    notes: notesController.text.trim(),
                  );
              if (!sheetCtx.mounted) return;
              if (error != null) {
                setModalState(() => submitting = false);
                AppSnackBar.show(context, error, tone: AppSnackBarTone.error);
                return;
              }
              Navigator.pop(sheetCtx);
              AppSnackBar.show(
                context,
                'Transaction added.',
                tone: AppSnackBarTone.success,
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20, 20, 20,
                20 + MediaQuery.of(sheetCtx).viewInsets.bottom + MediaQuery.of(sheetCtx).padding.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Add Transaction', style: Theme.of(context).textTheme.titleLarge),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (isTravelModeOn) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.travel.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                          border: Border.all(
                            color: AppColors.travel.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.flight_takeoff_rounded,
                                size: 16, color: AppColors.travel),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                travelMode?.tripName != null && travelMode!.tripName!.isNotEmpty
                                    ? 'Travel Mode on (${travelMode.tripName}): defaults to Travel.'
                                    : 'Travel Mode on: defaults to Travel (skips auto-tag).',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.travel,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    // Merchant
                    TextField(
                      controller: merchantController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Merchant',
                        hintText: 'e.g. Starbucks',
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Amount
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        prefixText: 'Rp ',
                        hintText: '0',
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Date
                    Text('Date', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                          builder: (context, child) => Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.dark(
                                primary: AppColors.primary,
                                onPrimary: AppColors.onPrimary,
                                surface: AppColors.surface,
                                onSurface: AppColors.textPrimary,
                              ),
                            ),
                            child: child!,
                          ),
                        );
                        if (picked != null) {
                          setModalState(() {
                            // Preserve time-of-day so ordering stays stable.
                            selectedDate = DateTime(
                              picked.year, picked.month, picked.day,
                              selectedDate.hour, selectedDate.minute,
                            );
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 16, color: AppColors.primary),
                            const SizedBox(width: 10),
                            Text(dateLabel, style: const TextStyle(color: AppColors.textPrimary)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Budget period
                    Text('Budget period', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: submitting
                          ? null
                          : () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: selectedBudgetDate ?? selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(DateTime.now().year + 2, 12, 31),
                                builder: (pickerCtx, child) => Theme(
                                  data: Theme.of(pickerCtx).copyWith(
                                    colorScheme: const ColorScheme.dark(
                                      primary: AppColors.primary,
                                      onPrimary: AppColors.onPrimary,
                                      surface: AppColors.surface,
                                      onSurface: AppColors.textPrimary,
                                    ),
                                  ),
                                  child: child!,
                                ),
                              );
                              if (picked != null) {
                                setModalState(() {
                                  selectedBudgetDate = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                    12,
                                  );
                                });
                              }
                            },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event_repeat_rounded, size: 16, color: AppColors.secondary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                selectedBudgetDate == null
                                    ? 'Same as transaction date'
                                    : DateFormatter.date(selectedBudgetDate!),
                                style: TextStyle(
                                  color: selectedBudgetDate == null
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (selectedBudgetDate != null)
                              TextButton(
                                onPressed: submitting
                                    ? null
                                    : () => setModalState(() => selectedBudgetDate = null),
                                child: const Text('Reset'),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Counts toward the weekly & monthly budget of this date. BCA statement still uses the transaction date.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (categories.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Category', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _CategorySelectChip(
                            label: isTravelModeOn ? 'Auto (Travel)' : 'Auto (AI)',
                            selected: selectedCategoryId == null,
                            onTap: () => setModalState(() => selectedCategoryId = null),
                          ),
                          ...categories.map((c) => _CategorySelectChip(
                                label: c.name,
                                color: c.colorValue,
                                selected: selectedCategoryId == c.id,
                                onTap: () => setModalState(() => selectedCategoryId = c.id),
                              )),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    // Notes (optional)
                    TextField(
                      controller: notesController,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: submitting ? null : submit,
                        child: submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onPrimary),
                              )
                            : const Text('Add Transaction'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      merchantController.dispose();
      amountController.dispose();
      notesController.dispose();
    });
  }

  void _showCategoryPicker(BuildContext context, TransactionModel tx) {
    final categories = ref.read(categoriesProvider).valueOrNull ?? [];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Select Category', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(tx.merchant, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            ...categories.map((cat) => ListTile(
              leading: CircleAvatar(
                radius: 10,
                backgroundColor: cat.colorValue,
              ),
              title: Text(cat.name),
              trailing: tx.categoryId == cat.id
                  ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
                  : null,
              onTap: () {
                Navigator.pop(context);
                ref.read(transactionProvider.notifier).updateTransaction(
                  tx.id,
                  categoryId: cat.id,
                  categoryName: cat.name,
                  categoryColor: cat.color,
                );
              },
            )),
            ListTile(
              leading: const CircleAvatar(radius: 10, backgroundColor: AppColors.textDisabled),
              title: const Text('Uncategorized'),
              onTap: () {
                Navigator.pop(context);
                ref.read(transactionProvider.notifier).updateTransaction(
                  tx.id,
                  clearCategory: true,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAmountEditor(BuildContext context, TransactionModel tx) {
    final controller = TextEditingController(text: tx.amount.toString());
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20, 20, 20,
          20 + MediaQuery.of(sheetCtx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Edit Amount', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(tx.merchant, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
                hintText: '0',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final raw = int.tryParse(controller.text);
                  if (raw != null && raw > 0) {
                    Navigator.pop(sheetCtx);
                    ref.read(transactionProvider.notifier).updateTransaction(
                      tx.id,
                      amount: raw,
                    );
                  }
                },
                child: const Text('Save Amount'),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  void _showDateEditor(BuildContext context, TransactionModel tx) {
    DateTime selectedDate = tx.transactionDate.toLocal();
    DateTime? selectedBudgetDate = tx.budgetDate?.toLocal();
    bool submitting = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalContext, setModalState) {
          Future<void> pickDate() async {
            final now = DateTime.now();
            final lastDate = selectedDate.isAfter(now) ? selectedDate : now;
            final picked = await showDatePicker(
              context: modalContext,
              initialDate: selectedDate,
              firstDate: DateTime(2020),
              lastDate: lastDate,
              builder: (pickerCtx, child) => Theme(
                data: Theme.of(pickerCtx).copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: AppColors.primary,
                    onPrimary: AppColors.onPrimary,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                ),
                child: child!,
              ),
            );
            if (picked != null) {
              setModalState(() {
                selectedDate = DateTime(
                  picked.year,
                  picked.month,
                  picked.day,
                  selectedDate.hour,
                  selectedDate.minute,
                  selectedDate.second,
                );
              });
            }
          }

          Future<void> pickTime() async {
            final picked = await showTimePicker(
              context: modalContext,
              initialTime: TimeOfDay.fromDateTime(selectedDate),
              builder: (pickerCtx, child) => Theme(
                data: Theme.of(pickerCtx).copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: AppColors.primary,
                    onPrimary: AppColors.onPrimary,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                ),
                child: MediaQuery(
                  data: MediaQuery.of(pickerCtx).copyWith(alwaysUse24HourFormat: true),
                  child: child!,
                ),
              ),
            );
            if (picked != null) {
              setModalState(() {
                selectedDate = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  selectedDate.day,
                  picked.hour,
                  picked.minute,
                );
              });
            }
          }

          Future<void> pickBudgetDate() async {
            final picked = await showDatePicker(
              context: modalContext,
              initialDate: selectedBudgetDate ?? selectedDate,
              firstDate: DateTime(2020),
              lastDate: DateTime(DateTime.now().year + 2, 12, 31),
              builder: (pickerCtx, child) => Theme(
                data: Theme.of(pickerCtx).copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: AppColors.primary,
                    onPrimary: AppColors.onPrimary,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                ),
                child: child!,
              ),
            );
            if (picked != null) {
              setModalState(() {
                selectedBudgetDate = DateTime(
                  picked.year,
                  picked.month,
                  picked.day,
                  12,
                );
              });
            }
          }

          Future<void> save() async {
            setModalState(() => submitting = true);
            final sameDay = selectedBudgetDate != null &&
                _isSameCalendarDay(selectedBudgetDate!, selectedDate);
            final shouldClear = selectedBudgetDate == null || sameDay;
            final error = await ref.read(transactionProvider.notifier).updateTransaction(
              tx.id,
              transactionDate: selectedDate,
              budgetDate: shouldClear ? null : selectedBudgetDate,
              clearBudgetDate: shouldClear && tx.budgetDate != null,
            );
            if (!sheetCtx.mounted) return;
            if (error != null) {
              setModalState(() => submitting = false);
              AppSnackBar.show(sheetCtx, error, tone: AppSnackBarTone.error);
              return;
            }
            ref.invalidate(categoryBreakdownProvider);
            ref.invalidate(aiSummaryProvider);
            Navigator.pop(sheetCtx);
            if (!context.mounted) return;
            AppSnackBar.show(
              context,
              'Transaction updated.',
              tone: AppSnackBarTone.success,
            );
          }

          final timeLabel =
              '${selectedDate.hour.toString().padLeft(2, '0')}:${selectedDate.minute.toString().padLeft(2, '0')} WIB';

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(sheetCtx).viewInsets.bottom + MediaQuery.of(sheetCtx).padding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Edit Date', style: Theme.of(modalContext).textTheme.titleLarge),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
                Text(tx.merchant, style: Theme.of(modalContext).textTheme.bodySmall),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: submitting ? null : pickDate,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 52),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: AppColors.primaryLight,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  DateFormatter.date(selectedDate),
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: submitting ? null : pickTime,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 52),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 16,
                                color: AppColors.primaryLight,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  timeLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Budget period', style: Theme.of(modalContext).textTheme.bodySmall),
                const SizedBox(height: 6),
                InkWell(
                  onTap: submitting ? null : pickBudgetDate,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 52),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.event_repeat_rounded,
                          size: 16,
                          color: AppColors.secondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            selectedBudgetDate == null
                                ? 'Same as transaction date'
                                : DateFormatter.date(selectedBudgetDate!),
                            style: TextStyle(
                              color: selectedBudgetDate == null
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                        ),
                        if (selectedBudgetDate != null)
                          TextButton(
                            onPressed: submitting
                                ? null
                                : () => setModalState(() => selectedBudgetDate = null),
                            child: const Text('Reset'),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Counts toward the weekly & monthly budget of this date. BCA statement still uses the transaction date.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: submitting ? null : save,
                    child: submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Text('Save Date'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSplitPaymentSheet(BuildContext context, TransactionModel initialTx) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final txList = ref.watch(transactionProvider).transactions;
            final tx = txList.firstWhere(
              (t) => t.id == initialTx.id,
              orElse: () => initialTx,
            );

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.75,
              minChildSize: 0.45,
              maxChildSize: 0.95,
              builder: (scrollCtx, scrollController) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    20 + MediaQuery.of(sheetCtx).padding.bottom,
                  ),
                  child: ListView(
                    controller: scrollController,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      // Title row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.call_split_rounded,
                                    color: AppColors.secondary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Split & BCA Recon',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        tx.merchant,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(sheetCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Recon BCA Comparison Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.receipt_long_rounded, size: 16, color: AppColors.primaryLight),
                                SizedBox(width: 6),
                                Text(
                                  'BCA Statement Reconciliation',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryLight,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Match credit card statement charges against your actual spending after splits.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Statement Amount',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        CurrencyFormatter.format(tx.amount),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                          fontFeatures: AppTokens.tabularFigures,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Original credit card charge',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'Reimbursed by Others',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '- ${CurrencyFormatter.format(tx.totalSplitAmount)}',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.success,
                                          fontFeatures: AppTokens.tabularFigures,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        tx.hasSplits ? '${tx.splits.length} split payments' : 'No reimbursements yet',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(color: AppColors.border, height: 1),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Your Net Expense',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        CurrencyFormatter.format(tx.netAmount),
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: AppTokens.tabularFigures,
                                          color: tx.netAmount == 0 ? AppColors.success : AppColors.primaryLight,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Actual amount deducted from budget',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (tx.netAmount == 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.success.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                                      border: Border.all(color: AppColors.success.withValues(alpha: 0.5)),
                                    ),
                                    child: const Text(
                                      'Fully Reimbursed',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  )
                                else if (tx.hasSplits)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    child: Text(
                                      'Share: ${CurrencyFormatter.format(tx.netAmount)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                        fontFeatures: AppTokens.tabularFigures,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Section Title: Reimbursements & Splits
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Reimbursements & Splits',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${tx.splits.length}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (tx.netAmount > 0)
                            TextButton.icon(
                              onPressed: () => _showAddOrEditSplitModal(context, tx),
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: const Text('Add Split'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primaryLight,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // List of splits or empty state
                      if (tx.splits.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.people_outline_rounded,
                                size: 40,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'No Split Payments Yet',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'This transaction is currently counted entirely as your personal expense (${CurrencyFormatter.format(tx.amount)}). If you covered for friends or office expenses, record their reimbursements here so your personal budget stays accurate.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () => _showAddOrEditSplitModal(context, tx),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Record Split / Reimbursement'),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: tx.splits.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, index) {
                            final split = tx.splits[index];
                            return _buildSplitItemTile(context, tx, split);
                          },
                        ),
                        if (tx.netAmount > 0) ...[
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () => _showAddOrEditSplitModal(context, tx),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              'Add Another Split (Remaining: ${CurrencyFormatter.format(tx.netAmount)})',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryLight,
                              side: const BorderSide(color: AppColors.primaryLight),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSplitItemTile(BuildContext context, TransactionModel tx, SplitPaymentModel split) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primary.withValues(alpha: 0.15),
            child: Text(
              split.paidBy.isNotEmpty ? split.paidBy[0].toUpperCase() : '?',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.primaryLight,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  split.paidBy,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (split.notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    split.notes,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CurrencyFormatter.format(split.amount),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => _showAddOrEditSplitModal(context, tx, splitToEdit: split),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 36, minWidth: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => _confirmDeleteSplit(context, tx, split),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 36, minWidth: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'Delete',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddOrEditSplitModal(
    BuildContext context,
    TransactionModel tx, {
    SplitPaymentModel? splitToEdit,
  }) {
    final isEditing = splitToEdit != null;
    final maxAllowed = isEditing ? (tx.netAmount + splitToEdit.amount) : tx.netAmount;
    final amountController = TextEditingController(
      text: isEditing ? splitToEdit.amount.toString() : (maxAllowed > 0 ? maxAllowed.toString() : ''),
    );
    final paidByController = TextEditingController(text: isEditing ? splitToEdit.paidBy : '');
    final notesController = TextEditingController(text: isEditing ? splitToEdit.notes : '');
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> submit() async {
              final rawAmount = int.tryParse(amountController.text);
              final paidBy = paidByController.text.trim();
              final notes = notesController.text.trim();

              if (rawAmount == null || rawAmount <= 0) {
                AppSnackBar.show(
                  context,
                  'Reimbursement amount must be greater than 0.',
                  tone: AppSnackBarTone.error,
                );
                return;
              }

              if (rawAmount > maxAllowed) {
                AppSnackBar.show(
                  context,
                  'Amount exceeds remaining share of ${CurrencyFormatter.format(maxAllowed)}.',
                  tone: AppSnackBarTone.error,
                );
                return;
              }

              if (paidBy.isEmpty) {
                AppSnackBar.show(
                  context,
                  'Enter who reimbursed this expense.',
                  tone: AppSnackBarTone.error,
                );
                return;
              }

              setModalState(() => isSubmitting = true);

              final String? error;
              if (isEditing) {
                error = await ref.read(transactionProvider.notifier).updateSplit(
                  tx.id,
                  splitToEdit.id,
                  amount: rawAmount,
                  paidBy: paidBy,
                  notes: notes,
                );
              } else {
                error = await ref.read(transactionProvider.notifier).addSplit(
                  tx.id,
                  amount: rawAmount,
                  paidBy: paidBy,
                  notes: notes,
                );
              }

              if (!modalCtx.mounted) return;

              if (error != null) {
                setModalState(() => isSubmitting = false);
                AppSnackBar.show(context, error, tone: AppSnackBarTone.error);
                return;
              }

              Navigator.pop(modalCtx);
              AppSnackBar.show(
                context,
                isEditing ? 'Split payment updated.' : 'Split payment recorded.',
                tone: AppSnackBarTone.success,
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(modalCtx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Split Payment' : 'Record Split / Reimbursement',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(modalCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'BCA statement charge: ${CurrencyFormatter.format(tx.amount)}. Enter how much was reimbursed by friends or company.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Quick chips for common amounts
                    if (!isEditing && tx.amount > 0) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ActionChip(
                              label: Text('Full (${CurrencyFormatter.format(maxAllowed)})'),
                              backgroundColor: AppColors.surfaceVariant,
                              onPressed: () {
                                amountController.text = maxAllowed.toString();
                              },
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              label: Text('Split in 2 (${CurrencyFormatter.format((tx.amount / 2).round())})'),
                              backgroundColor: AppColors.surfaceVariant,
                              onPressed: () {
                                final half = (tx.amount / 2).round();
                                if (half <= maxAllowed) {
                                  amountController.text = half.toString();
                                }
                              },
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              label: Text('Split in 3 (${CurrencyFormatter.format((tx.amount / 3).round())})'),
                              backgroundColor: AppColors.surfaceVariant,
                              onPressed: () {
                                final third = (tx.amount / 3).round();
                                if (third <= maxAllowed) {
                                  amountController.text = third.toString();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    // Amount
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: 'Reimbursed Amount',
                        prefixText: 'Rp ',
                        hintText: '0',
                        helperText: 'Maximum reimbursement: ${CurrencyFormatter.format(maxAllowed)}',
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Paid by
                    TextField(
                      controller: paidByController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Paid / Reimbursed By',
                        hintText: 'Person or company name',
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Notes
                    TextField(
                      controller: notesController,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                        hintText: 'e.g. Bank transfer, lunch share',
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: isSubmitting ? null : submit,
                        child: isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onPrimary,
                                ),
                              )
                            : Text(
                                isEditing ? 'Save Changes' : 'Save Split Payment',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      amountController.dispose();
      paidByController.dispose();
      notesController.dispose();
    });
  }

  Future<void> _confirmDeleteSplit(
    BuildContext context,
    TransactionModel tx,
    SplitPaymentModel split,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Split Record?'),
        content: Text(
          'Remove split record from "${split.paidBy}" for ${CurrencyFormatter.format(split.amount)}?\n\nThis amount will be counted back toward your personal expenses and deducted from your monthly budget.',
          style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.errorFill,
              foregroundColor: AppColors.onError,
            ),
            child: const Text('Delete Record'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final error = await ref.read(transactionProvider.notifier).deleteSplit(tx.id, split.id);
    if (!context.mounted) return;
    AppSnackBar.show(
      context,
      error ?? 'Split payment deleted.',
      tone: error != null ? AppSnackBarTone.error : AppSnackBarTone.success,
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Filter $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: AnimatedContainer(
          duration: AppTokens.durationOf(context, AppTokens.motionFast),
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.onPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategorySelectChip extends StatelessWidget {
  final String label;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  const _CategorySelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Select category $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (color != null) ...[
                CircleAvatar(radius: 5, backgroundColor: color),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.onPrimary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  final List categories;
  final String? selectedId;
  final void Function(String?) onSelected;

  const _CategoryFilterChip({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  String get _displayLabel {
    if (selectedId == null) return 'Category';
    for (final c in categories) {
      if (c.id == selectedId) return c.name as String;
    }
    return 'Category';
  }

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedId != null;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Category filter: $_displayLabel',
      child: InkWell(
        onTap: () => showModalBottomSheet(
          context: context,
          backgroundColor: AppColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppTokens.radiusSheet),
            ),
          ),
          builder: (sheetCtx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('All Categories'),
                    trailing: selectedId == null
                        ? const Icon(Icons.check_rounded, color: AppColors.primaryLight)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      onSelected(null);
                    },
                  ),
                  ...categories.map((c) => ListTile(
                    leading: CircleAvatar(radius: 8, backgroundColor: c.colorValue),
                    title: Text(c.name),
                    trailing: selectedId == c.id
                        ? const Icon(Icons.check_rounded, color: AppColors.primaryLight)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      onSelected(c.id);
                    },
                  )),
                ],
              ),
            ),
          ),
        ),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: AnimatedContainer(
          duration: AppTokens.durationOf(context, AppTokens.motionFast),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _displayLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 18,
                color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Date filter: $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: AnimatedContainer(
          duration: AppTokens.durationOf(context, AppTokens.motionFast),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 14,
                color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
                ),
              ),
              if (isSelected && onClear != null) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: onClear,
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_drop_down_rounded,
                  size: 18,
                  color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SortFilterChip extends StatelessWidget {
  final String sortBy;
  final String sortOrder;
  final void Function(String sortBy, String sortOrder) onSelected;

  const _SortFilterChip({
    required this.sortBy,
    required this.sortOrder,
    required this.onSelected,
  });

  String get _label {
    if (sortBy == 'amount') {
      return sortOrder == 'desc' ? 'Highest' : 'Lowest';
    } else {
      return sortOrder == 'desc' ? 'Newest' : 'Oldest';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustom = !(sortBy == 'date' && sortOrder == 'desc');

    return PopupMenuButton<MapEntry<String, String>>(
      onSelected: (entry) => onSelected(entry.key, entry.value),
      offset: const Offset(0, 44),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: const BorderSide(color: AppColors.border),
      ),
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: MapEntry('date', 'desc'),
          child: Text('Newest', style: TextStyle(color: AppColors.textPrimary)),
        ),
        PopupMenuItem(
          value: MapEntry('date', 'asc'),
          child: Text('Oldest', style: TextStyle(color: AppColors.textPrimary)),
        ),
        PopupMenuItem(
          value: MapEntry('amount', 'desc'),
          child: Text('Highest', style: TextStyle(color: AppColors.textPrimary)),
        ),
        PopupMenuItem(
          value: MapEntry('amount', 'asc'),
          child: Text('Lowest', style: TextStyle(color: AppColors.textPrimary)),
        ),
      ],
      child: AnimatedContainer(
        duration: AppTokens.durationOf(context, AppTokens.motionFast),
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isCustom ? AppColors.primary : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(
            color: isCustom ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.sort_rounded,
              size: 14,
              color: isCustom ? AppColors.onPrimary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              _label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isCustom ? FontWeight.w700 : FontWeight.w500,
                color: isCustom ? AppColors.onPrimary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: isCustom ? AppColors.onPrimary : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Delegate for the pinned sticky week header in the transactions sliver list.
class _WeekStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String label;

  const _WeekStickyHeaderDelegate({required this.label});

  static const double _height = 42.0;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: _height,
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          const Expanded(
            child: Divider(
              color: AppColors.border,
              thickness: 1.0,
              endIndent: 10,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const Expanded(
            child: Divider(
              color: AppColors.border,
              thickness: 1.0,
              indent: 10,
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_WeekStickyHeaderDelegate old) => old.label != label;
}

