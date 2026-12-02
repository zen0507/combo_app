import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_budget_sheet.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Money Screen matching the exact reference design and color palette:
/// - Pure white background (#FFFFFF)
/// - Curved teal header (#429690 -> #2A7C76) with decorative translucent circles
/// - Overlapping deep-teal Total Balance card (#2F7E79) with Income & Expenses
/// - Clean Transactions History list (+ green income / - red expenses)
/// - Circular + FAB (`money_add_button`) and Statistics screen toggle (`bar_chart_rounded`)
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  bool _showStatistics = false;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final filter = ref.watch(financeFilterProvider);
    final transactionsAsync = ref.watch(financeTransactionsProvider);
    final periodSummaryAsync = ref.watch(financePeriodSummaryProvider);
    final budgetOverview = ref.watch(financeBudgetOverviewProvider);

    final summary = periodSummaryAsync.value ??
        const FinanceSummary(
          totalIncome: 0,
          totalExpense: 0,
          transactionCount: 0,
        );
    final transactions = transactionsAsync.value ?? [];

    if (_showStatistics) {
      return FinanceStatisticsView(
        transactions: transactions,
        period: filter.period,
        currencySymbol: prefs.currencySymbol,
        chartType: filter.chartType,
        onPeriodChanged: (p) =>
            ref.read(financeFilterProvider.notifier).setPeriod(p),
        onChartTypeChanged: (t) =>
            ref.read(financeFilterProvider.notifier).setChartType(t),
        onTapEntry: (row) => showTransactionEditorSheet(
          context,
          existing: row.transaction,
        ),
        onBack: () => setState(() => _showStatistics = false),
        onOpenCategories: _showCategoriesDialog,
      );
    }

    return Scaffold(
      backgroundColor: MoneyDesignColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Curved Teal Header Backdrop
                Container(
                  height: 200,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        MoneyDesignColors.tealTop,
                        MoneyDesignColors.tealBottom,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.elliptical(280, 38),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Stack(
                      children: [
                        Positioned(
                          top: -40,
                          left: -30,
                          child: IgnorePointer(
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  width: 28,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Offline · On device',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.white70,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    SizedBox(height: 3),
                                    Text(
                                      'Money',
                                      style: TextStyle(
                                        fontSize: 22,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _HeaderGlassButton(
                                tooltip: 'Statistics',
                                icon: Icons.bar_chart_rounded,
                                onTap: () =>
                                    setState(() => _showStatistics = true),
                              ),
                              const SizedBox(width: 8),
                              _HeaderGlassButton(
                                tooltip: 'Money Settings',
                                icon: Icons.settings_outlined,
                                onTap: () =>
                                    context.push('/settings?scope=money'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Overlapping Floating Deep-Teal Total Balance Card
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 122, 20, 0),
                  child: _FloatingBalanceCard(
                    summary: summary,
                    period: filter.period,
                    currencySymbol: prefs.currencySymbol,
                    onCyclePeriod: _cyclePeriod,
                    onMenuAction: (action) {
                      switch (action) {
                        case 'statistics':
                          setState(() => _showStatistics = true);
                        case 'categories':
                          _showCategoriesDialog();
                        case 'range':
                          _pickCustomDateRange();
                        case 'budget':
                          showBudgetPlannerSheet(context);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

          // Monthly Budget Summary + Category Budgets Strip
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MoneyBudgetSummaryBanner(
                    overview: budgetOverview,
                    currencySymbol: prefs.currencySymbol,
                    onManageBudgets: () => showBudgetPlannerSheet(context),
                    onToggleMode: () => ref
                        .read(settingsRepositoryProvider)
                        .setBudgetMode(
                          budgetOverview.mode == BudgetMode.categoryDivided
                              ? 'single'
                              : 'category',
                        ),
                  ),
                  const SizedBox(height: 16),
                  MoneyCategoryBudgetsSection(
                    overview: budgetOverview,
                    currencySymbol: prefs.currencySymbol,
                    onAddCategoryBudget: () =>
                        showAddCategoryBudgetDialog(context, ref),
                    onTapCategory: (item) => showCategoryBudgetActionDialog(
                      context,
                      ref,
                      item,
                      prefs.currencySymbol,
                    ),
                    onOpenPlanner: () => showBudgetPlannerSheet(context),
                  ),
                ],
              ),
            ),
          ),

          // Transactions History Header
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Transactions History',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF222222),
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: MoneyDesignColors.mutedText,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => setState(() => _showStatistics = true),
                    child: const Text('See all'),
                  ),
                ],
              ),
            ),
          ),

          // Transactions List
          if (transactionsAsync.isLoading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (transactions.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              sliver: SliverToBoxAdapter(
                child: EmptyStateView(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'No Transactions Yet',
                  message: 'Tap + below to add your first income or expense.',
                  actionLabel: 'Add ${prefs.currencySymbol}',
                  onAction: () => showTransactionEditorSheet(context),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
              sliver: SliverList.separated(
                itemCount: transactions.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final row = transactions[index];
                  return _MoneyTransactionTile(
                    row: row,
                    currencySymbol: prefs.currencySymbol,
                    onTap: () => showTransactionEditorSheet(
                      context,
                      existing: row.transaction,
                    ),
                    onLongPress: () => _confirmDelete(row.transaction),
                  );
                },
              ),
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton(
        key: const Key('money_add_button'),
        heroTag: 'finance_fab',
        shape: const CircleBorder(),
        backgroundColor: MoneyDesignColors.tealPrimary,
        foregroundColor: Colors.white,
        elevation: 4,
        onPressed: () => showTransactionEditorSheet(context),
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }

  void _cyclePeriod() {
    final current = ref.read(financeFilterProvider).period;
    const order = [
      FinancePeriod.daily,
      FinancePeriod.weekly,
      FinancePeriod.monthly,
      FinancePeriod.all,
    ];
    final idx = order.indexOf(current);
    final next = order[(idx + 1) % order.length];
    ref.read(financeFilterProvider.notifier).setPeriod(next);
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: now,
      ),
    );
    if (picked != null) {
      ref
          .read(financeFilterProvider.notifier)
          .setCustomRange(picked.start, picked.end);
    }
  }

  Future<void> _confirmDelete(FinanceTransaction tx) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Transaction?',
      message: 'Remove "${tx.title}" from your ledger?',
    );
    if (ok) {
      await ref.read(financeRepositoryProvider).deleteTransaction(tx.id);
    }
  }

  Future<void> _showCategoriesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _ManageCategoriesDialog(),
    );
  }
}

class _HeaderGlassButton extends StatelessWidget {
  const _HeaderGlassButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _FloatingBalanceCard extends StatelessWidget {
  const _FloatingBalanceCard({
    required this.summary,
    required this.period,
    required this.currencySymbol,
    required this.onCyclePeriod,
    required this.onMenuAction,
  });

  final FinanceSummary summary;
  final FinancePeriod period;
  final String currencySymbol;
  final VoidCallback onCyclePeriod;
  final ValueChanged<String> onMenuAction;

  @override
  Widget build(BuildContext context) {
    final periodLabel = switch (period) {
      FinancePeriod.daily => 'Today Balance',
      FinancePeriod.weekly => 'Weekly Balance',
      FinancePeriod.monthly => 'Total Balance',
      FinancePeriod.all => 'All-Time Balance',
      FinancePeriod.custom => 'Custom Balance',
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 20),
      decoration: BoxDecoration(
        color: MoneyDesignColors.tealCard,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: MoneyDesignColors.tealCard.withValues(alpha: 0.34),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onCyclePeriod,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          periodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_up,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 28,
                height: 28,
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_horiz, color: Colors.white),
                  onSelected: onMenuAction,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'statistics',
                      child: Text('Statistics'),
                    ),
                    PopupMenuItem(
                      value: 'categories',
                      child: Text('Manage Categories'),
                    ),
                    PopupMenuItem(
                      value: 'range',
                      child: Text('Custom Date Range'),
                    ),
                    PopupMenuItem(
                      value: 'budget',
                      child: Text('Monthly Budget'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              AppFormatters.currency(summary.balance, symbol: currencySymbol),
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _CardMetricColumn(
                  icon: Icons.arrow_downward,
                  label: 'Income',
                  amount: AppFormatters.currency(
                    summary.totalIncome,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CardMetricColumn(
                  icon: Icons.arrow_upward,
                  label: 'Expenses',
                  amount: AppFormatters.currency(
                    summary.totalExpense,
                    symbol: currencySymbol,
                  ),
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardMetricColumn extends StatelessWidget {
  const _CardMetricColumn({
    required this.icon,
    required this.label,
    required this.amount,
    this.alignEnd = false,
  });

  final IconData icon;
  final String label;
  final String amount;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment:
              alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 14, color: Colors.white),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment:
                    alignEnd ? Alignment.centerRight : Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            amount,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _MoneyTransactionTile extends StatelessWidget {
  const _MoneyTransactionTile({
    required this.row,
    required this.currencySymbol,
    required this.onTap,
    required this.onLongPress,
  });

  final TransactionWithCategory row;
  final String currencySymbol;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: MoneyDesignColors.tileBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isIncome
                    ? Icons.south_west_rounded
                    : Icons.receipt_long_outlined,
                color: isIncome
                    ? MoneyDesignColors.incomeGreen
                    : MoneyDesignColors.tealPrimary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF222222),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    AppFormatters.relativeDay(tx.transactionDate),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: MoneyDesignColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${isIncome ? '+ ' : '- '}${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isIncome
                    ? MoneyDesignColors.incomeGreen
                    : MoneyDesignColors.expenseRed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageCategoriesDialog extends ConsumerStatefulWidget {
  const _ManageCategoriesDialog();

  @override
  ConsumerState<_ManageCategoriesDialog> createState() =>
      _ManageCategoriesDialogState();
}

class _ManageCategoriesDialogState
    extends ConsumerState<_ManageCategoriesDialog> {
  final TextEditingController _nameController = TextEditingController();
  TransactionType _type = TransactionType.expense;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(financeCategoriesProvider).value ?? [];
    return AlertDialog(
      title: const Text('Finance Categories'),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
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
                onSelectionChanged: (set) =>
                    setState(() => _type = set.first),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'New Category',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final name = _nameController.text.trim();
                      if (name.isEmpty) return;
                      await ref.read(financeRepositoryProvider).createCategory(
                            name: name,
                            type: _type,
                            colorValue: _type == TransactionType.income
                                ? MoneyDesignColors.incomeGreen.toARGB32()
                                : MoneyDesignColors.expenseRed.toARGB32(),
                          );
                      _nameController.clear();
                    },
                    child: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final cat in categories.where((c) => c.type == _type))
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 8,
                    backgroundColor: Color(cat.colorValue),
                  ),
                  title: Text(cat.name),
                  trailing: cat.isDefault
                      ? const Text('Default')
                      : IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => ref
                              .read(financeRepositoryProvider)
                              .deleteCategory(cat.id),
                        ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
