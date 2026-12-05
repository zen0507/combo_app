import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'category_budget_details_screen.dart';
import 'finance_charts.dart';

/// Dedicated Budgets Screen accessible from the Finance Menu:
/// - Overall Budget summary card (Total Allocated, Total Spent, Remaining, Progress)
/// - Automatic category-based budget list derived from the user's expense categories
/// - Create/set/edit/delete category budgets
/// - Tapping any category budget opens [CategoryBudgetDetailsScreen]
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final overview = ref.watch(financeBudgetOverviewProvider);
    final currencySymbol = prefs.currencySymbol;

    return Scaffold(
      backgroundColor: MoneyDesignColors.offWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Budgets',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: MoneyDesignColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Add Category Budget',
            onPressed: () => _showCreateCategoryWithBudget(context, ref),
            icon: const Icon(
              Icons.add,
              color: MoneyDesignColors.tealPrimary,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Overall Budget Overview Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: MoneyDesignColors.borderGrey),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Monthly Budget Overview',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.mutedText,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppFormatters.currency(
                      overview.totalCategoryAllocated,
                      symbol: currencySymbol,
                    ),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: MoneyDesignColors.tealPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: overview.progress,
                    minHeight: 7,
                    backgroundColor: MoneyDesignColors.offWhite,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      overview.isOverBudget
                          ? MoneyDesignColors.expenseRed
                          : MoneyDesignColors.tealPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _BudgetMetric(
                        label: 'Total Spent',
                        value: AppFormatters.currency(
                          overview.totalSpent,
                          symbol: currencySymbol,
                        ),
                        valueColor: MoneyDesignColors.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: _BudgetMetric(
                        label: overview.isOverBudget ? 'Over Budget' : 'Remaining',
                        value: AppFormatters.currency(
                          overview.isOverBudget
                              ? -overview.remaining
                              : overview.remaining,
                          symbol: currencySymbol,
                        ),
                        valueColor: overview.isOverBudget
                            ? MoneyDesignColors.expenseRed
                            : MoneyDesignColors.incomeGreen,
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Category Budgets',
                  style: TextStyle(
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
                onPressed: () => _showCreateCategoryWithBudget(context, ref),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('New Category'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (overview.categories.isEmpty)
            EmptyStateView(
              icon: Icons.pie_chart_outline,
              title: 'No Expense Categories',
              message: 'Add an expense category to set monthly budgets.',
              actionLabel: 'Add Category Budget',
              onAction: () => _showCreateCategoryWithBudget(context, ref),
            )
          else
            for (final item in overview.categories) ...[
              _CategoryBudgetTile(
                item: item,
                currencySymbol: currencySymbol,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CategoryBudgetDetailsScreen(
                      categoryId: item.category.id,
                    ),
                  ),
                ),
                onEditBudget: () =>
                    showEditCategoryBudgetDialog(context, ref, item.category),
                onDeleteBudget: () =>
                    _handleDeleteBudget(context, ref, item.category),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Future<void> _handleDeleteBudget(
    BuildContext context,
    WidgetRef ref,
    FinanceCategory category,
  ) async {
    if (!category.isDefault) {
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Remove "${category.name}"?'),
          content: const Text(
            'Clear only the budget limit (set to 0), or delete this custom category?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'clear'),
              child: const Text('Clear Budget'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: MoneyDesignColors.expenseRed,
              ),
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: const Text('Delete Category'),
            ),
          ],
        ),
      );
      if (action == 'clear') {
        await ref
            .read(financeRepositoryProvider)
            .updateCategoryBudget(category.id, 0.0);
      } else if (action == 'delete') {
        await ref.read(financeRepositoryProvider).deleteCategory(category.id);
      }
      return;
    }

    final ok = await showConfirmDialog(
      context,
      title: 'Clear Budget?',
      message: 'Remove the monthly budget allocation for "${category.name}"?',
    );
    if (ok) {
      await ref
          .read(financeRepositoryProvider)
          .updateCategoryBudget(category.id, 0.0);
    }
  }

  Future<void> _showCreateCategoryWithBudget(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AddBudgetCategoryDialog(),
    );
  }
}

class _BudgetMetric extends StatelessWidget {
  const _BudgetMetric({
    required this.label,
    required this.value,
    required this.valueColor,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: MoneyDesignColors.mutedText,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryBudgetTile extends StatelessWidget {
  const _CategoryBudgetTile({
    required this.item,
    required this.currencySymbol,
    required this.onTap,
    required this.onEditBudget,
    required this.onDeleteBudget,
  });

  final CategoryBudgetStatus item;
  final String currencySymbol;
  final VoidCallback onTap;
  final VoidCallback onEditBudget;
  final VoidCallback onDeleteBudget;

  @override
  Widget build(BuildContext context) {
    final hasBudget = item.allocated > 0;
    final isOver = item.isOverBudget;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: MoneyDesignColors.textPrimary,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 19,
                    icon: const Icon(
                      Icons.more_horiz,
                      color: MoneyDesignColors.mutedText,
                    ),
                    onSelected: (action) {
                      if (action == 'edit') {
                        onEditBudget();
                      } else if (action == 'delete') {
                        onDeleteBudget();
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(hasBudget ? 'Edit Budget' : 'Set Budget'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete / Clear Budget'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hasBudget
                          ? 'Spent ${AppFormatters.currency(item.spent, symbol: currencySymbol)} of ${AppFormatters.currency(item.allocated, symbol: currencySymbol)}'
                          : 'Spent ${AppFormatters.currency(item.spent, symbol: currencySymbol)} · No budget set',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: MoneyDesignColors.mutedText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (hasBudget)
                    Text(
                      isOver
                          ? 'Over ${AppFormatters.currency(-item.remaining, symbol: currencySymbol)}'
                          : '${AppFormatters.currency(item.remaining, symbol: currencySymbol)} left',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isOver
                            ? MoneyDesignColors.expenseRed
                            : MoneyDesignColors.incomeGreen,
                      ),
                    )
                  else
                    GestureDetector(
                      onTap: onEditBudget,
                      child: const Text(
                        'Set Budget',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: MoneyDesignColors.tealPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: item.progress,
                  minHeight: 5,
                  backgroundColor: MoneyDesignColors.offWhite,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isOver
                        ? MoneyDesignColors.expenseRed
                        : MoneyDesignColors.tealPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog to set/edit a single category's monthly budget allocation.
Future<void> showEditCategoryBudgetDialog(
  BuildContext context,
  WidgetRef ref,
  FinanceCategory category,
) async {
  final value = await showDialog<double>(
    context: context,
    builder: (_) => _EditCategoryBudgetDialog(category: category),
  );
  if (value != null && value >= 0) {
    await ref
        .read(financeRepositoryProvider)
        .updateCategoryBudget(category.id, value);
  }
}

class _EditCategoryBudgetDialog extends StatefulWidget {
  const _EditCategoryBudgetDialog({required this.category});
  final FinanceCategory category;

  @override
  State<_EditCategoryBudgetDialog> createState() =>
      _EditCategoryBudgetDialogState();
}

class _EditCategoryBudgetDialogState extends State<_EditCategoryBudgetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.category.budgetAmount > 0
          ? widget.category.budgetAmount.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.category.name} Budget'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Monthly Allocation (0 to clear)',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: MoneyDesignColors.tealPrimary,
          ),
          onPressed: () {
            final parsed = double.tryParse(_controller.text.trim()) ?? 0.0;
            Navigator.pop(context, parsed < 0 ? 0.0 : parsed);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AddBudgetCategoryDialog extends ConsumerStatefulWidget {
  const _AddBudgetCategoryDialog();

  @override
  ConsumerState<_AddBudgetCategoryDialog> createState() =>
      _AddBudgetCategoryDialogState();
}

class _AddBudgetCategoryDialogState
    extends ConsumerState<_AddBudgetCategoryDialog> {
  final _nameController = TextEditingController();
  final _budgetController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Budget Category'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Category Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _budgetController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Monthly Budget (optional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: MoneyDesignColors.tealPrimary,
          ),
          onPressed: () async {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            final budget = double.tryParse(_budgetController.text.trim()) ?? 0.0;
            await ref.read(financeRepositoryProvider).createCategory(
                  name: name,
                  type: TransactionType.expense,
                  budgetAmount: budget < 0 ? 0.0 : budget,
                  colorValue: MoneyDesignColors.tealPrimary.toARGB32(),
                );
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
