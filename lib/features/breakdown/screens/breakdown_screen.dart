import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/breakdown/models/breakdown_model.dart';
import 'package:expense_tracker/features/breakdown/models/ai_summary_model.dart';
import 'package:expense_tracker/features/breakdown/providers/breakdown_provider.dart';
import 'package:expense_tracker/features/transactions/providers/transaction_provider.dart';
import 'package:expense_tracker/shared/widgets/app_error_widget.dart';
import 'package:expense_tracker/shared/widgets/app_skeleton.dart';
import 'package:expense_tracker/shared/widgets/app_snackbar.dart';

class BreakdownScreen extends ConsumerStatefulWidget {
  const BreakdownScreen({super.key});

  @override
  ConsumerState<BreakdownScreen> createState() => _BreakdownScreenState();
}

class _BreakdownScreenState extends ConsumerState<BreakdownScreen> {
  int _touchedIndex = -1;
  bool _isSummaryExpanded = false;

  final List<({String key, String label})> _periods = const [
    (key: 'week', label: 'This Week'),
    (key: 'month', label: 'This Month'),
    (key: 'last_month', label: 'Last Month'),
    (key: '3_months', label: '3 Months'),
    (key: 'all', label: 'All Time'),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedPeriod = ref.watch(selectedBreakdownPeriodProvider);
    final breakdownAsync = ref.watch(categoryBreakdownProvider(selectedPeriod));
    final aiSummaryAsync = ref.watch(aiSummaryProvider(selectedPeriod));
    final aiCatState = ref.watch(aiCategorizationProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Expense Breakdown',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Category Distribution & Insights',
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
                : const Icon(
                    Icons.category_rounded,
                    color: AppColors.primaryLight,
                  ),
            onPressed: aiCatState.isCategorizing
                ? null
                : () => _handleAiCategorizeAll(context),
          ),
          IconButton(
            tooltip: 'Refresh breakdown',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(categoryBreakdownProvider(selectedPeriod));
              ref.invalidate(aiSummaryProvider(selectedPeriod));
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryLight,
        backgroundColor: AppColors.surface,
        onRefresh: () async {
          ref.invalidate(categoryBreakdownProvider(selectedPeriod));
          ref.invalidate(aiSummaryProvider(selectedPeriod));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: _buildPeriodSelector(selectedPeriod),
            ),
            if (aiCatState.successMessage != null ||
                aiCatState.errorMessage != null)
              SliverToBoxAdapter(
                child: _buildActionFeedbackBanner(aiCatState),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: _buildSummaryCard(aiSummaryAsync, selectedPeriod),
              ),
            ),
            breakdownAsync.when(
              loading: () => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: AppSkeleton(
                    height: 340,
                    borderRadius: AppTokens.radiusLg,
                  ),
                ),
              ),
              error: (err, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppErrorWidget(
                    error: err,
                    label: 'Could not load category breakdown.',
                    onRetry: () => ref.invalidate(
                      categoryBreakdownProvider(selectedPeriod),
                    ),
                  ),
                ),
              ),
              data: (data) => _buildBreakdownContent(data),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 32 + MediaQuery.of(context).padding.bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodSelector(String currentPeriod) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: _periods.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppTokens.spaceSm),
        itemBuilder: (context, index) {
          final p = _periods[index];
          final isSelected = p.key == currentPeriod;
          return Semantics(
            button: true,
            selected: isSelected,
            label: '${p.label} breakdown period',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(selectedBreakdownPeriodProvider.notifier).state =
                      p.key;
                },
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                child: AnimatedContainer(
                  duration: AppTokens.durationOf(context, AppTokens.motionFast),
                  constraints: const BoxConstraints(
                    minHeight: AppTokens.minTapTarget,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(
                      color:
                          isSelected ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    p.label,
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
        },
      ),
    );
  }

  Widget _buildActionFeedbackBanner(AiCategorizationState state) {
    final isError = state.errorMessage != null;
    final message = isError ? state.errorMessage! : state.successMessage!;
    final toneColor = isError ? AppColors.error : AppColors.success;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: toneColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: toneColor.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
            color: toneColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: toneColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    AsyncValue<AiExpenseSummaryResponse> aiAsync,
    String selectedPeriod,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      child: aiAsync.when(
        loading: () => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insights_rounded,
                  color: AppColors.primaryLight,
                  size: 18,
                ),
                SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: Text(
                    'Summarizing spending for this period...',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: AppTokens.spaceMd),
            AppSkeleton(height: 54, borderRadius: AppTokens.radiusSm),
          ],
        ),
        error: (err, _) => Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              color: AppColors.warning,
              size: 20,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Spending summary is unavailable for this period.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(aiSummaryProvider(selectedPeriod)),
              child: const Text('Try Again'),
            ),
          ],
        ),
        data: (resp) {
          final ai = resp.ai;
          final (badgeColor, badgeText, badgeIcon) = switch (ai.healthScore) {
            'critical' => (
                AppColors.error,
                'Over Budget',
                Icons.warning_amber_rounded,
              ),
            'caution' => (
                AppColors.warning,
                'Watch Spending',
                Icons.error_outline_rounded,
              ),
            _ => (
                AppColors.success,
                'On Track',
                Icons.check_circle_outline_rounded,
              ),
          };

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.insights_rounded,
                          size: 18,
                          color: AppColors.primaryLight,
                        ),
                        SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: Text(
                            'Spending Insights',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: badgeColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 13, color: badgeColor),
                        const SizedBox(width: 5),
                        Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: badgeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceMd),

              Text(
                ai.summary,
                maxLines: _isSummaryExpanded ? null : 3,
                overflow: _isSummaryExpanded ? null : TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                    ),
              ),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _isSummaryExpanded = !_isSummaryExpanded;
                    });
                  },
                  child: Text(_isSummaryExpanded ? 'Show Less' : 'Read Full Summary'),
                ),
              ),

              if (ai.keyInsights.isNotEmpty) ...[
                const Text(
                  'Key Highlights',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                ...ai.keyInsights.map(
                  (insight) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(
                            Icons.trending_up_rounded,
                            size: 15,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: Text(
                            insight,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              if (_isSummaryExpanded && ai.recommendations.isNotEmpty) ...[
                const Divider(color: AppColors.divider, height: 22),
                const Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 15,
                      color: AppColors.warning,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Saving Tips',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm),
                ...ai.recommendations.map(
                  (tip) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: Text(
                            tip,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: AppTokens.spaceMd),

              // Advisor CTA bar (44pt+ touch target)
              Semantics(
                button: true,
                label: 'Open Spending Advisor chat',
                child: InkWell(
                  onTap: () => context.push('/ai-advisor-chat'),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: AppTokens.minTapTarget,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(
                        color: AppColors.primaryLight.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 16,
                          color: AppColors.primaryLight,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Ask Spending Advisor',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryLight,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.primaryLight,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Quick prompt chips (no decorative emojis, >= 40pt touch height)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildAdvisorQuickChip(
                      'Save on Food?',
                      'How can I reduce my Food spending this month?',
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    _buildAdvisorQuickChip(
                      'Budget Check',
                      'Is my spending this month still safely within budget?',
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    _buildAdvisorQuickChip(
                      'Top Merchants',
                      'Which merchants am I spending the most at?',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAdvisorQuickChip(String label, String question) {
    return Semantics(
      button: true,
      label: 'Ask advisor: $label',
      child: InkWell(
        onTap: () => context.push('/ai-advisor-chat', extra: question),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(color: AppColors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBreakdownContent(CategoryBreakdownResponse data) {
    if (data.categories.isEmpty && data.totalSpent == 0) {
      return SliverToBoxAdapter(
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          alignment: Alignment.center,
          child: Column(
            children: [
              const Icon(
                Icons.pie_chart_outline_rounded,
                size: 44,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              const Text(
                'No transactions in this period',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Try switching to a broader period or syncing your BCA emails on Dashboard.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              OutlinedButton(
                onPressed: () {
                  ref.read(selectedBreakdownPeriodProvider.notifier).state =
                      'all';
                },
                child: const Text('View All Time'),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        if (data.uncategorizedCount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: _buildUncategorizedAlert(data),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: _buildChartCard(data),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: _buildRankedCategoryList(data),
        ),
        if (data.topMerchants.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _buildTopMerchantsCard(data.topMerchants),
          ),
      ]),
    );
  }

  Widget _buildUncategorizedAlert(CategoryBreakdownResponse data) {
    final aiState = ref.watch(aiCategorizationProvider);

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.help_outline_rounded,
                  color: AppColors.warning,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${data.uncategorizedCount} Uncategorized ${data.uncategorizedCount == 1 ? 'Transaction' : 'Transactions'}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total: ${CurrencyFormatter.format(data.uncategorizedSpent)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.warning,
                foregroundColor: AppColors.onWarning,
                minimumSize: const Size(double.infinity, 46),
              ),
              onPressed: aiState.isCategorizing
                  ? null
                  : () => _handleAiCategorizeAll(context),
              icon: aiState.isCategorizing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.onWarning,
                      ),
                    )
                  : const Icon(Icons.category_rounded, size: 18),
              label: Text(
                aiState.isCategorizing
                    ? 'Categorizing...'
                    : 'Auto-Categorize All',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard(CategoryBreakdownResponse data) {
    final activeItem =
        (_touchedIndex >= 0 && _touchedIndex < data.categories.length)
            ? data.categories[_touchedIndex]
            : null;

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
              const Expanded(
                child: Text(
                  'Where Your Money Went',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Text(
                data.label,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceXl),

          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, pieTouchResponse) {
                        setState(() {
                          if (!event.isInterestedForInteractions ||
                              pieTouchResponse == null ||
                              pieTouchResponse.touchedSection == null) {
                            _touchedIndex = -1;
                            return;
                          }
                          _touchedIndex = pieTouchResponse
                              .touchedSection!.touchedSectionIndex;
                        });
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    sectionsSpace: 3,
                    centerSpaceRadius: 66,
                    sections: List.generate(data.categories.length, (i) {
                      final cat = data.categories[i];
                      final isTouched = i == _touchedIndex;
                      final radius = isTouched ? 36.0 : 28.0;

                      return PieChartSectionData(
                        color: cat.color,
                        value: cat.totalAmount.toDouble(),
                        title: isTouched ? '${cat.percentage}%' : '',
                        radius: radius,
                        titleStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.contrastTextFor(cat.color),
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      );
                    }),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activeItem != null
                          ? activeItem.categoryName
                          : 'Total Spent',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.compact(
                        activeItem != null
                            ? activeItem.totalAmount
                            : data.totalSpent,
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.4,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    if (activeItem != null)
                      Text(
                        '${activeItem.percentage}% · ${activeItem.transactionCount} tx',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppTokens.spaceLg),

          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: data.categories.map((c) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: c.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${c.categoryName} (${c.percentage}%)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRankedCategoryList(CategoryBreakdownResponse data) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Category Ranking',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Text(
                '${data.categories.length} ${data.categories.length == 1 ? 'Category' : 'Categories'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: data.categories.length,
            separatorBuilder: (_, __) => const Divider(
              color: AppColors.divider,
              height: 22,
            ),
            itemBuilder: (context, index) {
              final cat = data.categories[index];
              final rank = index + 1;

              return Semantics(
                button: true,
                label: 'Inspect ${cat.categoryName} breakdown',
                child: InkWell(
                  onTap: () => _showCategoryTransactionsSheet(context, cat),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceVariant,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '$rank',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                  fontFeatures: AppTokens.tabularFigures,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: cat.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cat.categoryName,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${cat.transactionCount} tx · Avg ${CurrencyFormatter.compact(cat.averageAmount)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                      fontFeatures: AppTokens.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  CurrencyFormatter.format(cat.totalAmount),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${cat.percentage}%',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (cat.percentage / 100).clamp(0.0, 1.0),
                            backgroundColor: AppColors.surfaceVariant,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(cat.color),
                            minHeight: 6,
                          ),
                        ),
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

  Widget _buildTopMerchantsCard(List<TopMerchantItem> merchants) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.storefront_rounded,
                color: AppColors.secondary,
                size: 18,
              ),
              SizedBox(width: AppTokens.spaceSm),
              Text(
                'Top Merchants',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          ...merchants.asMap().entries.map((entry) {
            final idx = entry.key;
            final m = entry.value;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '#${idx + 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.merchant,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${m.count} ${m.count == 1 ? 'transaction' : 'transactions'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(m.totalSpent),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showCategoryTransactionsSheet(
    BuildContext context,
    CategoryBreakdownItem category,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusSheet),
        ),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceXl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: category.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        category.categoryName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            const Text(
                              'Total Spent',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                CurrencyFormatter.format(category.totalAmount),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  fontFeatures: AppTokens.tabularFigures,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppTokens.spaceSm),
                      Expanded(
                        child: Column(
                          children: [
                            const Text(
                              'Frequency',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${category.transactionCount}x',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppTokens.spaceSm),
                      Expanded(
                        child: Column(
                          children: [
                            const Text(
                              'Share',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${category.percentage}%',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryLight,
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceLg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ref.read(transactionProvider.notifier).applyFilters(
                            TransactionFilters(
                              categoryId: category.categoryId,
                            ),
                          );
                      // Navigate directly to Transactions with category filter applied
                      context.go('/transactions');
                    },
                    child: Text('Open ${category.categoryName} Transactions'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleAiCategorizeAll(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final count =
        await ref.read(aiCategorizationProvider.notifier).categorizeAll();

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
  }
}
