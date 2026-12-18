import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/features/travel/widgets/travel_expense_widget.dart';
import 'package:expense_tracker/features/travel/widgets/travel_mode_card.dart';

class _FakeTravelModeNotifier extends TravelModeNotifier {
  _FakeTravelModeNotifier(super.ref, TravelModeModel initial) {
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> load() async {}
}

void main() {
  group('Travel Models', () {
    test('TravelModeModel parses JSON properly', () {
      final model = TravelModeModel.fromJson({
        'enabled': true,
        'tripName': 'Tokyo Trip',
        'activatedAt': '2026-07-10 09:00:00',
        'categoryId': 'cat-travel',
        'categoryName': 'Travel',
        'categoryColor': '#FF9F43',
      });

      expect(model.enabled, isTrue);
      expect(model.tripName, 'Tokyo Trip');
      expect(model.categoryId, 'cat-travel');
      expect(model.categoryName, 'Travel');
    });

    test('TravelAnalyticsModel parses YTD, monthly breakdown, and yearly history', () {
      final model = TravelAnalyticsModel.fromJson({
        'category': {'id': 'cat-travel', 'name': 'Travel', 'color': '#FF9F43'},
        'travelMode': {'enabled': true, 'tripName': 'Bali'},
        'currentYear': 2026,
        'thisYearTotal': 12500000,
        'thisYearCount': 14,
        'thisYearActiveMonths': 2,
        'thisYearSharePercent': 22.5,
        'allTimeTotal': 28500000,
        'selectedYear': 2026,
        'selectedYearTotal': 12500000,
        'selectedYearCount': 14,
        'activeMonthsCount': 2,
        'averagePerActiveMonth': 6250000,
        'peakMonth': {
          'month': 7,
          'monthName': 'July',
          'shortName': 'Jul',
          'totalSpent': 8500000,
          'transactionCount': 9,
        },
        'monthlyBreakdown': [
          {
            'month': 3,
            'monthName': 'March',
            'shortName': 'Mar',
            'totalSpent': 4000000,
            'transactionCount': 5,
            'percentage': 32.0,
          },
          {
            'month': 7,
            'monthName': 'July',
            'shortName': 'Jul',
            'totalSpent': 8500000,
            'transactionCount': 9,
            'percentage': 68.0,
          },
        ],
        'yearlyHistory': [
          {'year': 2025, 'totalSpent': 16000000, 'transactionCount': 20, 'activeMonths': 3},
          {'year': 2026, 'totalSpent': 12500000, 'transactionCount': 14, 'activeMonths': 2},
        ],
        'topMerchants': [
          {'merchant': 'GARUDA INDONESIA', 'totalSpent': 5000000, 'count': 2},
        ],
        'recentTransactions': [],
      });

      expect(model.thisYearTotal, 12500000);
      expect(model.activeMonths.length, 2);
      expect(model.peakMonth?.monthName, 'July');
      expect(model.yearlyHistory.length, 2);
      expect(model.topMerchants.first.merchant, 'GARUDA INDONESIA');
    });
  });

  group('Travel Widgets', () {
    testWidgets('TravelModeCard shows ACTIVE badge and trip tag when enabled',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            travelModeProvider.overrideWith(
              (ref) => _FakeTravelModeNotifier(
                ref,
                const TravelModeModel(
                  enabled: true,
                  tripName: 'Japan Autumn',
                  categoryId: 'cat-travel',
                  categoryName: 'Travel',
                  categoryColor: '#FF9F43',
                ),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: TravelModeCard()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Travel Mode'), findsOneWidget);
      expect(find.text('ACTIVE'), findsOneWidget);
      expect(find.text('All new expenses → Travel (AI skipped)'), findsOneWidget);
      expect(find.text('Trip Tag: Japan Autumn'), findsOneWidget);
    });

    testWidgets(
        'TravelExpenseWidget renders THIS YEAR total, Monthly Breakdown, and switches to Yearly History',
        (WidgetTester tester) async {
      const mockAnalytics = TravelAnalyticsModel(
        categoryId: 'cat-travel',
        categoryName: 'Travel',
        categoryColor: '#FF9F43',
        travelModeEnabled: false,
        currentYear: 2026,
        thisYearTotal: 11000000,
        thisYearCount: 11,
        thisYearActiveMonths: 2,
        thisYearSharePercent: 18.5,
        allTimeTotal: 25000000,
        selectedYear: 2026,
        selectedYearTotal: 11000000,
        selectedYearCount: 11,
        activeMonthsCount: 2,
        averagePerActiveMonth: 5500000,
        peakMonth: const TravelPeakMonth(
          month: 7,
          monthName: 'July',
          shortName: 'Jul',
          totalSpent: 7500000,
          transactionCount: 7,
        ),
        monthlyBreakdown: const [
          TravelMonthBreakdown(month: 1, monthName: 'January', shortName: 'Jan', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 2, monthName: 'February', shortName: 'Feb', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 3, monthName: 'March', shortName: 'Mar', totalSpent: 3500000, transactionCount: 4, percentage: 31.8),
          TravelMonthBreakdown(month: 4, monthName: 'April', shortName: 'Apr', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 5, monthName: 'May', shortName: 'May', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 6, monthName: 'June', shortName: 'Jun', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 7, monthName: 'July', shortName: 'Jul', totalSpent: 7500000, transactionCount: 7, percentage: 68.2),
          TravelMonthBreakdown(month: 8, monthName: 'August', shortName: 'Aug', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 9, monthName: 'September', shortName: 'Sep', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 10, monthName: 'October', shortName: 'Oct', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 11, monthName: 'November', shortName: 'Nov', totalSpent: 0, transactionCount: 0, percentage: 0),
          TravelMonthBreakdown(month: 12, monthName: 'December', shortName: 'Dec', totalSpent: 0, transactionCount: 0, percentage: 0),
        ],
        yearlyHistory: const [
          TravelYearHistory(year: 2025, totalSpent: 14000000, transactionCount: 16, activeMonths: 3),
          TravelYearHistory(year: 2026, totalSpent: 11000000, transactionCount: 11, activeMonths: 2),
        ],
        topMerchants: const [],
        recentTransactions: const [],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            selectedTravelYearProvider.overrideWith((ref) => 2026),
            travelAnalyticsProvider(2026).overrideWith((ref) async => mockAnalytics),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: TravelExpenseWidget(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify THIS YEAR total and active months breakdown
      expect(find.text('Travel Expenses'), findsOneWidget);
      expect(find.text('THIS YEAR (2026)'), findsOneWidget);
      expect(find.text('Travel Months in 2026'), findsOneWidget);
      expect(find.text('By Month'), findsOneWidget);
      expect(find.text('Yearly History'), findsOneWidget);

      // Switch to Yearly History tab
      await tester.tap(find.text('Yearly History'));
      await tester.pumpAndSettle();

      expect(find.text('Annual History'), findsOneWidget);
      expect(find.text('YTD'), findsOneWidget);
    });
  });
}
