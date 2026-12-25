import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/core/utils/date_formatter.dart';
import 'package:expense_tracker/features/transactions/models/transaction_model.dart';

/// Reusable transaction ledger card.
/// Enforces PlusJakartaSans (zero Inter fallback), >=12sp legible type,
/// tabular Rupiah figures, WCAG AA contrast, and accessible tap targets.
class TransactionCard extends StatelessWidget {
  final TransactionModel transaction;
  final bool showIgnoreSlide;
  final bool showNotes;
  final void Function(bool isIgnored)? onIgnoreToggle;
  final VoidCallback? onCategoryTap;
  final VoidCallback? onAmountTap;
  final VoidCallback? onDateTap;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onAiCategorize;

  const TransactionCard({
    super.key,
    required this.transaction,
    this.showIgnoreSlide = false,
    this.showNotes = false,
    this.onIgnoreToggle,
    this.onCategoryTap,
    this.onAmountTap,
    this.onDateTap,
    this.onTap,
    this.onDelete,
    this.onAiCategorize,
  });

  @override
  Widget build(BuildContext context) {
    final card = _buildCard(context);
    final hasIgnore = showIgnoreSlide && onIgnoreToggle != null;
    final hasDelete = onDelete != null;

    if (!hasIgnore && !hasDelete) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
        child: card,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      child: Slidable(
        key: ValueKey(transaction.id),
        endActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: hasIgnore && hasDelete ? 0.52 : 0.28,
          children: [
            if (hasIgnore)
              SlidableAction(
                onPressed: (_) => onIgnoreToggle!(!transaction.isIgnored),
                backgroundColor: transaction.isIgnored
                    ? AppColors.primary
                    : AppColors.surfaceHighlight,
                foregroundColor: transaction.isIgnored
                    ? AppColors.onPrimary
                    : AppColors.textPrimary,
                icon: transaction.isIgnored
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_outlined,
                label: transaction.isIgnored ? 'Restore' : 'Ignore',
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
            if (hasDelete)
              SlidableAction(
                onPressed: (_) => onDelete!(),
                backgroundColor: AppColors.errorFill,
                foregroundColor: AppColors.onError,
                icon: Icons.delete_outline_rounded,
                label: 'Delete',
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
          ],
        ),
        child: card,
      ),
    );
  }

  Widget _buildCard(BuildContext context) {
    final category = transaction.category;
    final isIgnored = transaction.isIgnored;
    final hasSplits = transaction.hasSplits;
    final dotColor = category?.colorValue ?? AppColors.textMuted;
    final fadeDuration = AppTokens.durationOf(context, AppTokens.motionFast);

    return AnimatedOpacity(
      duration: fadeDuration,
      opacity: isIgnored ? 0.62 : 1.0,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          side: BorderSide(
            color: isIgnored
                ? AppColors.border.withValues(alpha: 0.6)
                : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.primaryLight.withValues(alpha: 0.08),
          highlightColor: AppColors.surfaceVariant.withValues(alpha: 0.5),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceLg,
              vertical: AppTokens.spaceMd,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category indicator dot
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: dotColor.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: dotColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTokens.spaceMd),

                    // Merchant, metadata, notes
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transaction.merchant,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  decoration: isIgnored
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: isIgnored
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: AppTokens.spaceSm,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildCategoryChip(context, category?.name, dotColor),
                              if (category == null && onAiCategorize != null)
                                _buildAutoTagButton(context),
                              _buildDateLabel(context),
                              if (transaction.hasBudgetOverride)
                                _buildBudgetChip(context),
                            ],
                          ),
                          if (showNotes &&
                              transaction.notes.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => _showNotesSheet(context),
                              borderRadius:
                                  BorderRadius.circular(AppTokens.radiusSm),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.notes_rounded,
                                      size: 14,
                                      color: AppColors.textMuted,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        transaction.notes.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.spaceSm),

                    // Amount column (tappable when editable)
                    _buildAmountColumn(context, isIgnored, hasSplits),
                  ],
                ),

                // Split reconciliation strip
                if (hasSplits) ...[
                  const SizedBox(height: AppTokens.spaceMd),
                  _buildSplitStrip(context),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(
    BuildContext context,
    String? categoryName,
    Color dotColor,
  ) {
    final label = categoryName ?? 'Uncategorized';
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );

    if (onCategoryTap == null) return chip;

    return Semantics(
      button: true,
      label: 'Change category from $label',
      child: InkWell(
        onTap: onCategoryTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: chip),
        ),
      ),
    );
  }

  Widget _buildDateLabel(BuildContext context) {
    final label = DateFormatter.relativeWithTime(transaction.transactionDate);
    if (onDateTap == null) {
      return Text(
        label,
        style: Theme.of(context).textTheme.labelSmall,
      );
    }

    return Semantics(
      button: true,
      label: 'Edit transaction date from $label',
      child: InkWell(
        onTap: onDateTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.edit_calendar_rounded,
                  size: 13,
                  color: AppColors.primaryLight,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBudgetChip(BuildContext context) {
    // Safe: caller checks transaction.hasBudgetOverride which ensures budgetDate != null.
    final budgetDate = transaction.budgetDate!.toLocal();
    final label = 'Budget: ${DateFormatter.monthYearShort(budgetDate)}';
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.event_repeat_rounded,
            size: 12,
            color: AppColors.secondary,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.secondary,
              ),
            ),
          ),
        ],
      ),
    );

    if (onDateTap == null) return chip;

    return Semantics(
      button: true,
      label: 'Edit budget period',
      child: InkWell(
        onTap: onDateTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: chip),
        ),
      ),
    );
  }

  Widget _buildAutoTagButton(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Auto-categorize ${transaction.merchant}',
      child: InkWell(
        onTap: onAiCategorize,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(
              color: AppColors.primaryLight.withValues(alpha: 0.55),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.category_rounded,
                size: 13,
                color: AppColors.primaryLight,
              ),
              SizedBox(width: 4),
              Text(
                'Auto-tag',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryLight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAmountColumn(
    BuildContext context,
    bool isIgnored,
    bool hasSplits,
  ) {
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          CurrencyFormatter.format(transaction.netAmount),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: AppTokens.tabularFigures,
                color: isIgnored
                    ? AppColors.textSecondary
                    : (hasSplits && transaction.netAmount == 0
                        ? AppColors.success
                        : AppColors.textPrimary),
                decoration: isIgnored ? TextDecoration.lineThrough : null,
              ),
        ),
        if (isIgnored)
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text(
              'Ignored',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
          ),
        if (onAmountTap != null && !isIgnored && !hasSplits)
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text(
              'Edit',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryLight,
              ),
            ),
          ),
      ],
    );

    if (onAmountTap == null) return column;

    return Semantics(
      button: true,
      label: 'Edit amount ${CurrencyFormatter.format(transaction.netAmount)}',
      child: InkWell(
        onTap: onAmountTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppTokens.minTapTarget,
            minWidth: AppTokens.minTapTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: column,
          ),
        ),
      ),
    );
  }

  Widget _buildSplitStrip(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(
          color: AppColors.secondary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.call_split_rounded,
                  size: 12,
                  color: AppColors.secondary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Split (${transaction.splits.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          Expanded(
            child: Text(
              'Bill: ${CurrencyFormatter.format(transaction.amount)}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontFeatures: AppTokens.tabularFigures,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          if (transaction.netAmount == 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Reimbursed',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.success,
                ),
              ),
            )
          else
            Text(
              '-${CurrencyFormatter.format(transaction.totalSplitAmount)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.success,
                fontFeatures: AppTokens.tabularFigures,
              ),
            ),
        ],
      ),
    );
  }

  void _showNotesSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusSheet),
        ),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.of(sheetCtx).padding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Notes', style: Theme.of(sheetCtx).textTheme.titleLarge),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close notes',
                  onPressed: () => Navigator.pop(sheetCtx),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              transaction.merchant,
              style: Theme.of(sheetCtx).textTheme.bodySmall,
            ),
            const SizedBox(height: AppTokens.spaceLg),
            Text(
              transaction.notes.trim(),
              style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
