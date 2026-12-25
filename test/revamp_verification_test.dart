import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/features/breakdown/models/ai_summary_model.dart';
import 'package:expense_tracker/features/breakdown/models/breakdown_model.dart';
import 'package:expense_tracker/features/breakdown/providers/breakdown_provider.dart';
import 'package:expense_tracker/features/breakdown/screens/breakdown_screen.dart';
import 'package:expense_tracker/features/categories/providers/category_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_summary_provider.dart';
import 'package:expense_tracker/features/dashboard/widgets/daily_spending_card.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/features/transactions/screens/transactions_screen.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';
import 'package:expense_tracker/features/travel/widgets/travel_mode_card.dart';

class _ErrorTravelModeNotifier extends TravelModeNotifier {
  _ErrorTravelModeNotifier(super.ref) {
    state = AsyncValue.error(Exception('Network offline'), StackTrace.current);
  }

  @override
  Future<void> load() async {}
}

class _OkTravelModeNotifier extends TravelModeNotifier {
  _OkTravelModeNotifier(super.ref) {
    state = const AsyncValue.data(
      TravelModeModel(
        enabled: false,
        categoryId: 'cat-travel',
        categoryName: 'Travel',
        categoryColor: '#F59E0B',
      ),
    );
  }

  @override
  Future<void> load() async {}
}

class _StubCategoryNotifier extends CategoryNotifier {
  _StubCategoryNotifier() : super() {
    state = const AsyncData([]);
  }

  @override
  Future<void> fetch() async {}
}

class _StubTransactionNotifier extends TransactionNotifier {
  TransactionFilters? lastAppliedFilters;

  _StubTransactionNotifier({TransactionListState? initial}) : super() {
    if (initial != null) {
      state = initial;
    }
  }

  @override
  Future<void> fetch({bool reset = true}) async {}

  @override
  void applyFilters(
    TransactionFilters filters, {
    String? dateLabel,
    bool clearDateLabel = false,
  }) {
    lastAppliedFilters = filters;
    state = state.copyWith(
      filters: filters,
      dateLabel: dateLabel,
      clearDateLabel: clearDateLabel,
      isLoading: false,
    );
  }
}

void main() {
  group('Revamp Self-Review Verification (R-35 & UI/UX Pro Max)', () {
    testWidgets(
      'Breakdown category sheet CTA navigates to /transactions and applies filter (Finding #2)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375 * 3, 812 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        final stubTxNotifier = _StubTransactionNotifier();
        const breakdownData = CategoryBreakdownResponse(
          period: 'month',
          label: 'December 2026',
          totalSpent: 1200000,
          totalCount: 8,
          uncategorizedSpent: 0,
          uncategorizedCount: 0,
          categories: [
            CategoryBreakdownItem(
              categoryId: 'cat-food',
              categoryName: 'Food',
              color: Color(0xFFEF6C6C),
              totalAmount: 1200000,
              transactionCount: 8,
              percentage: 100.0,
              averageAmount: 150000,
            ),
          ],
          topMerchants: [],
        );

        const aiResp = AiExpenseSummaryResponse(
          period: 'month',
          label: 'December 2026',
          totalSpent: 1200000,
          totalCount: 8,
          ai: AiSummaryData(
            summary: 'Spending is steady this month.',
            keyInsights: ['Food accounts for all recorded transactions.'],
            recommendations: ['Track weekday lunches separately.'],
            healthScore: 'healthy',
            generatedAt: '2026-12-18T10:00:00',
          ),
        );

        final router = GoRouter(
          initialLocation: '/breakdown',
          routes: [
            GoRoute(
              path: '/breakdown',
              builder: (_, __) => const BreakdownScreen(),
            ),
            GoRoute(
              path: '/transactions',
              builder: (_, __) => const Scaffold(
                body: Center(child: Text('TRANSACTIONS_DESTINATION')),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              categoryBreakdownProvider('month')
                  .overrideWith((ref) async => breakdownData),
              aiSummaryProvider('month').overrideWith((ref) async => aiResp),
              transactionProvider.overrideWith((ref) => stubTxNotifier),
            ],
            child: MaterialApp.router(
              theme: AppTheme.darkTheme,
              routerConfig: router,
            ),
          ),
        );

        await tester.pumpAndSettle();

        final mainScrollable = find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Category Ranking'),
          250,
          scrollable: mainScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Food').last);
        await tester.pumpAndSettle();

        final ctaFinder = find.text('Open Food Transactions');
        expect(ctaFinder, findsOneWidget);
        await tester.tap(ctaFinder);
        await tester.pumpAndSettle();

        expect(find.text('TRANSACTIONS_DESTINATION'), findsOneWidget);
        expect(stubTxNotifier.lastAppliedFilters?.categoryId, 'cat-food');
      },
    );

    testWidgets(
      'DailySpendingCard and TravelModeCard show AppErrorWidget with Retry instead of silent empty box (Finding #3)',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dailySummaryProvider.overrideWith(
                (ref) => Future.error(Exception('Connection refused')),
              ),
              travelModeProvider.overrideWith(
                (ref) => _ErrorTravelModeNotifier(ref),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      DailySpendingCard(),
                      TravelModeCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Try Again'), findsNWidgets(2));
      },
    );

    testWidgets(
      'TransactionsScreen empty filtered state offers Reset Filters and updates search clear icon (Findings #3 & #7)',
      (WidgetTester tester) async {
        final stubTxNotifier = _StubTransactionNotifier(
          initial: const TransactionListState(
            transactions: [],
            isLoading: false,
            filters: TransactionFilters(search: 'NonExistentMerchant'),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              transactionProvider.overrideWith((ref) => stubTxNotifier),
              categoriesProvider.overrideWith((ref) => _StubCategoryNotifier()),
              travelModeProvider.overrideWith((ref) => _OkTravelModeNotifier(ref)),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const TransactionsScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('No matching transactions'), findsOneWidget);
        expect(find.text('Reset Filters'), findsOneWidget);
        expect(find.byTooltip('Clear search'), findsOneWidget);

        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();

        expect(stubTxNotifier.lastAppliedFilters?.search, isNull);
        expect(find.text('No transactions recorded yet'), findsOneWidget);
      },
    );

    test('AppTokens.contrastTextFor picks dark ink on bright pastel slices (Finding #18)', () {
      expect(
        AppTokens.contrastTextFor(const Color(0xFFFECE00)),
        const Color(0xFF090B0E),
      );
      expect(
        AppTokens.contrastTextFor(const Color(0xFFFFDAC1)),
        const Color(0xFF090B0E),
      );
      expect(
        AppTokens.contrastTextFor(AppColors.errorFill),
        const Color(0xFFF4F7FA),
      );
    });
  });
}
