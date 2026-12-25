import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/auth/providers/auth_provider.dart';
import 'package:expense_tracker/features/budget/providers/budget_provider.dart';
import 'package:expense_tracker/features/budget/models/budget_model.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/transaction_card.dart';
import 'package:expense_tracker/features/dashboard/widgets/expense_chart.dart';
import 'package:expense_tracker/features/dashboard/widgets/spending_summary_chart.dart';
import 'package:expense_tracker/features/dashboard/widgets/daily_spending_card.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_summary_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_snackbar.dart';
import 'package:expense_tracker/features/dashboard/providers/alert_provider.dart';
import 'package:expense_tracker/features/dashboard/widgets/alert_banner.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/features/dashboard/providers/daily_chart_provider.dart';
import 'package:expense_tracker/features/dashboard/providers/spending_summary_provider.dart';
import 'package:expense_tracker/features/breakdown/providers/breakdown_provider.dart';
import 'package:expense_tracker/features/travel/providers/travel_provider.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with AutomaticKeepAliveClientMixin {
  DateTime? _lastSyncedAt;

  @override
  bool get wantKeepAlive => true;

  Future<void> _refreshAll() async {
    HapticFeedback.mediumImpact();
    ref.invalidate(budgetProvider);
    ref.invalidate(recentTransactionsProvider);
    ref.invalidate(budgetChartProvider);
    ref.invalidate(dailySummaryProvider);
    ref.invalidate(alertsProvider);
    ref.invalidate(dailyChartProvider);
    ref.invalidate(spendingSummaryProvider);
    setState(() {
      _lastSyncedAt = DateTime.now();
    });
    await Future.delayed(const Duration(milliseconds: 350));
  }

  void _navigateToTransactions(
    BuildContext context,
    DateTime from,
    DateTime to,
    String label, {
    String dateBasis = 'transaction',
  }) {
    HapticFeedback.selectionClick();
    final notifier = ref.read(transactionProvider.notifier);
    final currentFilters = ref.read(transactionProvider).filters;
    notifier.applyFilters(
      currentFilters.copyWith(
        dateFrom: from,
        dateTo: to,
        dateBasis: dateBasis,
        isIgnored: false,
      ),
      dateLabel: label,
    );
    context.go('/transactions');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final budgetAsync = ref.watch(budgetProvider);
    final recentAsync = ref.watch(recentTransactionsProvider);
    final chartAsync = ref.watch(budgetChartProvider);
    final pollState = ref.watch(pollProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primaryLight,
        backgroundColor: AppColors.surface,
        onRefresh: _refreshAll,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            _buildAppBar(context, ref),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Parse-failure alerts
                  ref.watch(alertsProvider).when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (alerts) => alerts.isEmpty
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppTokens.spaceLg,
                                ),
                                child: AlertBanner(alerts: alerts),
                              ),
                      ),

                  // 1. Focal Hero: Budget Posture (Weekly hero + Month & CC Bill pair)
                  budgetAsync.when(
                    loading: () => _buildBudgetSkeleton(),
                    error: (e, _) => AppErrorWidget(
                      error: e,
                      onRetry: () => ref.invalidate(budgetProvider),
                    ),
                    data: (budget) => Column(
                      children: [
                        _TappableSurface(
                          onTap: () => _navigateToTransactions(
                            context,
                            budget.week.start,
                            budget.week.end,
                            'This Week',
                            dateBasis: 'budget',
                          ),
                          child: _WeeklyHeroBudgetCard(period: budget.week),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        _buildSecondaryBudgetsRow(context, budget),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceXxl),

                  // 2. Today's Activity
                  _TappableSurface(
                    onTap: () {
                      final now =
                          DateTime.now().toUtc().add(const Duration(hours: 7));
                      final todayStart =
                          DateTime(now.year, now.month, now.day, 0, 0, 0);
                      final todayEnd = DateTime(
                          now.year, now.month, now.day, 23, 59, 59, 999);
                      _navigateToTransactions(
                          context, todayStart, todayEnd, 'Today');
                    },
                    child: const DailySpendingCard(),
                  ),
                  const SizedBox(height: AppTokens.spaceXxl),

                  // 3. Recent Transactions Ledger
                  _SectionHeader(
                    title: 'Recent Transactions',
                    actionLabel: 'All Transactions',
                    onAction: () {
                      HapticFeedback.selectionClick();
                      context.go('/transactions');
                    },
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  recentAsync.when(
                    loading: () => Column(
                      children: List.generate(
                        3,
                        (_) => const SkeletonTransactionTile(),
                      ),
                    ),
                    error: (e, _) => AppErrorWidget(
                      error: e,
                      onRetry: () => ref.invalidate(recentTransactionsProvider),
                    ),
                    data: (txs) => txs.isEmpty
                        ? const _EmptyState()
                        : Column(
                            children: txs
                                .map(
                                  (tx) => TransactionCard(
                                    transaction: tx,
                                    onIgnoreToggle: null,
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                  const SizedBox(height: AppTokens.spaceXxl),

                  // 4. Category Breakdown Snapshot
                  _buildCategoryBreakdownPreview(context, ref),
                  const SizedBox(height: AppTokens.spaceXxl),

                  // 5. Spending Analytics Charts
                  chartAsync.when(
                    loading: () => const SkeletonBox(
                      height: 280,
                      borderRadius: AppTokens.radiusLg,
                    ),
                    error: (e, _) => AppErrorWidget(
                      error: e,
                      label: 'Could not load cumulative spend chart.',
                      onRetry: () => ref.invalidate(budgetChartProvider),
                    ),
                    data: (chart) => ExpenseChart(chart: chart),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  const SpendingSummaryChart(),
                ]),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _SyncFab(
        pollState: pollState,
        ref: ref,
        onSyncComplete: () {
          setState(() {
            _lastSyncedAt = DateTime.now();
          });
        },
      ),
    );
  }

  SliverAppBar _buildAppBar(BuildContext context, WidgetRef ref) {
    final nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final subtitleText = _lastSyncedAt != null
        ? 'Synced at ${DateFormat('HH:mm').format(_lastSyncedAt!)}'
        : DateFormat('EEEE, d MMM yyyy').format(nowWib);

    return SliverAppBar(
      pinned: true,
      centerTitle: false,
      backgroundColor: AppColors.background,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BCA Ledger',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            subtitleText,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(
            Icons.logout_rounded,
            color: AppColors.textSecondary,
            size: 20,
          ),
          onPressed: () {
            HapticFeedback.lightImpact();
            ref.read(authProvider.notifier).logout();
          },
          tooltip: 'Log Out',
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildSecondaryBudgetsRow(
    BuildContext context,
    BudgetSummaryModel budget,
  ) {
    final monthCard = _TappableSurface(
      onTap: () => _navigateToTransactions(
        context,
        budget.month.start,
        budget.month.end,
        'This Month',
        dateBasis: 'budget',
      ),
      child: _CompactBudgetTile(
        title: 'This Month',
        subtitle: budget.month.ignoredAmount > 0
            ? 'Excl. ${CurrencyFormatter.compact(budget.month.ignoredAmount)} ignored'
            : 'Monthly budget',
        spent: budget.month.realSpent,
        budget: budget.month.budget,
        percentUsed: budget.month.percentUsed,
        isOverBudget: budget.month.isOverBudget,
        accentColor: AppColors.primaryLight,
      ),
    );

    if (budget.creditCard == null) {
      return monthCard;
    }

    final cc = budget.creditCard!;
    final ccCard = _TappableSurface(
      onTap: () => _navigateToTransactions(
        context,
        cc.start,
        cc.end,
        'Credit Card Bill (${cc.cycleLabel ?? ''})',
      ),
      child: _CompactBudgetTile(
        title: 'BCA Statement',
        subtitle: cc.cycleLabel ?? '4th to 3rd',
        spent: cc.totalSpent,
        budget: cc.budget,
        percentUsed: cc.percentUsed,
        isOverBudget: cc.isOverBudget,
        accentColor: AppColors.secondary,
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: monthCard),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(child: ccCard),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownPreview(BuildContext context, WidgetRef ref) {
    final breakdownAsync = ref.watch(categoryBreakdownProvider('month'));
    final aiSummaryAsync = ref.watch(aiSummaryProvider('month'));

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
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.donut_large_rounded,
                      size: 18,
                      color: AppColors.primaryLight,
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    Expanded(
                      child: Text(
                        'Category Breakdown',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              aiSummaryAsync.maybeWhen(
                data: (resp) {
                  final (color, text) = switch (resp.ai.healthScore) {
                    'critical' => (AppColors.error, 'Over Budget'),
                    'caution' => (AppColors.warning, 'Caution'),
                    _ => (AppColors.success, 'On Track'),
                  };
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(color: color.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          breakdownAsync.when(
            loading: () => const AppSkeleton(
              height: 72,
              borderRadius: AppTokens.radiusSm,
            ),
            error: (e, _) => AppErrorWidget(
              error: e,
              label: 'Could not load category summary.',
              onRetry: () => ref.invalidate(categoryBreakdownProvider('month')),
            ),
            data: (data) {
              if (data.categories.isEmpty) {
                return Text(
                  'No transactions categorized this month yet.',
                  style: Theme.of(context).textTheme.bodySmall,
                );
              }
              final topCategories = data.categories.take(3).toList();
              return Column(
                children: topCategories
                    .map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: c.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                c.categoryName,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w500),
                              ),
                            ),
                            Text(
                              '${c.percentage}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              CurrencyFormatter.compact(c.totalAmount),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                context.go('/breakdown');
              },
              child: const Text('Open Breakdown'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetSkeleton() {
    return const Column(
      children: [
        SkeletonBox(height: 156, borderRadius: AppTokens.radiusLg),
        SizedBox(height: AppTokens.spaceMd),
        Row(
          children: [
            Expanded(
              child: SkeletonBox(height: 118, borderRadius: AppTokens.radiusLg),
            ),
            SizedBox(width: AppTokens.spaceMd),
            Expanded(
              child: SkeletonBox(height: 118, borderRadius: AppTokens.radiusLg),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Primary focal card on the Dashboard: Weekly spending posture.
class _WeeklyHeroBudgetCard extends StatelessWidget {
  final BudgetPeriod period;

  const _WeeklyHeroBudgetCard({required this.period});

  Color get _statusColor {
    if (period.isOverBudget) return AppColors.error;
    if (period.percentUsed >= 80) return AppColors.warning;
    return AppColors.primaryLight;
  }

  @override
  Widget build(BuildContext context) {
    final barDuration = AppTokens.durationOf(context, AppTokens.motionSlow);

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(
          color: period.isOverBudget
              ? AppColors.error.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'This Week',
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
                  color: _statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: _statusColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  '${period.percentUsed}% used',
                  style: TextStyle(
                    color: _statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            CurrencyFormatter.format(period.realSpent),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'of ${CurrencyFormatter.format(period.budget)} weekly limit',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: AppTokens.spaceLg),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: 0,
                end: (period.percentUsed / 100).clamp(0.0, 1.0),
              ),
              duration: barDuration,
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: AppColors.surfaceVariant,
                valueColor: AlwaysStoppedAnimation(_statusColor),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                period.isOverBudget
                    ? 'Over by ${CurrencyFormatter.format(period.realSpent - period.budget)}'
                    : '${CurrencyFormatter.format(period.remaining)} left',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _statusColor,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
              ),
              if (period.ignoredAmount > 0)
                Text(
                  'Ignored: ${CurrencyFormatter.compact(period.ignoredAmount)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Secondary compact ledger tile for Monthly Budget and BCA Billing Cycle.
class _CompactBudgetTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final int spent;
  final int budget;
  final int percentUsed;
  final bool isOverBudget;
  final Color accentColor;

  const _CompactBudgetTile({
    required this.title,
    required this.subtitle,
    required this.spent,
    required this.budget,
    required this.percentUsed,
    required this.isOverBudget,
    required this.accentColor,
  });

  Color get _barColor {
    if (isOverBudget) return AppColors.error;
    if (percentUsed >= 80) return AppColors.warning;
    return accentColor;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(
          color: isOverBudget
              ? AppColors.error.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Text(
                '$percentUsed%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _barColor,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            CurrencyFormatter.compact(spent),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            'Limit ${CurrencyFormatter.compact(budget)}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontFeatures: AppTokens.tabularFigures,
                ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (percentUsed / 100).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation(_barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _SyncFab extends StatelessWidget {
  final PollState pollState;
  final WidgetRef ref;
  final VoidCallback onSyncComplete;

  const _SyncFab({
    required this.pollState,
    required this.ref,
    required this.onSyncComplete,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      tooltip: pollState.isPolling ? 'Syncing BCA emails...' : 'Sync BCA emails',
      onPressed: pollState.isPolling
          ? null
          : () async {
              HapticFeedback.mediumImpact();
              await ref.read(pollProvider.notifier).triggerPoll();
              final state = ref.read(pollProvider);
              if (!context.mounted) return;
              if (state.error != null) {
                AppSnackBar.show(
                  context,
                  state.error!,
                  tone: AppSnackBarTone.error,
                );
              } else {
                AppSnackBar.show(
                  context,
                  state.lastMessage ?? 'BCA email sync completed',
                  tone: AppSnackBarTone.success,
                );
                ref.invalidate(budgetProvider);
                ref.invalidate(recentTransactionsProvider);
                ref.invalidate(budgetChartProvider);
                ref.invalidate(dailySummaryProvider);
                ref.invalidate(alertsProvider);
                ref.invalidate(dailyChartProvider);
                ref.invalidate(spendingSummaryProvider);
                ref.read(travelModeProvider.notifier).load();
                ref.invalidate(travelAnalyticsProvider);
                onSyncComplete();
              }
            },
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      elevation: 2,
      shape: const CircleBorder(),
      child: pollState.isPolling
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: AppColors.onPrimary,
                strokeWidth: 2.5,
              ),
            )
          : const Icon(Icons.sync_rounded, color: AppColors.onPrimary, size: 24),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 36,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            'No transactions yet',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap the sync button below to import BCA notification emails.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _TappableSurface extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  const _TappableSurface({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              splashColor: AppColors.primaryLight.withValues(alpha: 0.08),
              highlightColor: AppColors.surfaceHighlight.withValues(alpha: 0.25),
            ),
          ),
        ),
      ],
    );
  }
}
