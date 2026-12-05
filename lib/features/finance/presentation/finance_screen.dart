import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'all_transactions_screen.dart';
import 'budgets_screen.dart';
import 'finance_calendar_view.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Minimalistic Main Finance Screen with two clean tabs:
/// - OVERVIEW: Compact Balance/Income/Expenses + Quick Add Expense / Add Income + Recent Transactions
/// - CALENDAR: Interactive Monthly Financial Calendar with daily income/expense amounts
/// - Menu: All Transactions, Budgets, Financial Reports, Finance Settings
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _showReports = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final filter = ref.watch(financeFilterProvider);
    final transactionsAsync = ref.watch(financeTransactionsProvider);
    final periodSummaryAsync = ref.watch(financePeriodSummaryProvider);

    final summary = periodSummaryAsync.value ??
        const FinanceSummary(
          totalIncome: 0,
          totalExpense: 0,
          transactionCount: 0,
        );
    final transactions = transactionsAsync.value ?? [];
    final recentTransactions = transactions.take(10).toList();

    if (_showReports) {
      return FinanceStatisticsView(
        transactions: transactions,
        period: filter.period,
        currencySymbol: prefs.currencySymbol,
        chartType: filter.chartType,
        onPeriodChanged: (p) =>
            ref.read(financeFilterProvider.notifier).setPeriod(p),
        onChartTypeChanged: (t) =>
            ref.read(financeFilterProvider.notifier).setChartType(t),
        onTapEntry: (row) => showTransactionDetailsSheet(
          context,
          row: row,
          currencySymbol: prefs.currencySymbol,
          onDelete: () => _confirmDelete(row.transaction),
        ),
        onBack: () => setState(() => _showReports = false),
        onOpenCategories: _showCategoriesDialog,
      );
    }

    return Scaffold(
      backgroundColor: MoneyDesignColors.offWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 16,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Money',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: MoneyDesignColors.textPrimary,
              ),
            ),
            Text(
              'Offline · On device',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: MoneyDesignColors.mutedText,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            key: const Key('finance_menu_button'),
            tooltip: 'Finance Menu',
            icon: const Icon(
              Icons.more_vert_rounded,
              color: MoneyDesignColors.textPrimary,
            ),
            onSelected: _handleMenuSelection,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'all_transactions',
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 19),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'All Transactions',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'budgets',
                child: Row(
                  children: [
                    Icon(Icons.pie_chart_outline, size: 19),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Budgets',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'reports',
                child: Row(
                  children: [
                    Icon(Icons.bar_chart_rounded, size: 19),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Financial Reports',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, size: 19),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Finance Settings',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Container(
            color: Colors.white,
            child: Column(
              children: [
                TabBar(
                  controller: _tabController,
                  indicatorColor: MoneyDesignColors.tealPrimary,
                  indicatorWeight: 2.5,
                  labelColor: MoneyDesignColors.tealPrimary,
                  unselectedLabelColor: MoneyDesignColors.mutedText,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                  tabs: const [
                    Tab(height: 42, text: 'OVERVIEW'),
                    Tab(height: 42, text: 'CALENDAR'),
                  ],
                ),
                const Divider(height: 1, color: MoneyDesignColors.borderGrey),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Minimal Overview + Quick Actions + Recent Transactions
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              _CompactOverviewCard(
                summary: summary,
                period: filter.period,
                currencySymbol: prefs.currencySymbol,
                onCyclePeriod: _cyclePeriod,
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('money_add_expense_btn'),
                      style: FilledButton.styleFrom(
                        backgroundColor: MoneyDesignColors.tealPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => showTransactionEditorSheet(
                        context,
                        initialType: TransactionType.expense,
                      ),
                      icon: const Icon(Icons.remove_circle_outline, size: 18),
                      label: const Text(
                        'Add Expense',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('money_add_income_btn'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: MoneyDesignColors.tealPrimary,
                        side: const BorderSide(
                          color: MoneyDesignColors.tealPrimary,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => showTransactionEditorSheet(
                        context,
                        initialType: TransactionType.income,
                      ),
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text(
                        'Add Income',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recent Transactions',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: MoneyDesignColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: MoneyDesignColors.tealPrimary,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _openAllTransactions,
                    child: const Text(
                      'See All',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (transactionsAsync.isLoading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (recentTransactions.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: MoneyDesignColors.borderGrey),
                  ),
                  child: EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: 'No Transactions Yet',
                    message:
                        'Use Add Expense or Add Income above to record your first entry.',
                    actionLabel: 'Add Expense',
                    onAction: () => showTransactionEditorSheet(
                      context,
                      initialType: TransactionType.expense,
                    ),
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
                      for (var i = 0; i < recentTransactions.length; i++) ...[
                        _MinimalTransactionRow(
                          row: recentTransactions[i],
                          currencySymbol: prefs.currencySymbol,
                          onTap: () => showTransactionDetailsSheet(
                            context,
                            row: recentTransactions[i],
                            currencySymbol: prefs.currencySymbol,
                            onDelete: () => _confirmDelete(
                              recentTransactions[i].transaction,
                            ),
                          ),
                          onLongPress: () => _confirmDelete(
                            recentTransactions[i].transaction,
                          ),
                        ),
                        if (i < recentTransactions.length - 1)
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

          // Tab 2: Integrated Financial Calendar
          const FinanceCalendarView(),
        ],
      ),
    );
  }

  void _handleMenuSelection(String value) {
    switch (value) {
      case 'all_transactions':
        _openAllTransactions();
      case 'budgets':
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const BudgetsScreen()),
        );
      case 'reports':
        setState(() => _showReports = true);
      case 'settings':
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.push('/settings?scope=money');
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const SettingsScreen(scope: SettingsScope.money),
            ),
          );
        }
    }
  }

  void _openAllTransactions() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AllTransactionsScreen()),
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

class _CompactOverviewCard extends StatelessWidget {
  const _CompactOverviewCard({
    required this.summary,
    required this.period,
    required this.currencySymbol,
    required this.onCyclePeriod,
  });

  final FinanceSummary summary;
  final FinancePeriod period;
  final String currencySymbol;
  final VoidCallback onCyclePeriod;

  @override
  Widget build(BuildContext context) {
    final periodLabel = switch (period) {
      FinancePeriod.daily => 'Today',
      FinancePeriod.weekly => 'This Week',
      FinancePeriod.monthly => 'This Month',
      FinancePeriod.all => 'All Time',
      FinancePeriod.custom => 'Custom',
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MoneyDesignColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total Balance',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: MoneyDesignColors.mutedText,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onCyclePeriod,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: MoneyDesignColors.offWhite,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: MoneyDesignColors.borderGrey),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        periodLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: MoneyDesignColors.tealPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        size: 14,
                        color: MoneyDesignColors.tealPrimary,
                      ),
                    ],
                  ),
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
                fontSize: 27,
                fontWeight: FontWeight.w700,
                color: MoneyDesignColors.tealPrimary,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: MoneyDesignColors.borderGrey),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _OverviewMetric(
                  label: 'Total Income',
                  amount: AppFormatters.currency(
                    summary.totalIncome,
                    symbol: currencySymbol,
                  ),
                  color: MoneyDesignColors.incomeGreen,
                  icon: Icons.south_west_rounded,
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: MoneyDesignColors.borderGrey,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _OverviewMetric(
                  label: 'Total Expenses',
                  amount: AppFormatters.currency(
                    summary.totalExpense,
                    symbol: currencySymbol,
                  ),
                  color: MoneyDesignColors.expenseRed,
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  final String label;
  final String amount;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: MoneyDesignColors.mutedText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount,
            maxLines: 1,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _MinimalTransactionRow extends StatelessWidget {
  const _MinimalTransactionRow({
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
    final categoryName = row.category?.name ?? 'Uncategorized';
    final dateStr = AppFormatters.relativeDay(tx.transactionDate);

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: MoneyDesignColors.offWhite,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: MoneyDesignColors.borderGrey),
              ),
              child: Icon(
                isIncome
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                size: 16,
                color: isIncome
                    ? MoneyDesignColors.incomeGreen
                    : MoneyDesignColors.expenseRed,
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
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: MoneyDesignColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$categoryName · $dateStr',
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
              '${isIncome ? '+' : '-'} ${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
              style: TextStyle(
                fontSize: 14.5,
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
                    style: FilledButton.styleFrom(
                      backgroundColor: MoneyDesignColors.tealPrimary,
                    ),
                    onPressed: () async {
                      final name = _nameController.text.trim();
                      if (name.isEmpty) return;
                      await ref.read(financeRepositoryProvider).createCategory(
                            name: name,
                            type: _type,
                            budgetAmount: 0.0,
                            colorValue: _type == TransactionType.income
                                ? MoneyDesignColors.incomeGreen.toARGB32()
                                : MoneyDesignColors.tealPrimary.toARGB32(),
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
