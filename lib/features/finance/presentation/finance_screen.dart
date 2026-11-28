import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/combo_top_bar.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Money (Finance Management) screen matching Screenshot 1:
/// - Emerald Jade background (#F6FBF7) & subtle borders (#C2DFCE)
/// - Balance card with + Add ₹ pill, Money in / Spent cards, Monthly budget bar
/// - Clean Recent entries card (green income, red expenses)
/// - Expandable Charts & Filters drawer keeping full analytics accessible
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showAnalyticsAndFilters = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = AppTheme.moneyPalette(brightness);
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
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime.now());
    final monthName = DateFormat('MMMM').format(DateTime.now());

    return Scaffold(
      backgroundColor: palette.surface,
      appBar: ComboTopBar(
        title: 'Money',
        palette: palette,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Balance & Budget Summary Card
          _MoneyHeroCard(
            summary: periodSummary,
            period: filter.period,
            monthName: monthName,
            currencySymbol: prefs.currencySymbol,
            monthlyBudget: prefs.monthlyBudget,
            palette: palette,
            onAddEntry: () => showTransactionEditorSheet(context),
            onEditBudget: () => _showBudgetDialog(prefs.monthlyBudget),
          ),
          const SizedBox(height: 18),

          // Recent entries header + optional Insights & Filters toggle
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent entries',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: palette.primary,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => setState(
                  () => _showAnalyticsAndFilters = !_showAnalyticsAndFilters,
                ),
                icon: Icon(
                  _showAnalyticsAndFilters
                      ? Icons.expand_less
                      : Icons.bar_chart_rounded,
                  size: 18,
                ),
                label: Text(
                  _showAnalyticsAndFilters ? 'Hide charts' : monthLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ],
          ),

          if (_showAnalyticsAndFilters) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.category_outlined, size: 16),
                    label: const Text('Categories'),
                    onPressed: _showCategoriesDialog,
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.date_range_outlined, size: 16),
                    label: const Text('Date Range'),
                    onPressed: _pickCustomDateRange,
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<FinancePeriod>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                          value: FinancePeriod.daily, label: Text('Daily')),
                      ButtonSegment(
                          value: FinancePeriod.weekly, label: Text('Weekly')),
                      ButtonSegment(
                          value: FinancePeriod.monthly, label: Text('Monthly')),
                      ButtonSegment(
                          value: FinancePeriod.all, label: Text('All')),
                    ],
                    selected: {
                      filter.period == FinancePeriod.custom
                          ? FinancePeriod.all
                          : filter.period,
                    },
                    onSelectionChanged: (set) => ref
                        .read(financeFilterProvider.notifier)
                        .setPeriod(set.first),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FinanceChartsCard(
              summary: periodSummary,
              transactions: transactions,
              currencySymbol: prefs.currencySymbol,
              chartType: filter.chartType,
              onChartTypeChanged: (t) =>
                  ref.read(financeFilterProvider.notifier).setChartType(t),
            ),
            const SizedBox(height: 12),
            SearchInputBar(
              controller: _searchController,
              hintText: 'Search transactions or notes...',
              onChanged: (q) =>
                  ref.read(financeFilterProvider.notifier).setSearchQuery(q),
            ),
            const SizedBox(height: 8),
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
          ],
          const SizedBox(height: 10),

          if (transactionsAsync.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (transactions.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: palette.outlineVariant),
              ),
              child: EmptyStateView(
                icon: Icons.account_balance_wallet_outlined,
                title: 'No Transactions Yet',
                message:
                    'Tap + Add ${prefs.currencySymbol} above to log income or expenses on this device.',
                actionLabel: 'Add ${prefs.currencySymbol}',
                onAction: () => showTransactionEditorSheet(context),
              ),
            )
          else
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: palette.outlineVariant),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < transactions.length; i++) ...[
                      _MoneyEntryRow(
                        row: transactions[i],
                        currencySymbol: prefs.currencySymbol,
                        palette: palette,
                        onEdit: () => showTransactionEditorSheet(
                          context,
                          existing: transactions[i].transaction,
                        ),
                        onDelete: () =>
                            _confirmDelete(transactions[i].transaction),
                      ),
                      if (i < transactions.length - 1)
                        Divider(color: palette.outlineVariant, height: 1),
                    ],
                  ],
                ),
              ),
            ),
        ],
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

  Future<void> _showBudgetDialog(double current) async {
    final newBudget = await showDialog<double>(
      context: context,
      builder: (_) => _BudgetEditDialog(initialBudget: current),
    );
    if (newBudget != null && newBudget > 0) {
      await ref.read(settingsRepositoryProvider).setMonthlyBudget(newBudget);
    }
  }
}

class _MoneyHeroCard extends StatelessWidget {
  const _MoneyHeroCard({
    required this.summary,
    required this.period,
    required this.monthName,
    required this.currencySymbol,
    required this.monthlyBudget,
    required this.palette,
    required this.onAddEntry,
    required this.onEditBudget,
  });

  final FinanceSummary summary;
  final FinancePeriod period;
  final String monthName;
  final String currencySymbol;
  final double monthlyBudget;
  final ModulePalette palette;
  final VoidCallback onAddEntry;
  final VoidCallback onEditBudget;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final periodTitle = switch (period) {
      FinancePeriod.daily => 'Today balance',
      FinancePeriod.weekly => 'This week balance',
      FinancePeriod.monthly => '$monthName balance',
      FinancePeriod.all => 'All time balance',
      FinancePeriod.custom => 'Selected balance',
    };
    final budgetPct = (summary.totalExpense / monthlyBudget).clamp(0.0, 1.0);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.fingerprint,
                              size: 16, color: palette.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              periodTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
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
                          AppFormatters.currency(
                            summary.balance,
                            symbol: currencySymbol,
                          ),
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('money_add_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onPressed: onAddEntry,
                  icon: const Icon(Icons.add, size: 17),
                  label: Text('Add $currencySymbol'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: palette.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: palette.container,
                          child: Icon(
                            Icons.south_west,
                            size: 16,
                            color: palette.onContainer,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Money in',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                AppFormatters.currency(
                                  summary.totalIncome,
                                  symbol: currencySymbol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: palette.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: palette.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: colorScheme.errorContainer,
                          child: Icon(
                            Icons.north_east,
                            size: 16,
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Spent',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                AppFormatters.currency(
                                  summary.totalExpense,
                                  symbol: currencySymbol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onEditBudget,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Monthly budget',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${AppFormatters.currency(summary.totalExpense, symbol: currencySymbol)} / ${AppFormatters.currency(monthlyBudget, symbol: currencySymbol)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: budgetPct,
                      minHeight: 8,
                      backgroundColor: palette.surfaceLow,
                      color: palette.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoneyEntryRow extends StatelessWidget {
  const _MoneyEntryRow({
    required this.row,
    required this.currencySymbol,
    required this.palette,
    required this.onEdit,
    required this.onDelete,
  });

  final TransactionWithCategory row;
  final String currencySymbol;
  final ModulePalette palette;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onEdit,
      onLongPress: onDelete,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isIncome ? palette.container : palette.surfaceLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isIncome ? Icons.account_balance : Icons.receipt_long_outlined,
                color: isIncome ? palette.onContainer : palette.primary,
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
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    '${row.category?.name ?? 'Uncategorized'} · ${AppFormatters.relativeDay(tx.transactionDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isIncome ? '+' : '-'}${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: isIncome ? palette.primary : colorScheme.error,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetEditDialog extends StatefulWidget {
  const _BudgetEditDialog({required this.initialBudget});

  final double initialBudget;

  @override
  State<_BudgetEditDialog> createState() => _BudgetEditDialogState();
}

class _BudgetEditDialogState extends State<_BudgetEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialBudget.toStringAsFixed(0),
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
      title: const Text('Monthly Budget Limit'),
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
                                ? 0xFF1E6042
                                : 0xFFBA1A1A,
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
