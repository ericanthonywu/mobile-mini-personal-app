import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/categories/providers/category_provider.dart';
import 'package:expense_tracker/features/transactions/models/transaction_model.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/features/transactions/screens/transactions_screen.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';

class _StubCategoryNotifier extends CategoryNotifier {
  _StubCategoryNotifier() : super() {
    state = const AsyncData([]);
  }

  @override
  Future<void> fetch() async {}
}

class _StubTravelModeNotifier extends TravelModeNotifier {
  _StubTravelModeNotifier(super.ref) {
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

class _StubTransactionNotifier extends TransactionNotifier {
  DateTime? updatedDate;
  DateTime? updatedBudgetDate;
  bool? updatedClearBudgetDate;
  String? updatedId;

  _StubTransactionNotifier(TransactionModel tx) : super() {
    state = TransactionListState(
      transactions: [tx],
      total: 1,
      totalAmount: tx.amount,
      isLoading: false,
    );
  }

  @override
  Future<void> fetch({bool reset = true}) async {}

  @override
  Future<String?> updateTransaction(
    String id, {
    String? categoryId,
    String? categoryName,
    String? categoryColor,
    bool clearCategory = false,
    bool? isIgnored,
    int? amount,
    DateTime? transactionDate,
    DateTime? budgetDate,
    bool clearBudgetDate = false,
  }) async {
    updatedId = id;
    updatedDate = transactionDate;
    updatedBudgetDate = budgetDate;
    updatedClearBudgetDate = clearBudgetDate;
    return null;
  }
}

void main() {
  test('TransactionModel.copyWith updates transactionDate', () {
    final originalDate = DateTime(2026, 12, 20, 10, 30);
    final newDate = DateTime(2026, 12, 24, 18, 45);
    final tx = TransactionModel(
      id: 'tx-1',
      amount: 50000,
      transactionDate: originalDate,
      merchant: 'Starbucks',
      transactionType: 'Manual',
      notes: '',
      isIgnored: false,
      emailMessageId: 'manual:1',
      createdAt: originalDate,
      updatedAt: originalDate,
    );

    final updated = tx.copyWith(transactionDate: newDate);
    expect(updated.transactionDate, newDate);
    expect(updated.amount, 50000);
  });

  test('TransactionModel.fromJson parses budget_date and computes override', () {
    final withBudget = TransactionModel.fromJson({
      'id': 'tx-b1',
      'amount': 1200000,
      'transaction_date': '2026-12-25T10:00:00.000',
      'budget_date': '2027-02-01T12:00:00.000',
      'merchant': 'Garuda',
      'transaction_type': 'Manual',
      'notes': '',
      'is_ignored': false,
      'email_message_id': 'manual:b1',
      'created_at': '2026-12-25T10:00:00.000',
      'updated_at': '2026-12-25T10:00:00.000',
    });

    expect(withBudget.hasBudgetOverride, isTrue);
    expect(withBudget.effectiveBudgetDate, DateTime(2027, 2, 1, 12, 0));

    final withoutBudget = TransactionModel.fromJson({
      'id': 'tx-b2',
      'amount': 50000,
      'transaction_date': '2026-12-25T10:00:00.000',
      'merchant': 'Kopi',
      'transaction_type': 'Manual',
      'notes': '',
      'is_ignored': false,
      'email_message_id': 'manual:b2',
      'created_at': '2026-12-25T10:00:00.000',
      'updated_at': '2026-12-25T10:00:00.000',
    });

    expect(withoutBudget.hasBudgetOverride, isFalse);
    expect(withoutBudget.effectiveBudgetDate, DateTime(2026, 12, 25, 10, 0));
  });

  test('TransactionFilters.toQueryParams includes dateBasis only when budget', () {
    const defaultFilters = TransactionFilters();
    expect(defaultFilters.toQueryParams().containsKey('dateBasis'), isFalse);

    const budgetFilters = TransactionFilters(dateBasis: 'budget');
    expect(budgetFilters.toQueryParams()['dateBasis'], 'budget');
    expect(budgetFilters.copyWith(clearDate: true).dateBasis, 'transaction');
  });

  testWidgets('Tapping transaction date opens Edit Date sheet and saves', (tester) async {
    // Wider viewport avoids square Ahem test-font overflows on unrelated chips.
    tester.view.physicalSize = const Size(800 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final tx = TransactionModel(
      id: 'tx-date-1',
      amount: 85000,
      transactionDate: DateTime(2026, 12, 20, 14, 15),
      merchant: 'Kopi Kenangan',
      transactionType: 'Manual',
      notes: '',
      isIgnored: false,
      emailMessageId: 'manual:date-1',
      createdAt: DateTime(2026, 12, 20, 14, 15),
      updatedAt: DateTime(2026, 12, 20, 14, 15),
    );
    final notifier = _StubTransactionNotifier(tx);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionProvider.overrideWith((ref) => notifier),
          categoriesProvider.overrideWith((ref) => _StubCategoryNotifier()),
          travelModeProvider.overrideWith((ref) => _StubTravelModeNotifier(ref)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const TransactionsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final dateButton = find.byIcon(Icons.edit_calendar_rounded);
    expect(dateButton, findsOneWidget);

    await tester.tap(dateButton);
    await tester.pumpAndSettle();

    expect(find.text('Edit Date'), findsOneWidget);
    expect(find.text('20 Dec 2026'), findsOneWidget);
    expect(find.text('14:15 WIB'), findsOneWidget);
    expect(find.text('Same as transaction date'), findsOneWidget);

    await tester.tap(find.text('Save Date'));
    await tester.pumpAndSettle();

    expect(notifier.updatedId, 'tx-date-1');
    expect(notifier.updatedDate, DateTime(2026, 12, 20, 14, 15));
    expect(notifier.updatedBudgetDate, isNull);
    expect(notifier.updatedClearBudgetDate, isFalse);
    expect(find.text('Transaction updated.'), findsOneWidget);
  });
}
