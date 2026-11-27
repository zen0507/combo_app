import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Finance Management screen for income, expenses, custom categories,
/// daily/weekly/monthly summaries, charts, and filtered transaction history.
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final filter = ref.watch(financeFilterProvider);
    final categoriesAsync = ref.watch(financeCategoriesProvider);
    final transactionsAsync = ref.watch(financeTransactionsProvider);
    final periodSummaryAsync = ref.watch(financePeriodSummaryProvider);

    final periodSummary = periodSummaryAsync.value ??
        const FinanceSummary(
          totalIncome: 0,
          totalExpense: 0,
          transactionCount: 0,
        );
    final transactions = transactionsAsync.value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finance Management'),
        actions: [
          IconButton(
            tooltip: 'Manage Categories',
            icon: const Icon(Icons.category_outlined),
            onPressed: _showCategoriesDialog,
          ),
          IconButton(
            tooltip: 'Custom Date Range',
            icon: const Icon(Icons.date_range_outlined),
            onPressed: _pickCustomDateRange,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
        children: [
          // Period switcher: Daily / Weekly / Monthly / All / Custom
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<FinancePeriod>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: FinancePeriod.daily, label: Text('Daily')),
                ButtonSegment(
                    value: FinancePeriod.weekly, label: Text('Weekly')),
                ButtonSegment(
                    value: FinancePeriod.monthly, label: Text('Monthly')),
                ButtonSegment(value: FinancePeriod.all, label: Text('All')),
                ButtonSegment(
                    value: FinancePeriod.custom, label: Text('Custom')),
              ],
              selected: {filter.period},
              onSelectionChanged: (set) {
                final chosen = set.first;
                if (chosen == FinancePeriod.custom) {
                  _pickCustomDateRange();
                } else {
                  ref.read(financeFilterProvider.notifier).setPeriod(chosen);
                }
              },
            ),
          ),
          const SizedBox(height: 14),

          // Summary Card
          _FinanceSummaryCard(
            summary: periodSummary,
            period: filter.period,
            currencySymbol: prefs.currencySymbol,
          ),
          const SizedBox(height: 14),

          // Charts Card
          FinanceChartsCard(
            summary: periodSummary,
            transactions: transactions,
            currencySymbol: prefs.currencySymbol,
            chartType: filter.chartType,
            onChartTypeChanged: (t) =>
                ref.read(financeFilterProvider.notifier).setChartType(t),
          ),
          const SizedBox(height: 18),

          // Search + Type + Category Filters
          SearchInputBar(
            controller: _searchController,
            hintText: 'Search transactions or notes...',
            onChanged: (q) =>
                ref.read(financeFilterProvider.notifier).setSearchQuery(q),
          ),
          const SizedBox(height: 10),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All Types'),
                  selected: filter.typeFilter == null,
                  onSelected: (_) => ref
                      .read(financeFilterProvider.notifier)
                      .setTypeFilter(null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Income'),
                  selected: filter.typeFilter == TransactionType.income,
                  onSelected: (_) => ref
                      .read(financeFilterProvider.notifier)
                      .setTypeFilter(
                        filter.typeFilter == TransactionType.income
                            ? null
                            : TransactionType.income,
                      ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Expenses'),
                  selected: filter.typeFilter == TransactionType.expense,
                  onSelected: (_) => ref
                      .read(financeFilterProvider.notifier)
                      .setTypeFilter(
                        filter.typeFilter == TransactionType.expense
                            ? null
                            : TransactionType.expense,
                      ),
                ),
                const SizedBox(width: 8),
                ...?categoriesAsync.value
                    ?.where(
                      (c) =>
                          filter.typeFilter == null ||
                          c.type == filter.typeFilter,
                    )
                    .map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat.name),
                          selected: filter.categoryId == cat.id,
                          onSelected: (_) => ref
                              .read(financeFilterProvider.notifier)
                              .setCategoryId(
                                filter.categoryId == cat.id ? null : cat.id,
                              ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          SectionHeader(
            title: 'Transaction History',
            subtitle: '${transactions.length} matching records',
          ),
          const SizedBox(height: 10),

          if (transactionsAsync.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (transactions.isEmpty)
            AppCard(
              child: EmptyStateView(
                icon: Icons.account_balance_wallet_outlined,
                title: 'No Transactions Found',
                message:
                    'Add income or expenses to track your cash flow and category breakdowns.',
                actionLabel: 'Add Transaction',
                onAction: () => showTransactionEditorSheet(context),
              ),
            )
          else
            Column(
              children: [
                for (final row in transactions) ...[
                  _TransactionTile(
                    row: row,
                    currencySymbol: prefs.currencySymbol,
                    onEdit: () => showTransactionEditorSheet(
                      context,
                      existing: row.transaction,
                    ),
                    onDelete: () => _confirmDelete(row.transaction),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTransactionEditorSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Entry'),
      ),
    );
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

class _FinanceSummaryCard extends StatelessWidget {
  const _FinanceSummaryCard({
    required this.summary,
    required this.period,
    required this.currencySymbol,
  });

  final FinanceSummary summary;
  final FinancePeriod period;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final periodLabel = switch (period) {
      FinancePeriod.daily => 'Today',
      FinancePeriod.weekly => 'This Week',
      FinancePeriod.monthly => 'This Month',
      FinancePeriod.all => 'All Time',
      FinancePeriod.custom => 'Custom Range',
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '$periodLabel Summary',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const Spacer(),
              Text(
                '${summary.transactionCount} entries',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AppFormatters.currency(summary.balance, symbol: currencySymbol),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: summary.balance >= 0
                      ? AppTheme.financeIncome
                      : AppTheme.financeExpense,
                ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryMiniStat(
                  label: 'Total Income',
                  value: AppFormatters.currency(
                    summary.totalIncome,
                    symbol: currencySymbol,
                  ),
                  color: AppTheme.financeIncome,
                  icon: Icons.south_west,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryMiniStat(
                  label: 'Total Expenses',
                  value: AppFormatters.currency(
                    summary.totalExpense,
                    symbol: currencySymbol,
                  ),
                  color: AppTheme.financeExpense,
                  icon: Icons.north_east,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryMiniStat extends StatelessWidget {
  const _SummaryMiniStat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.row,
    required this.currencySymbol,
    required this.onEdit,
    required this.onDelete,
  });

  final TransactionWithCategory row;
  final String currencySymbol;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;
    final color = isIncome ? AppTheme.financeIncome : AppTheme.financeExpense;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: onEdit,
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Color(
              row.category?.colorValue ?? color.toARGB32(),
            ).withValues(alpha: 0.15),
            child: Icon(
              isIncome ? Icons.arrow_downward : Icons.arrow_upward,
              color: color,
              size: 18,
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
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${row.category?.name ?? 'Uncategorized'} • ${AppFormatters.shortDate(tx.transactionDate)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'}${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
          ),
          IconButton(
            tooltip: 'Delete transaction',
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: onDelete,
          ),
        ],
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
        width: 360,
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
                                ? 0xFF1B8A5A
                                : 0xFFE53935,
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
