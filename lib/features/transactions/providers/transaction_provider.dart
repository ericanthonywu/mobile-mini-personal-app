import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/network/api_client.dart';
import 'package:expense_tracker/core/network/api_endpoints.dart';
import 'package:expense_tracker/features/transactions/models/transaction_model.dart';
import 'package:expense_tracker/features/budget/providers/budget_provider.dart';
import 'package:expense_tracker/features/calendar/providers/calendar_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_summary_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_chart_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/spending_summary_provider.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';

/// Filters for the transaction list
class TransactionFilters {
  final String? categoryId;
  final bool? isIgnored;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String dateBasis;
  final String? search;
  final String sortBy;
  final String sortOrder;
  final int page;
  final int limit;

  const TransactionFilters({
    this.categoryId,
    this.isIgnored,
    this.dateFrom,
    this.dateTo,
    this.dateBasis = 'transaction',
    this.search,
    this.sortBy = 'date',
    this.sortOrder = 'desc',
    this.page = 1,
    this.limit = 20,
  });

  TransactionFilters copyWith({
    String? categoryId,
    bool? isIgnored,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? dateBasis,
    String? search,
    String? sortBy,
    String? sortOrder,
    int? page,
    int? limit,
    bool clearCategory = false,
    bool clearIgnored = false,
    bool clearSearch = false,
    bool clearDate = false,
  }) {
    return TransactionFilters(
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      isIgnored: clearIgnored ? null : (isIgnored ?? this.isIgnored),
      dateFrom: clearDate ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDate ? null : (dateTo ?? this.dateTo),
      dateBasis: clearDate ? 'transaction' : (dateBasis ?? this.dateBasis),
      search: clearSearch ? null : (search ?? this.search),
      sortBy: sortBy ?? this.sortBy,
      sortOrder: sortOrder ?? this.sortOrder,
      page: page ?? this.page,
      limit: limit ?? this.limit,
    );
  }

  Map<String, dynamic> toQueryParams() {
    return {
      if (categoryId != null) 'categoryId': categoryId,
      if (isIgnored != null) 'isIgnored': isIgnored.toString(),
      if (dateFrom != null) 'dateFrom': dateFrom!.toIso8601String(),
      if (dateTo != null) 'dateTo': dateTo!.toIso8601String(),
      if (dateBasis == 'budget') 'dateBasis': 'budget',
      if (search != null && search!.isNotEmpty) 'search': search,
      'sortBy': sortBy,
      'sortOrder': sortOrder,
      'page': page.toString(),
      'limit': limit.toString(),
    };
  }
}

/// Transaction list state
class TransactionListState {
  final List<TransactionModel> transactions;
  final int total;
  final int totalAmount;
  final int totalPages;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final TransactionFilters filters;
  final String? dateLabel;

  const TransactionListState({
    this.transactions = const [],
    this.total = 0,
    this.totalAmount = 0,
    this.totalPages = 1,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.filters = const TransactionFilters(),
    this.dateLabel,
  });

  TransactionListState copyWith({
    List<TransactionModel>? transactions,
    int? total,
    int? totalAmount,
    int? totalPages,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    TransactionFilters? filters,
    String? dateLabel,
    bool clearDateLabel = false,
  }) {
    return TransactionListState(
      transactions: transactions ?? this.transactions,
      total: total ?? this.total,
      totalAmount: totalAmount ?? this.totalAmount,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: error,
      filters: filters ?? this.filters,
      dateLabel: clearDateLabel ? null : (dateLabel ?? this.dateLabel),
    );
  }
}

class TransactionNotifier extends StateNotifier<TransactionListState> {
  final Ref? _ref;

  TransactionNotifier([this._ref]) : super(const TransactionListState()) {
    fetch();
  }

  Future<void> fetch({bool reset = true}) async {
    if (reset) {
      state = state.copyWith(isLoading: true, error: null, filters: state.filters.copyWith(page: 1));
    } else {
      state = state.copyWith(isLoadingMore: true);
    }

    try {
      final response = await ApiClient.instance.get(
        ApiEndpoints.transactions,
        queryParameters: state.filters.toQueryParams(),
      );
      final result = TransactionListResult.fromJson(
        response.data as Map<String, dynamic>,
      );

      state = state.copyWith(
        transactions: reset
            ? result.data
            : [...state.transactions, ...result.data],
        total: result.total,
        totalAmount: result.totalAmount,
        totalPages: result.totalPages,
        isLoading: false,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: extractApiError(e),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.filters.page >= state.totalPages || state.isLoadingMore) return;
    state = state.copyWith(filters: state.filters.copyWith(page: state.filters.page + 1));
    await fetch(reset: false);
  }

  void applyFilters(TransactionFilters filters, {String? dateLabel, bool clearDateLabel = false}) {
    state = state.copyWith(
      filters: filters,
      dateLabel: dateLabel,
      clearDateLabel: clearDateLabel,
    );
    fetch();
  }

  /// Creates a manual transaction, then reloads the list so it appears in the
  /// correct position for the active filters/sort.
  ///
  /// Returns null on success, or an error message on failure.
  Future<String?> createTransaction({
    required String merchant,
    required int amount,
    required DateTime date,
    DateTime? budgetDate,
    String? categoryId,
    String? notes,
  }) async {
    try {
      await ApiClient.instance.post(
        ApiEndpoints.transactions,
        data: {
          'merchant': merchant,
          'amount': amount,
          'transactionDate': date.toIso8601String(),
          if (budgetDate != null) 'budgetDate': budgetDate.toIso8601String(),
          if (categoryId != null) 'categoryId': categoryId,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );
      await fetch();
      _invalidateOtherProviders();
      return null;
    } catch (e) {
      return extractApiError(e);
    }
  }

  /// Permanently deletes a transaction and removes it from the list,
  /// adjusting the running totals.
  ///
  /// Returns null on success, or an error message on failure.
  Future<String?> deleteTransaction(String id) async {
    try {
      await ApiClient.instance.delete(ApiEndpoints.transactionById(id));

      TransactionModel? removed;
      final remaining = <TransactionModel>[];
      for (final tx in state.transactions) {
        if (tx.id == id) {
          removed = tx;
        } else {
          remaining.add(tx);
        }
      }

      // Only non-ignored transactions contribute to totalAmount.
      final amountDiff =
          (removed != null && !removed.isIgnored) ? removed.amount : 0;

      state = state.copyWith(
        transactions: remaining,
        total: removed != null && state.total > 0 ? state.total - 1 : state.total,
        totalAmount: state.totalAmount - amountDiff,
      );
      _invalidateOtherProviders();
      return null;
    } catch (e) {
      state = state.copyWith(error: extractApiError(e));
      return extractApiError(e);
    }
  }

  /// Updates a transaction (ignore toggle / category change / amount edit / date edit / budget period edit).
  ///
  /// Returns null on success, or an error message on failure.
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
    try {
      final body = <String, dynamic>{};
      // clearCategory explicitly sends null to API to remove the category
      if (clearCategory) {
        body['categoryId'] = null;
      } else if (categoryId != null) {
        body['categoryId'] = categoryId;
      }
      if (isIgnored != null) body['isIgnored'] = isIgnored;
      if (amount != null) body['amount'] = amount;
      if (transactionDate != null) {
        body['transactionDate'] = transactionDate.toIso8601String();
      }
      if (clearBudgetDate) {
        body['budgetDate'] = null;
      } else if (budgetDate != null) {
        body['budgetDate'] = budgetDate.toIso8601String();
      }

      await ApiClient.instance.patch(
        ApiEndpoints.transactionById(id),
        data: body,
      );

      if (transactionDate != null || budgetDate != null || clearBudgetDate) {
        // Reload list so sort order, sticky week headers, and date filters stay accurate.
        await fetch();
        _invalidateOtherProviders();
        return null;
      }

      // Update locally for immediate, correct UI feedback
      int totalAmountDiff = 0;
      final updated = state.transactions.map((tx) {
        if (tx.id != id) return tx;

        final oldAmount = tx.amount;
        final oldIgnored = tx.isIgnored;
        final newAmount = amount ?? oldAmount;
        final newIgnored = isIgnored ?? oldIgnored;

        // If ignored status changed
        if (oldIgnored != newIgnored) {
          if (newIgnored) {
            // Became ignored, subtract its amount (either old or new)
            totalAmountDiff -= oldAmount;
          } else {
            // Became active, add its amount
            totalAmountDiff += newAmount;
          }
        } else if (!newIgnored) {
          // If both are active, add the difference in amount
          totalAmountDiff += (newAmount - oldAmount);
        }

        return tx.copyWith(
          isIgnored: isIgnored ?? tx.isIgnored,
          categoryId: categoryId,
          categoryName: categoryName,
          categoryColor: categoryColor,
          clearCategory: clearCategory,
          amount: amount ?? tx.amount,
        );
      }).toList();

      state = state.copyWith(
        transactions: updated,
        totalAmount: state.totalAmount + totalAmountDiff,
      );
      _invalidateOtherProviders();
      return null;
    } catch (e) {
      final err = extractApiError(e);
      state = state.copyWith(error: err);
      return err;
    }
  }

  /// Adds a split payment to a transaction.
  /// Returns null on success, or an error message on failure.
  Future<String?> addSplit(
    String transactionId, {
    required int amount,
    required String paidBy,
    String? notes,
  }) async {
    try {
      final response = await ApiClient.instance.post(
        ApiEndpoints.transactionSplits(transactionId),
        data: {
          'amount': amount,
          'paidBy': paidBy,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );
      final updatedTx = TransactionModel.fromJson(response.data as Map<String, dynamic>);
      _replaceTransaction(updatedTx);
      _invalidateOtherProviders();
      return null;
    } catch (e) {
      final err = extractApiError(e);
      state = state.copyWith(error: err);
      return err;
    }
  }

  /// Updates an existing split payment on a transaction.
  /// Returns null on success, or an error message on failure.
  Future<String?> updateSplit(
    String transactionId,
    String splitId, {
    int? amount,
    String? paidBy,
    String? notes,
  }) async {
    try {
      final response = await ApiClient.instance.patch(
        ApiEndpoints.transactionSplitById(transactionId, splitId),
        data: {
          if (amount != null) 'amount': amount,
          if (paidBy != null) 'paidBy': paidBy,
          if (notes != null) 'notes': notes,
        },
      );
      final updatedTx = TransactionModel.fromJson(response.data as Map<String, dynamic>);
      _replaceTransaction(updatedTx);
      _invalidateOtherProviders();
      return null;
    } catch (e) {
      final err = extractApiError(e);
      state = state.copyWith(error: err);
      return err;
    }
  }

  /// Deletes a split payment from a transaction.
  /// Returns null on success, or an error message on failure.
  Future<String?> deleteSplit(String transactionId, String splitId) async {
    try {
      final response = await ApiClient.instance.delete(
        ApiEndpoints.transactionSplitById(transactionId, splitId),
      );
      final updatedTx = TransactionModel.fromJson(response.data as Map<String, dynamic>);
      _replaceTransaction(updatedTx);
      _invalidateOtherProviders();
      return null;
    } catch (e) {
      final err = extractApiError(e);
      state = state.copyWith(error: err);
      return err;
    }
  }

  void _replaceTransaction(TransactionModel updatedTx) {
    int netDiff = 0;
    final updatedList = state.transactions.map((tx) {
      if (tx.id != updatedTx.id) return tx;
      if (!tx.isIgnored) {
        netDiff = updatedTx.netAmount - tx.netAmount;
      }
      return updatedTx;
    }).toList();

    state = state.copyWith(
      transactions: updatedList,
      totalAmount: state.totalAmount + netDiff,
    );
  }

  void _invalidateOtherProviders() {
    if (_ref != null) {
      _ref!.invalidate(recentTransactionsProvider);
      _ref!.invalidate(budgetProvider);
      _ref!.invalidate(budgetChartProvider);
      _ref!.invalidate(dailySummaryProvider);
      _ref!.invalidate(dailyChartProvider);
      _ref!.invalidate(spendingSummaryProvider);
      _ref!.invalidate(travelAnalyticsProvider);
      _ref!.invalidate(calendarDailyProvider);
      _ref!.invalidate(calendarMonthlyProvider);
      _ref!.invalidate(calendarYearlyProvider);
    }
  }
}

final transactionProvider =
    StateNotifierProvider<TransactionNotifier, TransactionListState>(
  (ref) => TransactionNotifier(ref),
);

/// Recent transactions for dashboard
final recentTransactionsProvider = FutureProvider<List<TransactionModel>>((ref) async {
  final response = await ApiClient.instance.get(
    ApiEndpoints.transactionsRecent,
    queryParameters: {'limit': '5'},
  );
  final data = (response.data['data'] as List)
      .map((e) => TransactionModel.fromJson(e as Map<String, dynamic>))
      .toList();
  return data;
});
