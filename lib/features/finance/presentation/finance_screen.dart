import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/theme/app_theme.dart';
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

/// Minimalistic Main Finance Screen styled with Charcoal + Champagne tokens:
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
    final t = context.tokens;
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
        onChartTypeChanged: (type) =>
            ref.read(financeFilterProvider.notifier).setChartType(type),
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
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: AppSpacing.lg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Money',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Offline · On device',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: t.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            key: const Key('finance_menu_button'),
            tooltip: 'Finance Menu',
            icon: Icon(
              Icons.more_vert_rounded,
              color: t.textPrimary,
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
            color: t.surface,
            child: Column(
              children: [
                TabBar(
                  controller: _tabController,
                  indicatorColor: t.accent,
                  indicatorWeight: 2.5,
                  labelColor: t.textPrimary,
                  unselectedLabelColor: t.textSecondary,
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
                Divider(height: 1, color: t.border),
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
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            children: [
              _CompactOverviewCard(
                summary: summary,
                period: filter.period,
                currencySymbol: prefs.currencySymbol,
                onCyclePeriod: _cyclePeriod,
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('money_add_expense_btn'),
                      style: FilledButton.styleFrom(
                        backgroundColor: t.primary,
                        foregroundColor: t.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.button),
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
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('money_add_income_btn'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: t.surface,
                        foregroundColor: t.textPrimary,
                        side: BorderSide(color: t.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.button),
                        ),
                      ),
                      onPressed: () => showTransactionEditorSheet(
                        context,
                        initialType: TransactionType.income,
                      ),
                      icon: Icon(
                        Icons.add_circle_outline,
                        size: 18,
                        color: t.income,
                      ),
                      label: const Text(
                        'Add Income',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent Transactions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _openAllTransactions,
                    child: Text(
                      'See All',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: t.isDark ? t.accent : t.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              if (transactionsAsync.isLoading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (recentTransactions.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: t.border),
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
                    color: t.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: t.border),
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
                          Divider(height: 1, color: t.border),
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
    final t = context.tokens;
    final periodLabel = switch (period) {
      FinancePeriod.daily => 'Today',
      FinancePeriod.weekly => 'This Week',
      FinancePeriod.monthly => 'This Month',
      FinancePeriod.all => 'All Time',
      FinancePeriod.custom => 'Custom',
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Balance',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: t.textSecondary,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.small),
                onTap: onCyclePeriod,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: t.selected,
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    border: Border.all(color: t.accent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        periodLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 14,
                        color: t.textPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              AppFormatters.currency(summary.balance, symbol: currencySymbol),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: t.border),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _OverviewMetric(
                  label: 'Total Income',
                  amount: AppFormatters.currency(
                    summary.totalIncome,
                    symbol: currencySymbol,
                  ),
                  color: t.income,
                  icon: Icons.south_west_rounded,
                ),
              ),
              Container(width: 1, height: 34, color: t.border),
              const SizedBox(width: 14),
              Expanded(
                child: _OverviewMetric(
                  label: 'Total Expenses',
                  amount: AppFormatters.currency(
                    summary.totalExpense,
                    symbol: currencySymbol,
                  ),
                  color: t.expense,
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
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: t.textSecondary,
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
              fontSize: 16,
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
    final t = context.tokens;
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;
    final categoryName = row.category?.name ?? 'Uncategorized';
    final catColor = AppCategoryColors.forName(
      categoryName,
      storedColorValue: row.category?.colorValue,
    );
    final dateStr = AppFormatters.relativeDay(tx.transactionDate);

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppCategoryColors.iconBadgeBackground(
                  isIncome ? t.income : catColor,
                  t.brightness,
                ),
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: Icon(
                isIncome
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                size: 17,
                color: isIncome ? t.income : catColor,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title,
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
                    '$categoryName · $dateStr',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: t.textSecondary,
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
                color: isIncome ? t.income : t.expense,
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
    final t = context.tokens;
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
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: () async {
                      final name = _nameController.text.trim();
                      if (name.isEmpty) return;
                      await ref.read(financeRepositoryProvider).createCategory(
                            name: name,
                            type: _type,
                            budgetAmount: 0.0,
                            colorValue: AppCategoryColors.forName(name)
                                .toARGB32(),
                          );
                      _nameController.clear();
                    },
                    child: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              for (final cat in categories.where((c) => c.type == _type))
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 7,
                    backgroundColor: AppCategoryColors.forName(
                      cat.name,
                      storedColorValue: cat.colorValue,
                    ),
                  ),
                  title: Text(cat.name),
                  trailing: cat.isDefault
                      ? Text(
                          'Default',
                          style: TextStyle(fontSize: 12, color: t.textSecondary),
                        )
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
