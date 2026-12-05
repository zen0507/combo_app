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
/// - Monthly / Weekly / Yearly period selector with Prev/Next controls
/// - Compact Budget Overview (Total Allocated, Spent, Remaining, Progress)
/// - Category Budget cards ONLY for active/selected/created/budgeted categories
/// - Natural single-surface vertical scrolling without nested list containers
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final period = ref.watch(budgetPeriodProvider);
    final periodNotifier = ref.read(budgetPeriodProvider.notifier);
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
            key: const Key('budgets_add_button'),
            tooltip: 'Add Category Budget',
            onPressed: () => _showAddBudgetDialog(context, ref),
            icon: const Icon(
              Icons.add,
              color: MoneyDesignColors.tealPrimary,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // A. Budget Period Selector (Monthly / Weekly / Yearly + Prev/Next)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: MoneyDesignColors.borderGrey),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final type in const [
                      BudgetPeriodType.monthly,
                      BudgetPeriodType.weekly,
                      BudgetPeriodType.yearly,
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: _PeriodOptionTab(
                            label: switch (type) {
                              BudgetPeriodType.monthly => 'Monthly',
                              BudgetPeriodType.weekly => 'Weekly',
                              BudgetPeriodType.yearly => 'Yearly',
                            },
                            selected: period.type == type,
                            onTap: () => periodNotifier.setType(type),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous Period',
                      visualDensity: VisualDensity.compact,
                      onPressed: periodNotifier.previousPeriod,
                      icon: const Icon(
                        Icons.chevron_left,
                        color: MoneyDesignColors.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            period.formattedLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: MoneyDesignColors.textPrimary,
                            ),
                          ),
                          Text(
                            period.formattedDateRange,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next Period',
                      visualDensity: VisualDensity.compact,
                      onPressed: periodNotifier.nextPeriod,
                      icon: const Icon(
                        Icons.chevron_right,
                        color: MoneyDesignColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // B. Budget Overview Card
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
                  'Budget Overview',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.mutedText,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppFormatters.currency(
                      overview.totalCategoryAllocated,
                      symbol: currencySymbol,
                    ),
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: MoneyDesignColors.tealPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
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
                        label:
                            overview.isOverBudget ? 'Over Budget' : 'Remaining',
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
          const SizedBox(height: 18),

          // C. Category Budgets Header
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
                onPressed: () => _showAddBudgetDialog(context, ref),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Add Budget'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (overview.categories.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: MoneyDesignColors.borderGrey),
              ),
              child: EmptyStateView(
                icon: Icons.pie_chart_outline,
                title: 'No Category Budgets Yet',
                message:
                    'Add a budget for Food & Groceries, Health, or your own category, or record a categorized expense first.',
                actionLabel: 'Add Budget',
                onAction: () => _showAddBudgetDialog(context, ref),
              ),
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
                    handleDeleteCategoryBudget(context, ref, item.category),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Future<void> _showAddBudgetDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AddOrAllocateBudgetDialog(),
    );
  }
}

/// Shared delete/clear helper used in both [BudgetsScreen] and [CategoryBudgetDetailsScreen].
Future<bool> handleDeleteCategoryBudget(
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
      return false;
    } else if (action == 'delete') {
      await ref.read(financeRepositoryProvider).deleteCategory(category.id);
      return true;
    }
    return false;
  }

  final ok = await showConfirmDialog(
    context,
    title: 'Clear Budget?',
    message: 'Remove the budget allocation for "${category.name}"?',
  );
  if (ok) {
    await ref
        .read(financeRepositoryProvider)
        .updateCategoryBudget(category.id, 0.0);
  }
  return false;
}

class _PeriodOptionTab extends StatelessWidget {
  const _PeriodOptionTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color:
              selected ? MoneyDesignColors.tealPrimary : MoneyDesignColors.offWhite,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : MoneyDesignColors.mutedText,
          ),
        ),
      ),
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

/// Dialog to set or edit a single category's budget allocation.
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
          labelText: 'Budget Amount (0 to clear)',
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

/// Dialog allowing the user to allocate a budget to an existing predefined
/// expense category OR create a brand new expense category with an allocation.
class _AddOrAllocateBudgetDialog extends ConsumerStatefulWidget {
  const _AddOrAllocateBudgetDialog();

  @override
  ConsumerState<_AddOrAllocateBudgetDialog> createState() =>
      _AddOrAllocateBudgetDialogState();
}

class _AddOrAllocateBudgetDialogState
    extends ConsumerState<_AddOrAllocateBudgetDialog> {
  final _customNameController = TextEditingController();
  final _budgetController = TextEditingController();
  int? _selectedCategoryId;
  bool _createCustom = false;

  @override
  void dispose() {
    _customNameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expenseCategories = (ref.watch(financeCategoriesProvider).value ?? [])
        .where((c) => c.type == TransactionType.expense)
        .toList();

    if (!_createCustom &&
        _selectedCategoryId == null &&
        expenseCategories.isNotEmpty) {
      final unbudgeted =
          expenseCategories.where((c) => c.budgetAmount <= 0).firstOrNull;
      _selectedCategoryId = unbudgeted?.id ?? expenseCategories.first.id;
    }

    return AlertDialog(
      title: const Text('Add Category Budget'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Existing')),
                ButtonSegment(value: true, label: Text('New Category')),
              ],
              selected: {_createCustom},
              onSelectionChanged: (s) =>
                  setState(() => _createCustom = s.first),
            ),
            const SizedBox(height: 12),
            if (!_createCustom)
              DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final cat in expenseCategories)
                    DropdownMenuItem<int?>(
                      value: cat.id,
                      child: Text(cat.name),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedCategoryId = v),
              )
            else
              TextField(
                controller: _customNameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Category Name'),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _budgetController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Budget Amount',
              ),
            ),
          ],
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
          onPressed: () async {
            final amount =
                (double.tryParse(_budgetController.text.trim()) ?? 0.0)
                    .clamp(0.0, double.infinity);
            final repo = ref.read(financeRepositoryProvider);
            if (_createCustom) {
              final name = _customNameController.text.trim();
              if (name.isEmpty) return;
              await repo.createCategory(
                name: name,
                type: TransactionType.expense,
                budgetAmount: amount,
                colorValue: MoneyDesignColors.tealPrimary.toARGB32(),
              );
            } else if (_selectedCategoryId != null) {
              await repo.updateCategoryBudget(_selectedCategoryId!, amount);
            }
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
