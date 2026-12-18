import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/features/calendar/models/calendar_model.dart';
import 'package:expense_tracker/features/calendar/providers/calendar_provider.dart';
import 'package:expense_tracker/features/calendar/screens/calendar_screen.dart';

void main() {
  testWidgets('CalendarScreen displays mode switchers and renders Monthly, Yearly, and Daily views',
      (WidgetTester tester) async {
    final now = DateTime.now();

    final mockMonthly = CalendarMonthlyModel(
      mode: 'monthly',
      year: now.year,
      month: now.month,
      monthName: 'October',
      formattedMonthYear: 'October ${now.year}',
      totalSpent: 4250000,
      transactionCount: 24,
      activeDays: 14,
      elapsedDays: 18,
      averageDailySpent: 236111,
      highestDay: const CalendarHighestDay(date: '2026-10-05', day: 5, amount: 850000),
      days: [
        CalendarMonthDay(
          date: '${now.year}-10-01',
          day: 1,
          dayOfWeek: 4,
          totalSpent: 120000,
          transactionCount: 1,
        ),
      ],
      transactions: const [],
    );

    final mockYearly = CalendarYearlyModel(
      mode: 'yearly',
      year: now.year,
      totalSpent: 42500000,
      transactionCount: 220,
      elapsedMonths: 10,
      averageMonthlySpent: 4250000, // avg monthly
      highestMonth: const CalendarMonthExtreme(month: 7, monthName: 'July', amount: 5500000),
      lowestMonth: const CalendarMonthExtreme(month: 2, monthName: 'February', amount: 2000000),
      months: [
        const CalendarYearMonth(
          month: 1,
          monthName: 'January',
          shortName: 'Jan',
          totalSpent: 3800000,
          transactionCount: 20,
          diffFromAvg: -450000,
          ratioToAvg: 0.89,
        ),
      ],
    );

    final mockDaily = CalendarDailyModel(
      mode: 'daily',
      date: '${now.year}-10-18',
      dayOfWeek: 7,
      dayName: 'Sunday',
      formattedDate: '18 October ${now.year}',
      totalSpent: 320000,
      realSpent: 320000,
      transactionCount: 3,
      monthDailyAverage: 150000,
      monthTotal: 4250000,
      transactions: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarMonthlyProvider((year: now.year, month: now.month))
              .overrideWith((ref) async => mockMonthly),
          calendarYearlyProvider(now.year)
              .overrideWith((ref) async => mockYearly),
          calendarDailyProvider('${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}')
              .overrideWith((ref) async => mockDaily),
        ],
        child: const MaterialApp(
          home: CalendarScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify AppBar title
    expect(find.text('Expense Calendar'), findsOneWidget);

    // Verify all 3 mode switches exist
    expect(find.text('Daily'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Yearly'), findsOneWidget);

    // Default is Monthly
    expect(find.textContaining('Total for'), findsOneWidget);
    expect(find.textContaining('Avg / Day'), findsOneWidget);

    // Tap 'Yearly' mode
    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();

    expect(find.text('Average Monthly Spending'), findsOneWidget);
    expect(find.text('AVG MONTHLY'), findsOneWidget);
    expect(find.text('/ month'), findsOneWidget);

    // Tap 'Daily' mode
    await tester.tap(find.text('Daily'));
    await tester.pumpAndSettle();

    expect(find.text("Today's Spending"), findsOneWidget);
  });
}
