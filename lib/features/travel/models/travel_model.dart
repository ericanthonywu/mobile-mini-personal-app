import 'package:expense_tracker/features/transactions/models/transaction_model.dart';

class TravelModeModel {
  final bool enabled;
  final String? tripName;
  final String? activatedAt;
  final String categoryId;
  final String categoryName;
  final String categoryColor;

  const TravelModeModel({
    required this.enabled,
    this.tripName,
    this.activatedAt,
    required this.categoryId,
    required this.categoryName,
    required this.categoryColor,
  });

  factory TravelModeModel.fromJson(Map<String, dynamic> json) {
    return TravelModeModel(
      enabled: json['enabled'] as bool? ?? false,
      tripName: json['tripName'] as String?,
      activatedAt: json['activatedAt'] as String?,
      categoryId: json['categoryId'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? 'Travel',
      categoryColor: json['categoryColor'] as String? ?? '#FF9F43',
    );
  }

  TravelModeModel copyWith({
    bool? enabled,
    String? tripName,
    bool clearTripName = false,
    String? activatedAt,
    bool clearActivatedAt = false,
  }) {
    return TravelModeModel(
      enabled: enabled ?? this.enabled,
      tripName: clearTripName ? null : (tripName ?? this.tripName),
      activatedAt: clearActivatedAt ? null : (activatedAt ?? this.activatedAt),
      categoryId: categoryId,
      categoryName: categoryName,
      categoryColor: categoryColor,
    );
  }
}

class TravelMonthBreakdown {
  final int month;
  final String monthName;
  final String shortName;
  final int totalSpent;
  final int transactionCount;
  final double percentage;

  const TravelMonthBreakdown({
    required this.month,
    required this.monthName,
    required this.shortName,
    required this.totalSpent,
    required this.transactionCount,
    required this.percentage,
  });

  factory TravelMonthBreakdown.fromJson(Map<String, dynamic> json) {
    return TravelMonthBreakdown(
      month: (json['month'] as num?)?.toInt() ?? 1,
      monthName: json['monthName'] as String? ?? '',
      shortName: json['shortName'] as String? ?? '',
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
      transactionCount: (json['transactionCount'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class TravelYearHistory {
  final int year;
  final int totalSpent;
  final int transactionCount;
  final int activeMonths;

  const TravelYearHistory({
    required this.year,
    required this.totalSpent,
    required this.transactionCount,
    required this.activeMonths,
  });

  factory TravelYearHistory.fromJson(Map<String, dynamic> json) {
    return TravelYearHistory(
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
      transactionCount: (json['transactionCount'] as num?)?.toInt() ?? 0,
      activeMonths: (json['activeMonths'] as num?)?.toInt() ?? 0,
    );
  }
}

class TravelPeakMonth {
  final int month;
  final String monthName;
  final String shortName;
  final int totalSpent;
  final int transactionCount;

  const TravelPeakMonth({
    required this.month,
    required this.monthName,
    required this.shortName,
    required this.totalSpent,
    required this.transactionCount,
  });

  factory TravelPeakMonth.fromJson(Map<String, dynamic> json) {
    return TravelPeakMonth(
      month: (json['month'] as num?)?.toInt() ?? 1,
      monthName: json['monthName'] as String? ?? '',
      shortName: json['shortName'] as String? ?? '',
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
      transactionCount: (json['transactionCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class TravelTopMerchant {
  final String merchant;
  final int totalSpent;
  final int count;

  const TravelTopMerchant({
    required this.merchant,
    required this.totalSpent,
    required this.count,
  });

  factory TravelTopMerchant.fromJson(Map<String, dynamic> json) {
    return TravelTopMerchant(
      merchant: json['merchant'] as String? ?? 'Unknown',
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class TravelAnalyticsModel {
  final String categoryId;
  final String categoryName;
  final String categoryColor;
  final bool travelModeEnabled;
  final String? tripName;
  final int currentYear;
  final int thisYearTotal;
  final int thisYearCount;
  final int thisYearActiveMonths;
  final double thisYearSharePercent;
  final int allTimeTotal;
  final int selectedYear;
  final int selectedYearTotal;
  final int selectedYearCount;
  final int activeMonthsCount;
  final int averagePerActiveMonth;
  final TravelPeakMonth? peakMonth;
  final List<TravelMonthBreakdown> monthlyBreakdown;
  final List<TravelYearHistory> yearlyHistory;
  final List<TravelTopMerchant> topMerchants;
  final List<TransactionModel> recentTransactions;

  const TravelAnalyticsModel({
    required this.categoryId,
    required this.categoryName,
    required this.categoryColor,
    required this.travelModeEnabled,
    this.tripName,
    required this.currentYear,
    required this.thisYearTotal,
    required this.thisYearCount,
    required this.thisYearActiveMonths,
    required this.thisYearSharePercent,
    required this.allTimeTotal,
    required this.selectedYear,
    required this.selectedYearTotal,
    required this.selectedYearCount,
    required this.activeMonthsCount,
    required this.averagePerActiveMonth,
    this.peakMonth,
    required this.monthlyBreakdown,
    required this.yearlyHistory,
    required this.topMerchants,
    required this.recentTransactions,
  });

  List<TravelMonthBreakdown> get activeMonths =>
      monthlyBreakdown.where((m) => m.totalSpent > 0).toList();

  factory TravelAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final category = json['category'] as Map<String, dynamic>? ?? {};
    final mode = json['travelMode'] as Map<String, dynamic>? ?? {};

    return TravelAnalyticsModel(
      categoryId: category['id'] as String? ?? '',
      categoryName: category['name'] as String? ?? 'Travel',
      categoryColor: category['color'] as String? ?? '#FF9F43',
      travelModeEnabled: mode['enabled'] as bool? ?? false,
      tripName: mode['tripName'] as String?,
      currentYear: (json['currentYear'] as num?)?.toInt() ?? DateTime.now().year,
      thisYearTotal: (json['thisYearTotal'] as num?)?.toInt() ?? 0,
      thisYearCount: (json['thisYearCount'] as num?)?.toInt() ?? 0,
      thisYearActiveMonths: (json['thisYearActiveMonths'] as num?)?.toInt() ?? 0,
      thisYearSharePercent: (json['thisYearSharePercent'] as num?)?.toDouble() ?? 0.0,
      allTimeTotal: (json['allTimeTotal'] as num?)?.toInt() ?? 0,
      selectedYear: (json['selectedYear'] as num?)?.toInt() ?? DateTime.now().year,
      selectedYearTotal: (json['selectedYearTotal'] as num?)?.toInt() ?? 0,
      selectedYearCount: (json['selectedYearCount'] as num?)?.toInt() ?? 0,
      activeMonthsCount: (json['activeMonthsCount'] as num?)?.toInt() ?? 0,
      averagePerActiveMonth: (json['averagePerActiveMonth'] as num?)?.toInt() ?? 0,
      peakMonth: json['peakMonth'] != null
          ? TravelPeakMonth.fromJson(json['peakMonth'] as Map<String, dynamic>)
          : null,
      monthlyBreakdown: (json['monthlyBreakdown'] as List?)
              ?.map((e) => TravelMonthBreakdown.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      yearlyHistory: (json['yearlyHistory'] as List?)
              ?.map((e) => TravelYearHistory.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      topMerchants: (json['topMerchants'] as List?)
              ?.map((e) => TravelTopMerchant.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      recentTransactions: (json['recentTransactions'] as List?)
              ?.map((e) => TransactionModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
