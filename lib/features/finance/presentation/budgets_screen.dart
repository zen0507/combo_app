import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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
/// - MONTHLY / WEEKLY / YEARLY period tabs with `< date range >` navigation
/// - Natural scrolling list of ONLY categories the user has used, created, or budgeted
/// - Compact cards showing Category Name, Allocated, Expense, Remaining, Per day & Progress bar
/// - Fixed bottom summary strip (`Budget | Expense | Remaining`)
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final periodState = ref.watch(budgetPeriodProvider);
    final periodNotifier = ref.read(budgetPeriodProvider.notifier);
    final overview = ref.watch(financePeriodBudgetOverviewProvider);
    final currencySymbol = prefs.currencySymbol;

    final dateRangeText =
        '${DateFormat('dd-MMM-yyyy').format(overview.start)} -> ${DateFormat('dd-MMM-yyyy').format(overview.end)}';

    return Scaffold(
      backgroundColor: MoneyDesignColors.offWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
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
            onPressed: () =>
                _showCreateOrSelectBudgetDialog(context, ref, overview.period),
            icon: const Icon(
              Icons.add,
              color: MoneyDesignColors.tealPrimary,
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(82),
          child: Column(
            children: [
              // MONTHLY / WEEKLY / YEARLY selector tabs
              Container(
                color: Colors.white,
                child: Row(
                  children: [
                    _PeriodTabButton(
                      label: 'MONTHLY',
                      selected: periodState.period == BudgetPeriod.monthly,
                      onTap: () =>
                          periodNotifier.setPeriod(BudgetPeriod.monthly),
                    ),
                    _PeriodTabButton(
                      label: 'WEEKLY',
                      selected: periodState.period == BudgetPeriod.weekly,
                      onTap: () =>
                          periodNotifier.setPeriod(BudgetPeriod.weekly),
                    ),
                    _PeriodTabButton(
                      label: 'YEARLY',
                      selected: periodState.period == BudgetPeriod.yearly,
                      onTap: () =>
                          periodNotifier.setPeriod(BudgetPeriod.yearly),
                    ),
                  ],
                ),
              ),
              // Dark-teal date range navigation strip
              Container(
                color: MoneyDesignColors.tealPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous Period',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => periodNotifier.stepPeriod(-1),
                      icon:
                          const Icon(Icons.chevron_left, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(
                        dateRangeText,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next Period',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => periodNotifier.stepPeriod(1),
                      icon:
                          const Icon(Icons.chevron_right, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // Natural scrolling category budget cards
          Expanded(
            child: overview.categories.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: EmptyStateView(
                        icon: Icons.pie_chart_outline,
                        title: 'No Category Budgets Yet',
                        message:
                            'Only categories you use in transactions, create, or allocate a budget to appear here.',
                        actionLabel: 'Add Category Budget',
                        onAction: () => _showCreateOrSelectBudgetDialog(
                          context,
                          ref,
                          overview.period,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                    itemCount: overview.categories.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = overview.categories[index];
                      return _CompactBudgetCard(
                        item: item,
                        currencySymbol: currencySymbol,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CategoryBudgetDetailsScreen(
                              categoryId: item.category.id,
                              period: overview.period,
                              start: overview.start,
                              end: overview.end,
                            ),
                          ),
                        ),
                        onEditBudget: () => showEditCategoryBudgetDialog(
                          context,
                          ref,
                          item.category,
                          period: overview.period,
                        ),
                        onDeleteBudget: () =>
                            _handleDeleteBudget(context, ref, item.category),
                      );
                    },
                  ),
          ),

          // Sticky bottom summary bar (`Budget | Expense | Remaining`)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: MoneyDesignColors.borderGrey),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryFooterCell(
                    label: 'Budget',
                    value: AppFormatters.currency(
                      overview.totalCategoryAllocated,
                      symbol: currencySymbol,
                    ),
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: MoneyDesignColors.borderGrey,
                ),
                Expanded(
                  child: _SummaryFooterCell(
                    label: 'Expense',
                    value: AppFormatters.currency(
                      overview.totalSpent,
                      symbol: currencySymbol,
                    ),
                    color: MoneyDesignColors.expenseRed,
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: MoneyDesignColors.borderGrey,
                ),
                Expanded(
                  child: _SummaryFooterCell(
                    label: 'Remaining',
                    value: AppFormatters.currency(
                      overview.remaining,
                      symbol: currencySymbol,
                    ),
                    color: overview.isOverBudget
                        ? MoneyDesignColors.expenseRed
                        : MoneyDesignColors.incomeGreen,
                  ),
                ),
              ],
            ),
          ),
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
      message: 'Remove the budget allocation for "${category.name}"?',
    );
    if (ok) {
      await ref
          .read(financeRepositoryProvider)
          .updateCategoryBudget(category.id, 0.0);
    }
  }

  Future<void> _showCreateOrSelectBudgetDialog(
    BuildContext context,
    WidgetRef ref,
    BudgetPeriod period,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AddCategoryBudgetDialog(period: period),
    );
  }
}

class _PeriodTabButton extends StatelessWidget {
  const _PeriodTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected
                    ? MoneyDesignColors.tealPrimary
                    : MoneyDesignColors.borderGrey,
                width: selected ? 2.5 : 1,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? MoneyDesignColors.tealPrimary
                  : MoneyDesignColors.mutedText,
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactBudgetCard extends StatelessWidget {
  const _CompactBudgetCard({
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
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isOver
                  ? MoneyDesignColors.expenseRed.withValues(alpha: 0.4)
                  : MoneyDesignColors.borderGrey,
            ),
          ),
          child: Row(
            children: [
              // Subtle category icon circle
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: MoneyDesignColors.tileBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _iconForName(item.category.iconName),
                  size: 19,
                  color: MoneyDesignColors.tealPrimary,
                ),
              ),
              const SizedBox(width: 12),

              // Main content column
              Expanded(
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
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: MoneyDesignColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (hasBudget)
                          Text(
                            AppFormatters.currency(
                              item.allocated,
                              symbol: currencySymbol,
                            ),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: MoneyDesignColors.tealPrimary,
                            ),
                          )
                        else
                          InkWell(
                            onTap: onEditBudget,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Text(
                                'Set Budget',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: MoneyDesignColors.tealPrimary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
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
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            'Expense ${AppFormatters.currency(item.spent, symbol: currencySymbol)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: MoneyDesignColors.expenseRed,
                            ),
                          ),
                        ),
                        if (hasBudget) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    isOver
                                        ? 'Over ${AppFormatters.currency(-item.remaining, symbol: currencySymbol)}'
                                        : 'Remaining ${AppFormatters.currency(item.remaining, symbol: currencySymbol)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isOver
                                          ? MoneyDesignColors.expenseRed
                                          : MoneyDesignColors.incomeGreen,
                                    ),
                                  ),
                                  Text(
                                    'Per day ${AppFormatters.currency(item.perDayRemaining < 0 ? 0 : item.perDayRemaining, symbol: currencySymbol)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: MoneyDesignColors.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                iconSize: 19,
                icon: const Icon(
                  Icons.more_vert,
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
        ),
      ),
    );
  }

  IconData _iconForName(String iconName) {
    return switch (iconName) {
      'restaurant' => Icons.restaurant_outlined,
      'home' => Icons.home_outlined,
      'directions_car' => Icons.directions_car_outlined,
      'medical_services' => Icons.medical_services_outlined,
      'school' => Icons.school_outlined,
      'shopping_bag' => Icons.shopping_bag_outlined,
      'movie' => Icons.movie_outlined,
      'spa' => Icons.spa_outlined,
      'account_balance' => Icons.account_balance_outlined,
      _ => Icons.category_outlined,
    };
  }
}

class _SummaryFooterCell extends StatelessWidget {
  const _SummaryFooterCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Dialog to set or edit a category's budget allocation for [period].
Future<void> showEditCategoryBudgetDialog(
  BuildContext context,
  WidgetRef ref,
  FinanceCategory category, {
  BudgetPeriod period = BudgetPeriod.monthly,
}) async {
  final value = await showDialog<double>(
    context: context,
    builder: (_) => _EditCategoryBudgetDialog(
      category: category,
      period: period,
    ),
  );
  if (value != null && value >= 0) {
    final monthly = FinanceRepository.toMonthlyBudget(value, period);
    await ref
        .read(financeRepositoryProvider)
        .updateCategoryBudget(category.id, monthly);
  }
}

class _EditCategoryBudgetDialog extends StatefulWidget {
  const _EditCategoryBudgetDialog({
    required this.category,
    required this.period,
  });

  final FinanceCategory category;
  final BudgetPeriod period;

  @override
  State<_EditCategoryBudgetDialog> createState() =>
      _EditCategoryBudgetDialogState();
}

class _EditCategoryBudgetDialogState extends State<_EditCategoryBudgetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final scaled = FinanceRepository.scaleMonthlyBudget(
      widget.category.budgetAmount,
      widget.period,
    );
    _controller = TextEditingController(
      text: scaled > 0 ? scaled.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final periodLabel = switch (widget.period) {
      BudgetPeriod.monthly => 'Monthly',
      BudgetPeriod.weekly => 'Weekly',
      BudgetPeriod.yearly => 'Yearly',
    };
    return AlertDialog(
      title: Text('${widget.category.name} Budget'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: '$periodLabel Allocation (0 to clear)',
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

class _AddCategoryBudgetDialog extends ConsumerStatefulWidget {
  const _AddCategoryBudgetDialog({required this.period});

  final BudgetPeriod period;

  @override
  ConsumerState<_AddCategoryBudgetDialog> createState() =>
      _AddCategoryBudgetDialogState();
}

class _AddCategoryBudgetDialogState
    extends ConsumerState<_AddCategoryBudgetDialog> {
  int? _selectedCategoryId;
  bool _creatingCustom = false;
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
    final allExpenseCategories =
        (ref.watch(financeCategoriesProvider).value ?? [])
            .where((c) => c.type == TransactionType.expense)
            .toList();

    if (!_creatingCustom &&
        _selectedCategoryId == null &&
        allExpenseCategories.isNotEmpty) {
      final unbudgeted = allExpenseCategories
          .where((c) => c.budgetAmount <= 0)
          .firstOrNull;
      _selectedCategoryId =
          unbudgeted?.id ?? allExpenseCategories.first.id;
    }

    final periodLabel = switch (widget.period) {
      BudgetPeriod.monthly => 'Monthly',
      BudgetPeriod.weekly => 'Weekly',
      BudgetPeriod.yearly => 'Yearly',
    };

    return AlertDialog(
      title: const Text('Add Category Budget'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Existing'),
                  selected: !_creatingCustom,
                  onSelected: (_) => setState(() => _creatingCustom = false),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('New Category'),
                  selected: _creatingCustom,
                  onSelected: (_) => setState(() => _creatingCustom = true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_creatingCustom)
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(labelText: 'Expense Category'),
                items: [
                  for (final cat in allExpenseCategories)
                    DropdownMenuItem(
                      value: cat.id,
                      child: Text(cat.name),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedCategoryId = v),
              )
            else
              TextField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration:
                    const InputDecoration(labelText: 'New Category Name'),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _budgetController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '$periodLabel Budget Amount',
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
                double.tryParse(_budgetController.text.trim()) ?? 0.0;
            if (amount <= 0) return;
            final monthly =
                FinanceRepository.toMonthlyBudget(amount, widget.period);
            final repo = ref.read(financeRepositoryProvider);

            if (_creatingCustom) {
              final name = _nameController.text.trim();
              if (name.isEmpty) return;
              await repo.createCategory(
                name: name,
                type: TransactionType.expense,
                budgetAmount: monthly,
                colorValue: MoneyDesignColors.tealPrimary.toARGB32(),
              );
            } else if (_selectedCategoryId != null) {
              await repo.updateCategoryBudget(_selectedCategoryId!, monthly);
            }
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
