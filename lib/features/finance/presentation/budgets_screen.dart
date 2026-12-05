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
/// - Independent period-specific budget allocations stored per month/week/year
/// - Inline period budget summary (Allocated, Spent, Remaining) — no fixed bottom footer
/// - Clean empty state with quick Add action when a period has no budgets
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
            key: const Key('budgets_add_button'),
            tooltip: 'Add Category Budget',
            onPressed: () => showAddOrEditBudgetDialog(
              context,
              ref,
              period: overview.period,
              anchorDate: periodState.anchorDate,
            ),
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
                      key: const Key('budgets_prev_period'),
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
                      key: const Key('budgets_next_period'),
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
      body: overview.categories.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: EmptyStateView(
                  icon: Icons.pie_chart_outline,
                  title: 'No Budgets Set for This Period',
                  message:
                      'Budgets apply only to the period you create them in. Add a budget for $dateRangeText to get started.',
                  actionLabel: 'Add Budget',
                  onAction: () => showAddOrEditBudgetDialog(
                    context,
                    ref,
                    period: overview.period,
                    anchorDate: periodState.anchorDate,
                  ),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: overview.categories.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _PeriodBudgetSummaryCard(
                    overview: overview,
                    currencySymbol: currencySymbol,
                  );
                }
                final item = overview.categories[index - 1];
                return _CompactBudgetCard(
                  item: item,
                  currencySymbol: currencySymbol,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CategoryBudgetDetailsScreen(
                        categoryId: item.category.id,
                        period: overview.period,
                        anchorDate: periodState.anchorDate,
                        start: overview.start,
                        end: overview.end,
                      ),
                    ),
                  ),
                  onEditBudget: () => showAddOrEditBudgetDialog(
                    context,
                    ref,
                    period: overview.period,
                    anchorDate: periodState.anchorDate,
                    initialCategory: item.category,
                  ),
                  onRemoveBudget: () => _handleRemoveBudget(
                    context,
                    ref,
                    item.category,
                    overview.period,
                    periodState.anchorDate,
                  ),
                );
              },
            ),
    );
  }

  Future<void> _handleRemoveBudget(
    BuildContext context,
    WidgetRef ref,
    FinanceCategory category,
    BudgetPeriod period,
    DateTime anchorDate,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Remove Budget?',
      message:
          'Remove the budget allocation for "${category.name}" in this period? Transactions and other periods stay untouched.',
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
}

class _PeriodBudgetSummaryCard extends StatelessWidget {
  const _PeriodBudgetSummaryCard({
    required this.overview,
    required this.currencySymbol,
  });

  final FinanceBudgetOverview overview;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final isOver = overview.isOverBudget;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MoneyDesignColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  label: 'Allocated',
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
                child: _SummaryMetric(
                  label: 'Total Spent',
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
                child: _SummaryMetric(
                  label: isOver ? 'Over' : 'Remaining',
                  value: AppFormatters.currency(
                    isOver ? -overview.remaining : overview.remaining,
                    symbol: currencySymbol,
                  ),
                  color: isOver
                      ? MoneyDesignColors.expenseRed
                      : MoneyDesignColors.incomeGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: overview.progress,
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
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: MoneyDesignColors.mutedText,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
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
    required this.onRemoveBudget,
  });

  final CategoryBudgetStatus item;
  final String currencySymbol;
  final VoidCallback onTap;
  final VoidCallback onEditBudget;
  final VoidCallback onRemoveBudget;

  @override
  Widget build(BuildContext context) {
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
                    // Wrap cleanly avoids horizontal truncation (`₹3,00...`) or overflow
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 10,
                        runSpacing: 2,
                        children: [
                          Text(
                            'Expense ${AppFormatters.currency(item.spent, symbol: currencySymbol)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: MoneyDesignColors.expenseRed,
                            ),
                          ),
                          Text(
                            isOver
                                ? 'Over ${AppFormatters.currency(-item.remaining, symbol: currencySymbol)}'
                                : 'Remaining ${AppFormatters.currency(item.remaining, symbol: currencySymbol)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isOver
                                  ? MoneyDesignColors.expenseRed
                                  : MoneyDesignColors.incomeGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.remainingDays > 0) ...[
                      const SizedBox(height: 2),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Per day ${AppFormatters.currency(item.perDayRemaining < 0 ? 0 : item.perDayRemaining, symbol: currencySymbol)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: MoneyDesignColors.mutedText,
                          ),
                        ),
                      ),
                    ],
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
                  } else if (action == 'remove') {
                    onRemoveBudget();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit Budget'),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text('Remove Budget'),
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

/// Opens the compact, overflow-free modal to add or update a period budget.
Future<void> showAddOrEditBudgetDialog(
  BuildContext context,
  WidgetRef ref, {
  required BudgetPeriod period,
  required DateTime anchorDate,
  FinanceCategory? initialCategory,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _AddOrEditBudgetModal(
      period: period,
      anchorDate: anchorDate,
      initialCategory: initialCategory,
    ),
  );
}

class _AddOrEditBudgetModal extends ConsumerStatefulWidget {
  const _AddOrEditBudgetModal({
    required this.period,
    required this.anchorDate,
    this.initialCategory,
  });

  final BudgetPeriod period;
  final DateTime anchorDate;
  final FinanceCategory? initialCategory;

  @override
  ConsumerState<_AddOrEditBudgetModal> createState() =>
      _AddOrEditBudgetModalState();
}

class _AddOrEditBudgetModalState
    extends ConsumerState<_AddOrEditBudgetModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  int? _selectedCategoryId;
  bool _saving = false;
  String? _categoryError;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategory?.id;
    _amountController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncExistingAmount();
    });
  }

  void _syncExistingAmount() {
    if (_selectedCategoryId == null) return;
    final budgets = ref.read(financeAllCategoryBudgetsProvider).value ?? [];
    final periodType = FinanceRepository.toBudgetPeriodType(widget.period);
    final periodKey =
        FinanceRepository.periodKeyFor(widget.period, widget.anchorDate);
    final match = budgets
        .where(
          (b) =>
              b.categoryId == _selectedCategoryId &&
              b.periodType == periodType &&
              b.periodKey == periodKey,
        )
        .firstOrNull;
    if (match != null && match.amount > 0 && _amountController.text.isEmpty) {
      setState(() {
        _amountController.text = match.amount == match.amount.roundToDouble()
            ? match.amount.round().toString()
            : match.amount.toStringAsFixed(2);
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final symbol = prefs.currencySymbol;
    final allCategories = ref.watch(financeCategoriesProvider).value ?? [];
    final selectableCategories =
        ref.watch(financeBudgetSelectableCategoriesProvider);
    final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];

    final periodType = FinanceRepository.toBudgetPeriodType(widget.period);
    final periodKey =
        FinanceRepository.periodKeyFor(widget.period, widget.anchorDate);
    final existingMap = <int, double>{
      for (final b in allBudgets)
        if (b.periodType == periodType &&
            b.periodKey == periodKey &&
            b.amount > 0)
          b.categoryId: b.amount,
    };

    // Pre-select the first unbudgeted selectable category only if none selected yet
    if (widget.initialCategory == null &&
        _selectedCategoryId == null &&
        selectableCategories.isNotEmpty) {
      final firstAvailable = selectableCategories
          .where((c) => !existingMap.containsKey(c.id))
          .firstOrNull;
      if (firstAvailable != null) {
        _selectedCategoryId = firstAvailable.id;
      }
    }

    final selectedCategory = _selectedCategoryId == null
        ? null
        : allCategories
            .where((c) => c.id == _selectedCategoryId)
            .firstOrNull;
    final existingPeriodAmount =
        selectedCategory != null ? existingMap[selectedCategory.id] : null;

    final range =
        FinanceRepository.rangeForBudgetPeriod(widget.period, widget.anchorDate);
    final periodSubtitle = switch (widget.period) {
      BudgetPeriod.monthly => DateFormat('MMMM yyyy').format(range.start),
      BudgetPeriod.weekly =>
        '${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM yyyy').format(range.end)}',
      BudgetPeriod.yearly => DateFormat('yyyy').format(range.start),
    };

    final isEditingSpecific = widget.initialCategory != null;

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Compact modal header
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditingSpecific || existingPeriodAmount != null
                                ? 'Edit Budget'
                                : 'Add Budget',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: MoneyDesignColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            periodSubtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                        color: MoneyDesignColors.mutedText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Field 1: Category selector (compact bottom sheet trigger)
                InkWell(
                  key: const Key('budget_category_picker'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: isEditingSpecific
                      ? null
                      : () => _openCategorySheet(
                            selectableCategories,
                            existingMap,
                            symbol,
                          ),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Category',
                      errorText: _categoryError,
                      isDense: true,
                      filled: true,
                      fillColor: isEditingSpecific
                          ? MoneyDesignColors.offWhite
                          : Colors.white,
                      suffixIcon: isEditingSpecific
                          ? null
                          : const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: MoneyDesignColors.mutedText,
                            ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: MoneyDesignColors.borderGrey,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      selectedCategory?.name ?? 'Select or create category',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: selectedCategory != null
                            ? MoneyDesignColors.textPrimary
                            : MoneyDesignColors.mutedText,
                      ),
                    ),
                  ),
                ),

                if (existingPeriodAmount != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Current allocation for $periodSubtitle: ${AppFormatters.currency(existingPeriodAmount, symbol: symbol)} — saving updates it.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: MoneyDesignColors.tealPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Field 2: Budget amount
                TextFormField(
                  key: const Key('budget_amount_field'),
                  controller: _amountController,
                  autofocus: selectedCategory != null,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Budget Amount',
                    prefixText: '$symbol ',
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: MoneyDesignColors.borderGrey,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: MoneyDesignColors.tealPrimary,
                        width: 1.4,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  validator: (v) {
                    final parsed = double.tryParse(v?.trim() ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Enter an amount greater than 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),

                // Aligned action buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MoneyDesignColors.textPrimary,
                          side: const BorderSide(
                            color: MoneyDesignColors.borderGrey,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _saving ? null : () => Navigator.pop(context),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        key: const Key('budget_save_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: MoneyDesignColors.tealPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _saving ? null : _save,
                        child: const Text(
                          'Save',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openCategorySheet(
    List<FinanceCategory> selectableCategories,
    Map<int, double> existingMap,
    String symbol,
  ) async {
    final result = await showModalBottomSheet<_CategoryPickResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _BudgetCategoryPickerSheet(
        categories: selectableCategories,
        existingBudgets: existingMap,
        selectedCategoryId: _selectedCategoryId,
        currencySymbol: symbol,
      ),
    );
    if (result == null || !mounted) return;

    int chosenId;
    if (result.createdName != null) {
      chosenId = await ref.read(financeRepositoryProvider).createCategory(
            name: result.createdName!,
            type: TransactionType.expense,
            colorValue: MoneyDesignColors.tealPrimary.toARGB32(),
          );
    } else if (result.categoryId != null) {
      chosenId = result.categoryId!;
    } else {
      return;
    }

    if (!mounted) return;
    setState(() {
      _selectedCategoryId = chosenId;
      _categoryError = null;
      final existingAmt = existingMap[chosenId];
      if (existingAmt != null && existingAmt > 0) {
        _amountController.text = existingAmt == existingAmt.roundToDouble()
            ? existingAmt.round().toString()
            : existingAmt.toStringAsFixed(2);
      }
    });
  }

  Future<void> _save() async {
    if (_selectedCategoryId == null) {
      setState(() => _categoryError = 'Please select or create a category');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final amount = double.parse(_amountController.text.trim());
    await ref.read(financeRepositoryProvider).setCategoryPeriodBudget(
          categoryId: _selectedCategoryId!,
          period: widget.period,
          anchorDate: widget.anchorDate,
          amount: amount,
        );
    if (mounted) {
      Navigator.pop(context);
    }
  }
}

class _CategoryPickResult {
  const _CategoryPickResult({this.categoryId, this.createdName});

  final int? categoryId;
  final String? createdName;
}

class _BudgetCategoryPickerSheet extends StatefulWidget {
  const _BudgetCategoryPickerSheet({
    required this.categories,
    required this.existingBudgets,
    required this.selectedCategoryId,
    required this.currencySymbol,
  });

  final List<FinanceCategory> categories;
  final Map<int, double> existingBudgets;
  final int? selectedCategoryId;
  final String currencySymbol;

  @override
  State<_BudgetCategoryPickerSheet> createState() =>
      _BudgetCategoryPickerSheetState();
}

class _BudgetCategoryPickerSheetState
    extends State<_BudgetCategoryPickerSheet> {
  final _searchController = TextEditingController();
  final _newNameController = TextEditingController();
  bool _showCreateField = false;
  String? _createError;

  @override
  void initState() {
    super.initState();
    // If no active/used/created categories exist yet, open creation input directly
    _showCreateField = widget.categories.isEmpty;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _newNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.categories
        .where((c) => query.isEmpty || c.name.toLowerCase().contains(query))
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Select Budget Category',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: MoneyDesignColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),

            if (widget.categories.length > 4) ...[
              const SizedBox(height: 6),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search categories...',
                  prefixIcon: const Icon(Icons.search, size: 19),
                  isDense: true,
                  filled: true,
                  fillColor: MoneyDesignColors.offWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: MoneyDesignColors.borderGrey),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: MoneyDesignColors.borderGrey),
                  ),
                ),
              ),
            ],

            if (filtered.isNotEmpty) ...[
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    color: MoneyDesignColors.borderGrey,
                  ),
                  itemBuilder: (context, index) {
                    final cat = filtered[index];
                    final selected = cat.id == widget.selectedCategoryId;
                    final existingAmt = widget.existingBudgets[cat.id];
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(
                        selected
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 19,
                        color: selected
                            ? MoneyDesignColors.tealPrimary
                            : MoneyDesignColors.mutedText,
                      ),
                      title: Text(
                        cat.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: MoneyDesignColors.textPrimary,
                        ),
                      ),
                      trailing: existingAmt != null
                          ? Text(
                              '${AppFormatters.currency(existingAmt, symbol: widget.currencySymbol)} · Edit',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: MoneyDesignColors.tealPrimary,
                              ),
                            )
                          : null,
                      onTap: () => Navigator.pop(
                        context,
                        _CategoryPickResult(categoryId: cat.id),
                      ),
                    );
                  },
                ),
              ),
            ] else if (widget.categories.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No matching categories found.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: MoneyDesignColors.mutedText,
                  ),
                ),
              ),
            ],

            const Divider(height: 16, color: MoneyDesignColors.borderGrey),

            if (!_showCreateField)
              ListTile(
                key: const Key('budget_create_category_row'),
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(
                  Icons.add_circle_outline,
                  color: MoneyDesignColors.tealPrimary,
                  size: 20,
                ),
                title: const Text(
                  'Create New Category',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
                onTap: () => setState(() => _showCreateField = true),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('budget_new_category_input'),
                          controller: _newNameController,
                          autofocus: true,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) {
                            if (_createError != null) {
                              setState(() => _createError = null);
                            }
                          },
                          decoration: InputDecoration(
                            hintText: 'Category name (e.g. Education)',
                            errorText: _createError,
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: MoneyDesignColors.borderGrey,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const Key('budget_new_category_add_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: MoneyDesignColors.tealPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          final trimmed = _newNameController.text
                              .trim()
                              .replaceAll(RegExp(r'\s+'), ' ');
                          if (trimmed.isEmpty) {
                            setState(
                              () => _createError = 'Enter a category name',
                            );
                            return;
                          }
                          final existingMatch = widget.categories
                              .where(
                                (c) =>
                                    c.name.trim().toLowerCase() ==
                                    trimmed.toLowerCase(),
                              )
                              .firstOrNull;
                          if (existingMatch != null) {
                            Navigator.pop(
                              context,
                              _CategoryPickResult(categoryId: existingMatch.id),
                            );
                            return;
                          }
                          Navigator.pop(
                            context,
                            _CategoryPickResult(createdName: trimmed),
                          );
                        },
                        child: const Text('Use'),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
