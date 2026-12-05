import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'budgets_screen.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Dedicated Category Budget Details screen:
/// - Shows selected category's allocated budget, total spent, remaining budget, and progress
///   for the active [budgetPeriodProvider] (Monthly / Weekly / Yearly)
/// - Lists ONLY transactions belonging to that category within the selected period
/// - Supports opening/editing/deleting transactions and editing/deleting the budget
class CategoryBudgetDetailsScreen extends ConsumerWidget {
  const CategoryBudgetDetailsScreen({
    super.key,
    required this.categoryId,
  });

  final int categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final currencySymbol = prefs.currencySymbol;
    final period = ref.watch(budgetPeriodProvider);
    final range = period.range;
    final budgetOverview = ref.watch(financeBudgetOverviewProvider);
    final allRows = ref.watch(financeAllTransactionsProvider).value ?? [];

    final status = budgetOverview.categories
        .where((c) => c.category.id == categoryId)
        .firstOrNull;

    if (status == null) {
      return Scaffold(
        backgroundColor: MoneyDesignColors.offWhite,
        appBar: AppBar(title: const Text('Category Budget')),
        body: const Center(child: Text('Category not found.')),
      );
    }

    final categoryRows = allRows.where((row) {
      final tx = row.transaction;
      if (tx.categoryId != categoryId) return false;
      return !tx.transactionDate.isBefore(range.start) &&
          !tx.transactionDate.isAfter(range.end);
    }).toList();

    final hasBudget = status.allocated > 0;
    final isOver = status.isOverBudget;

    return Scaffold(
      backgroundColor: MoneyDesignColors.offWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          status.category.name,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: MoneyDesignColors.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: MoneyDesignColors.tealPrimary,
            ),
            onPressed: () =>
                showEditCategoryBudgetDialog(context, ref, status.category),
            child: Text(hasBudget ? 'Edit Budget' : 'Set Budget'),
          ),
          IconButton(
            tooltip: 'Delete / Clear Budget',
            onPressed: () async {
              final deletedCategory = await handleDeleteCategoryBudget(
                context,
                ref,
                status.category,
              );
              if (deletedCategory && context.mounted) {
                Navigator.pop(context);
              }
            },
            icon: const Icon(
              Icons.delete_outline,
              color: MoneyDesignColors.expenseRed,
              size: 20,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Budget Summary Card for this Category & Selected Period
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isOver
                    ? MoneyDesignColors.expenseRed.withValues(alpha: 0.4)
                    : MoneyDesignColors.borderGrey,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${period.formattedLabel} · ${hasBudget ? 'Allocated Budget' : 'No Budget Limit Set'}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.mutedText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasBudget
                      ? AppFormatters.currency(
                          status.allocated,
                          symbol: currencySymbol,
                        )
                      : 'Not set',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: status.progress,
                    minHeight: 7,
                    backgroundColor: MoneyDesignColors.offWhite,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isOver
                          ? MoneyDesignColors.expenseRed
                          : MoneyDesignColors.tealPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Spent',
                            style: TextStyle(
                              fontSize: 12,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppFormatters.currency(
                              status.spent,
                              symbol: currencySymbol,
                            ),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: MoneyDesignColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasBudget)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            isOver ? 'Over Budget' : 'Remaining',
                            style: const TextStyle(
                              fontSize: 12,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppFormatters.currency(
                              isOver ? -status.remaining : status.remaining,
                              symbol: currencySymbol,
                            ),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isOver
                                  ? MoneyDesignColors.expenseRed
                                  : MoneyDesignColors.incomeGreen,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: Text(
                  '${status.category.name} Transactions',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: MoneyDesignColors.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: MoneyDesignColors.tealPrimary,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => showTransactionEditorSheet(
                  context,
                  initialType: TransactionType.expense,
                  initialCategoryId: categoryId,
                ),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Add Expense'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (categoryRows.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: MoneyDesignColors.borderGrey),
              ),
              child: const Text(
                'No transactions recorded for this category in this period.',
                textAlign: TextAlign.center,
                style: TextStyle(color: MoneyDesignColors.mutedText),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: MoneyDesignColors.borderGrey),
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
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: MoneyDesignColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppFormatters.shortDate(
                                      categoryRows[i]
                                          .transaction
                                          .transactionDate,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: MoneyDesignColors.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '- ${AppFormatters.currency(categoryRows[i].transaction.amount, symbol: currencySymbol)}',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: MoneyDesignColors.expenseRed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (i < categoryRows.length - 1)
                      const Divider(
                        height: 1,
                        color: MoneyDesignColors.borderGrey,
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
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
