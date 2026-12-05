import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'budgets_screen.dart';
import 'finance_transaction_sheet.dart';

/// Dedicated Category Budget Details screen styled with Charcoal + Champagne tokens.
class CategoryBudgetDetailsScreen extends ConsumerWidget {
  const CategoryBudgetDetailsScreen({
    super.key,
    required this.categoryId,
    required this.period,
    required this.anchorDate,
    required this.start,
    required this.end,
  });

  final int categoryId;
  final BudgetPeriod period;
  final DateTime anchorDate;
  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final prefs = ref.watch(appPreferencesProvider);
    final currencySymbol = prefs.currencySymbol;
    final categories = ref.watch(financeCategoriesProvider).value ?? [];
    final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];
    final allRows = ref.watch(financeAllTransactionsProvider).value ?? [];

    final category =
        categories.where((c) => c.id == categoryId).firstOrNull;

    if (category == null) {
      return Scaffold(
        backgroundColor: t.background,
        appBar: AppBar(title: const Text('Category Budget')),
        body: const Center(child: Text('Category not found.')),
      );
    }

    final periodType = FinanceRepository.toBudgetPeriodType(period);
    final periodKey = FinanceRepository.periodKeyFor(period, anchorDate);
    final allocated = allBudgets
            .where(
              (b) =>
                  b.categoryId == categoryId &&
                  b.periodType == periodType &&
                  b.periodKey == periodKey,
            )
            .firstOrNull
            ?.amount ??
        0.0;

    final categoryRows = allRows.where((row) {
      final tx = row.transaction;
      if (tx.categoryId != categoryId || tx.type != TransactionType.expense) {
        return false;
      }
      return !tx.transactionDate.isBefore(start) &&
          !tx.transactionDate.isAfter(end);
    }).toList();

    final spent = categoryRows.fold<double>(
      0.0,
      (sum, row) => sum + row.transaction.amount,
    );
    final remaining = allocated - spent;
    final hasBudget = allocated > 0;
    final isOver = hasBudget && spent > allocated;
    final progress = allocated <= 0
        ? (spent > 0 ? 1.0 : 0.0)
        : (spent / allocated).clamp(0.0, 1.0);

    final periodRangeLabel =
        '${DateFormat('dd-MMM-yyyy').format(start)} -> ${DateFormat('dd-MMM-yyyy').format(end)}';

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(
          category.name,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => showAddOrEditBudgetDialog(
              context,
              ref,
              period: period,
              anchorDate: anchorDate,
              initialCategory: category,
            ),
            child: Text(hasBudget ? 'Edit' : 'Set Budget'),
          ),
          if (hasBudget)
            IconButton(
              tooltip: 'Remove Budget',
              onPressed: () => _clearBudget(context, ref, category),
              icon: Icon(
                Icons.delete_outline,
                color: t.expense,
                size: 20,
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: isOver ? t.expense.withValues(alpha: 0.45) : t.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  periodRangeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasBudget
                      ? AppFormatters.currency(
                          allocated,
                          symbol: currencySymbol,
                        )
                      : 'No Budget Allocated',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: t.surfaceSecondary,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isOver ? t.expense : t.accent,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Spent',
                            style: TextStyle(
                              fontSize: 12,
                              color: t.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppFormatters.currency(
                              spent,
                              symbol: currencySymbol,
                            ),
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: t.expense,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasBudget)
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              isOver ? 'Over Budget' : 'Remaining',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: t.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppFormatters.currency(
                                isOver ? -remaining : remaining,
                                symbol: currencySymbol,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: isOver ? t.expense : t.income,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          Row(
            children: [
              Expanded(
                child: Text(
                  '${category.name} Transactions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => showTransactionEditorSheet(
                  context,
                  initialType: TransactionType.expense,
                  initialCategoryId: categoryId,
                  initialDate: _defaultDateForPeriod(),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Expense'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (categoryRows.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: t.border),
              ),
              child: Text(
                'No transactions recorded for this category in this period.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textSecondary),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: t.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < categoryRows.length; i++) ...[
                    InkWell(
                      onTap: () => showTransactionDetailsSheet(
                        context,
                        row: categoryRows[i],
                        currencySymbol: currencySymbol,
                        onDelete: () => _deleteTx(
                          context,
                          ref,
                          categoryRows[i].transaction,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    categoryRows[i].transaction.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: t.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppFormatters.shortDate(
                                      categoryRows[i]
                                          .transaction
                                          .transactionDate,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: t.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '- ${AppFormatters.currency(categoryRows[i].transaction.amount, symbol: currencySymbol)}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: t.expense,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (i < categoryRows.length - 1)
                      Divider(height: 1, color: t.border),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  DateTime _defaultDateForPeriod() {
    final now = DateTime.now();
    if (!now.isBefore(start) && !now.isAfter(end)) return now;
    return start;
  }

  Future<void> _clearBudget(
    BuildContext context,
    WidgetRef ref,
    FinanceCategory category,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Remove Budget?',
      message:
          'Remove the budget limit for "${category.name}" in this period?',
    );
    if (ok) {
      await ref.read(financeRepositoryProvider).setCategoryPeriodBudget(
            categoryId: category.id,
            period: period,
            anchorDate: anchorDate,
            amount: 0.0,
          );
    }
  }

  Future<void> _deleteTx(
    BuildContext context,
    WidgetRef ref,
    FinanceTransaction tx,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Transaction?',
      message: 'Remove "${tx.title}" from your ledger?',
    );
    if (ok) {
      await ref.read(financeRepositoryProvider).deleteTransaction(tx.id);
    }
  }
}
