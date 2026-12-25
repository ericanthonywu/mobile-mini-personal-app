import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:expense_tracker/core/router/app_router.dart';
import 'package:expense_tracker/core/utils/widget_service.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/auth/providers/auth_provider.dart';
import 'package:expense_tracker/features/budget/providers/budget_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/alert_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_chart_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_summary_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/spending_summary_provider.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/features/categories/providers/category_provider.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load .env configuration
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('Could not load .env file: $e');
  }

  await initializeDateFormatting('en_US', null);
  await initializeDateFormatting('id_ID', null);
  await WidgetService.init();

  runApp(
    // Riverpod provider scope — wraps the entire app
    const ProviderScope(
      child: ExpenseTrackerApp(),
    ),
  );
}

class ExpenseTrackerApp extends ConsumerWidget {
  const ExpenseTrackerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Automatically invalidate all data providers when authentication succeeds
    // (e.g. re-entering PIN after 401 session expiry) so all screens refetch
    // fresh data immediately without requiring a manual pull-to-refresh.
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (previous?.status != AuthStatus.authenticated &&
          next.status == AuthStatus.authenticated) {
        ref.invalidate(budgetProvider);
        ref.invalidate(recentTransactionsProvider);
        ref.invalidate(budgetChartProvider);
        ref.invalidate(dailySummaryProvider);
        ref.invalidate(alertsProvider);
        ref.invalidate(dailyChartProvider);
        ref.invalidate(spendingSummaryProvider);
        ref.invalidate(transactionProvider);
        ref.invalidate(categoriesProvider);
        ref.invalidate(travelModeProvider);
        ref.invalidate(travelAnalyticsProvider);
      }
    });

    final router = ref.watch(appRouterProvider);

    return Container(
      // Dark background behind everything — prevents white flash
      // during iOS overscroll bounce at the native layer.
      color: AppColors.background,
      child: MaterialApp.router(
        title: "Eric's Expense Tracker",
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        routerConfig: router,
      ),
    );
  }
}
