import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Compact monthly budget summary bar rendered cleanly on the Money screen.
class MoneyBudgetSummaryBanner extends StatelessWidget {
  const MoneyBudgetSummaryBanner({
    super.key,
    required this.overview,
    required this.currencySymbol,
    required this.onManageBudgets,
    required this.onToggleMode,
  });

  final FinanceBudgetOverview overview;
  final String currencySymbol;
  final VoidCallback onManageBudgets;
  final VoidCallback onToggleMode;

  @override
  Widget build(BuildContext context) {
    final total = overview.effectiveTotalBudget;
    final spent = overview.totalSpent;
    final remaining = overview.remaining;
    final isOver = overview.isOverBudget;
    final isCategoryMode = overview.mode == BudgetMode.categoryDivided;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MoneyDesignColors.tileBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOver
              ? MoneyDesignColors.expenseRed.withValues(alpha: 0.45)
              : MoneyDesignColors.borderGrey,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Monthly Budget',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF222222),
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onToggleMode,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: MoneyDesignColors.borderGrey),
                  ),
                  child: Text(
                    isCategoryMode ? 'By Category' : 'Single Budget',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: MoneyDesignColors.tealPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: MoneyDesignColors.tealPrimary,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: onManageBudgets,
                child: const Text(
                  'Edit',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${AppFormatters.currency(spent, symbol: currencySymbol)} spent of ${AppFormatters.currency(total, symbol: currencySymbol)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: MoneyDesignColors.mutedText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isOver
                    ? 'Over ${AppFormatters.currency(-remaining, symbol: currencySymbol)}'
                    : '${AppFormatters.currency(remaining, symbol: currencySymbol)} left',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isOver
                      ? MoneyDesignColors.expenseRed
                      : MoneyDesignColors.incomeGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: overview.progress,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation<Color>(
                isOver
                    ? MoneyDesignColors.expenseRed
                    : MoneyDesignColors.tealPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal category-budget cards showing allocated limit, spent, remaining & add CTA.
class MoneyCategoryBudgetsSection extends StatelessWidget {
  const MoneyCategoryBudgetsSection({
    super.key,
    required this.overview,
    required this.currencySymbol,
    required this.onAddCategoryBudget,
    required this.onTapCategory,
    required this.onOpenPlanner,
  });

  final FinanceBudgetOverview overview;
  final String currencySymbol;
  final VoidCallback onAddCategoryBudget;
  final ValueChanged<CategoryBudgetStatus> onTapCategory;
  final VoidCallback onOpenPlanner;

  @override
  Widget build(BuildContext context) {
    final items = overview.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                overview.mode == BudgetMode.categoryDivided
                    ? 'Category Budgets'
                    : 'Category Breakdown',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF222222),
                ),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: MoneyDesignColors.tealPrimary,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onAddCategoryBudget,
              icon: const Icon(Icons.add_circle_outline, size: 17),
              label: const Text(
                'Add Budget',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'Budget Planner',
              visualDensity: VisualDensity.compact,
              onPressed: onOpenPlanner,
              icon: const Icon(
                Icons.tune_rounded,
                size: 19,
                color: MoneyDesignColors.mutedText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 126,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              if (index == items.length) {
                return _AddCategoryBudgetTile(onTap: onAddCategoryBudget);
              }
              final item = items[index];
              return _CategoryBudgetCard(
                item: item,
                currencySymbol: currencySymbol,
                onTap: () => onTapCategory(item),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryBudgetCard extends StatelessWidget {
  const _CategoryBudgetCard({
    required this.item,
    required this.currencySymbol,
    required this.onTap,
  });

  final CategoryBudgetStatus item;
  final String currencySymbol;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Color(item.category.colorValue);
    final hasBudget = item.allocated > 0;
    final isOver = item.isOverBudget;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 164,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOver
                  ? MoneyDesignColors.expenseRed.withValues(alpha: 0.45)
                  : MoneyDesignColors.borderGrey,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  hasBudget
                      ? '${AppFormatters.currency(item.spent, symbol: currencySymbol)} / ${AppFormatters.currency(item.allocated, symbol: currencySymbol)}'
                      : '${AppFormatters.currency(item.spent, symbol: currencySymbol)} spent',
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.mutedText,
                  ),
                ),
              ),
              const Spacer(),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: item.progress,
                  minHeight: 6,
                  backgroundColor: MoneyDesignColors.tileBg,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isOver
                        ? MoneyDesignColors.expenseRed
                        : (hasBudget ? accent : MoneyDesignColors.tealPrimary),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasBudget
                    ? (isOver
                        ? 'Over ${AppFormatters.currency(-item.remaining, symbol: currencySymbol)}'
                        : '${AppFormatters.currency(item.remaining, symbol: currencySymbol)} left')
                    : 'Tap to set budget',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isOver
                      ? MoneyDesignColors.expenseRed
                      : (hasBudget
                          ? MoneyDesignColors.tealPrimary
                          : MoneyDesignColors.mutedText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddCategoryBudgetTile extends StatelessWidget {
  const _AddCategoryBudgetTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MoneyDesignColors.tileBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 126,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: MoneyDesignColors.borderGrey),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white,
                  child: Icon(
                    Icons.add,
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Add Budget\n& Category',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive planner modal to configure Category Budgets vs Single Monthly Budget.
Future<void> showBudgetPlannerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _BudgetPlannerSheet(),
  );
}

class _BudgetPlannerSheet extends ConsumerWidget {
  const _BudgetPlannerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final overview = ref.watch(financeBudgetOverviewProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final financeRepo = ref.read(financeRepositoryProvider);
    final isCategoryMode = overview.mode == BudgetMode.categoryDivided;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Budget Planner',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => showAddCategoryBudgetDialog(context, ref),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New Category'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isCategoryMode
                  ? 'Total budget automatically sums your category allocations.'
                  : 'Using one overall monthly limit across all expenses.',
              style: const TextStyle(
                fontSize: 12.5,
                color: MoneyDesignColors.mutedText,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<BudgetMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: BudgetMode.categoryDivided,
                  label: Text('By Categories'),
                ),
                ButtonSegment(
                  value: BudgetMode.singleOverall,
                  label: Text('Single Budget'),
                ),
              ],
              selected: {overview.mode},
              onSelectionChanged: (set) => settingsRepo.setBudgetMode(
                set.first == BudgetMode.singleOverall ? 'single' : 'category',
              ),
            ),
            const SizedBox(height: 16),

            if (!isCategoryMode) ...[
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                tileColor: MoneyDesignColors.tileBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                title: const Text('Single Monthly Budget Limit'),
                subtitle: Text(
                  AppFormatters.currency(
                    prefs.monthlyBudget,
                    symbol: prefs.currencySymbol,
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
                trailing: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: MoneyDesignColors.tealPrimary,
                  ),
                  onPressed: () => _editSingleLimit(
                    context,
                    ref,
                    prefs.monthlyBudget,
                  ),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  await financeRepo.splitBudgetEqually(prefs.monthlyBudget);
                  await settingsRepo.setBudgetMode('category');
                },
                icon: const Icon(Icons.call_split_rounded, size: 18),
                label: const Text('Divide This Budget Evenly Across Categories'),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: MoneyDesignColors.tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Calculated Budget',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      AppFormatters.currency(
                        overview.totalCategoryAllocated,
                        symbol: prefs.currencySymbol,
                      ),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: MoneyDesignColors.tealPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (final item in overview.categories) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 10,
                    backgroundColor: Color(item.category.colorValue),
                  ),
                  title: Text(
                    item.category.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Spent ${AppFormatters.currency(item.spent, symbol: prefs.currencySymbol)} · Left ${AppFormatters.currency(item.remaining, symbol: prefs.currencySymbol)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: TextButton(
                    onPressed: () => showEditCategoryBudgetDialog(
                      context,
                      ref,
                      item.category,
                    ),
                    child: Text(
                      item.allocated > 0
                          ? AppFormatters.currency(
                              item.allocated,
                              symbol: prefs.currencySymbol,
                            )
                          : 'Set Budget',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: MoneyDesignColors.tealPrimary,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _editSingleLimit(
    BuildContext context,
    WidgetRef ref,
    double current,
  ) async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _SingleBudgetLimitDialog(initialValue: current),
    );
    if (value != null && value > 0) {
      await ref.read(settingsRepositoryProvider).setMonthlyBudget(value);
    }
  }
}

/// Dialog when tapping a Category Budget card: Edit budget or Add Expense in that category.
Future<void> showCategoryBudgetActionDialog(
  BuildContext context,
  WidgetRef ref,
  CategoryBudgetStatus item,
  String currencySymbol,
) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: Color(item.category.colorValue),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.category.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Allocated: ${AppFormatters.currency(item.allocated, symbol: currencySymbol)} · Spent: ${AppFormatters.currency(item.spent, symbol: currencySymbol)}',
              style: const TextStyle(color: MoneyDesignColors.mutedText),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.add_circle_outline,
                color: MoneyDesignColors.tealPrimary,
              ),
              title: Text('Add Expense to ${item.category.name}'),
              onTap: () {
                Navigator.pop(ctx);
                showTransactionEditorSheet(
                  context,
                  initialType: TransactionType.expense,
                  initialCategoryId: item.category.id,
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.edit_outlined,
                color: MoneyDesignColors.tealPrimary,
              ),
              title: const Text('Set / Edit Category Budget'),
              onTap: () {
                Navigator.pop(ctx);
                showEditCategoryBudgetDialog(context, ref, item.category);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Dialog to edit a category's monthly budget allocation.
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

/// Dialog to create a new Expense/Income category together with an initial budget amount.
Future<int?> showAddCategoryBudgetDialog(
  BuildContext context,
  WidgetRef ref, {
  TransactionType initialType = TransactionType.expense,
}) async {
  final result =
      await showDialog<({String name, double budget, TransactionType type})>(
    context: context,
    builder: (_) => _AddCategoryBudgetDialog(initialType: initialType),
  );

  if (result == null) return null;
  return ref.read(financeRepositoryProvider).createCategory(
        name: result.name,
        type: result.type,
        budgetAmount:
            result.type == TransactionType.expense ? result.budget : 0.0,
        colorValue: result.type == TransactionType.income
            ? MoneyDesignColors.incomeGreen.toARGB32()
            : MoneyDesignColors.tealPrimary.toARGB32(),
      );
}

class _SingleBudgetLimitDialog extends StatefulWidget {
  const _SingleBudgetLimitDialog({required this.initialValue});
  final double initialValue;

  @override
  State<_SingleBudgetLimitDialog> createState() =>
      _SingleBudgetLimitDialogState();
}

class _SingleBudgetLimitDialogState extends State<_SingleBudgetLimitDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.initialValue.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Single Monthly Budget'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Monthly Limit'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, double.tryParse(_controller.text.trim())),
          child: const Text('Save'),
        ),
      ],
    );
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
          labelText: 'Monthly Allocation (0 for no limit)',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = double.tryParse(_controller.text.trim()) ?? 0.0;
            Navigator.pop(context, parsed);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AddCategoryBudgetDialog extends StatefulWidget {
  const _AddCategoryBudgetDialog({required this.initialType});
  final TransactionType initialType;

  @override
  State<_AddCategoryBudgetDialog> createState() =>
      _AddCategoryBudgetDialogState();
}

class _AddCategoryBudgetDialogState extends State<_AddCategoryBudgetDialog> {
  final _nameController = TextEditingController();
  final _budgetController = TextEditingController();
  late TransactionType _type;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Budget Category'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Expense'),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Income'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (set) => setState(() => _type = set.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Category Name'),
            ),
            if (_type == TransactionType.expense) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _budgetController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monthly Budget (optional)',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            final budget =
                double.tryParse(_budgetController.text.trim()) ?? 0.0;
            Navigator.pop(
              context,
              (name: name, budget: budget < 0 ? 0.0 : budget, type: _type),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
