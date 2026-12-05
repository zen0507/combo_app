import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_charts.dart';
import 'finance_transaction_sheet.dart';

/// Monthly Financial Calendar integrated below existing Home Dashboard sections.
/// - Sunday..Saturday grid with Previous/Next month navigation
/// - Shows real daily income/expense amounts on dates with transactions;
///   leaves empty dates blank (no ₹0 or placeholder text)
/// - Selecting a date displays daily Income, Expenses, Balance, and transactions
class HomeFinancialCalendarCard extends ConsumerStatefulWidget {
  const HomeFinancialCalendarCard({super.key});

  @override
  ConsumerState<HomeFinancialCalendarCard> createState() =>
      _HomeFinancialCalendarCardState();
}

class _HomeFinancialCalendarCardState
    extends ConsumerState<HomeFinancialCalendarCard> {
  late DateTime _visibleMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final currencySymbol = prefs.currencySymbol;
    final allRows = ref.watch(financeAllTransactionsProvider).value ?? [];
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // Group transactions by normalized calendar day (year, month, day)
    final txByDay = <DateTime, List<TransactionWithCategory>>{};
    final dailyTotals = <DateTime, ({double income, double expense})>{};
    var monthIncome = 0.0;
    var monthExpense = 0.0;

    for (final row in allRows) {
      final dt = row.transaction.transactionDate;
      final dayKey = DateTime(dt.year, dt.month, dt.day);
      txByDay.putIfAbsent(dayKey, () => []).add(row);
      final prev = dailyTotals[dayKey] ?? (income: 0.0, expense: 0.0);
      if (row.transaction.type == TransactionType.income) {
        dailyTotals[dayKey] =
            (income: prev.income + row.transaction.amount, expense: prev.expense);
        if (dt.year == _visibleMonth.year && dt.month == _visibleMonth.month) {
          monthIncome += row.transaction.amount;
        }
      } else {
        dailyTotals[dayKey] =
            (income: prev.income, expense: prev.expense + row.transaction.amount);
        if (dt.year == _visibleMonth.year && dt.month == _visibleMonth.month) {
          monthExpense += row.transaction.amount;
        }
      }
    }

    final firstOfMonth = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    // Sunday -> 0, Monday -> 1, ..., Saturday -> 6
    final leadingEmpty = firstOfMonth.weekday % 7;
    final totalCells = leadingEmpty + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final now = DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);

    final selectedRows = txByDay[_selectedDate] ?? const [];
    final selectedTotals =
        dailyTotals[_selectedDate] ?? (income: 0.0, expense: 0.0);
    final selectedBalance = selectedTotals.income - selectedTotals.expense;

    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header & Month Navigation
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Financial Calendar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('calendar_prev_month'),
                  tooltip: 'Previous Month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month - 1,
                      1,
                    );
                  }),
                  icon: const Icon(Icons.chevron_left, size: 20),
                ),
                Text(
                  DateFormat('MMM yyyy').format(_visibleMonth),
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: MoneyDesignColors.tealPrimary,
                  ),
                ),
                IconButton(
                  key: const Key('calendar_next_month'),
                  tooltip: 'Next Month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month + 1,
                      1,
                    );
                  }),
                  icon: const Icon(Icons.chevron_right, size: 20),
                ),
              ],
            ),

            // Monthly Income & Expense Summary Strip
            Row(
              children: [
                Expanded(
                  child: Text(
                    'In: ${AppFormatters.currency(monthIncome, symbol: currencySymbol)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: MoneyDesignColors.incomeGreen,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Out: ${AppFormatters.currency(monthExpense, symbol: currencySymbol)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: MoneyDesignColors.expenseRed,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Weekday Headers (Sun - Sat)
            Row(
              children: [
                for (final label in weekdays)
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            // 7-Column Calendar Grid
            for (var r = 0; r < rowCount; r++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: Builder(
                        builder: (_) {
                          final cellIndex = r * 7 + c;
                          final dayNum = cellIndex - leadingEmpty + 1;
                          if (dayNum < 1 || dayNum > daysInMonth) {
                            return const SizedBox(height: 52);
                          }
                          final cellDate = DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month,
                            dayNum,
                          );
                          final totals = dailyTotals[cellDate];
                          final hasIncome = (totals?.income ?? 0) > 0;
                          final hasExpense = (totals?.expense ?? 0) > 0;
                          final isToday = cellDate == todayDay;
                          final isSelected = cellDate == _selectedDate;

                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () =>
                                setState(() => _selectedDate = cellDate),
                            child: Container(
                              height: 52,
                              margin: const EdgeInsets.all(1.5),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? MoneyDesignColors.tealPrimary
                                        .withValues(alpha: 0.12)
                                    : null,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isToday
                                      ? MoneyDesignColors.tealPrimary
                                      : (isSelected
                                          ? MoneyDesignColors.tealPrimary
                                              .withValues(alpha: 0.45)
                                          : colorScheme.outlineVariant
                                              .withValues(alpha: 0.45)),
                                  width: isToday ? 1.4 : 0.8,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    '$dayNum',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isToday || isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isToday || isSelected
                                          ? MoneyDesignColors.tealPrimary
                                          : colorScheme.onSurface,
                                    ),
                                  ),
                                  if (hasIncome)
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '+${_compactAmount(totals!.income, currencySymbol)}',
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: MoneyDesignColors.incomeGreen,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (hasExpense)
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '-${_compactAmount(totals!.expense, currencySymbol)}',
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: MoneyDesignColors.expenseRed,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Divider(color: colorScheme.outlineVariant, height: 1),
            const SizedBox(height: 12),

            // Selected Date Summary & Transactions
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('EEE, d MMM yyyy').format(_selectedDate),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: MoneyDesignColors.tealPrimary,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => showTransactionEditorSheet(
                    context,
                    initialDate: _selectedDate,
                  ),
                  icon: const Icon(Icons.add, size: 17),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 6),

            if (selectedRows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No transactions on this date.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else ...[
              // Day Income / Expenses / Balance Row
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _DayStat(
                        label: 'Income',
                        value: AppFormatters.currency(
                          selectedTotals.income,
                          symbol: currencySymbol,
                        ),
                        color: MoneyDesignColors.incomeGreen,
                      ),
                    ),
                    Expanded(
                      child: _DayStat(
                        label: 'Expenses',
                        value: AppFormatters.currency(
                          selectedTotals.expense,
                          symbol: currencySymbol,
                        ),
                        color: MoneyDesignColors.expenseRed,
                      ),
                    ),
                    Expanded(
                      child: _DayStat(
                        label: 'Balance',
                        value: AppFormatters.currency(
                          selectedBalance,
                          symbol: currencySymbol,
                        ),
                        color: MoneyDesignColors.tealPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              for (var i = 0; i < selectedRows.length; i++) ...[
                InkWell(
                  onTap: () => showTransactionDetailsSheet(
                    context,
                    row: selectedRows[i],
                    currencySymbol: currencySymbol,
                    onDelete: () => _deleteTx(
                      context,
                      ref,
                      selectedRows[i].transaction,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedRows[i].transaction.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                selectedRows[i].category?.name ??
                                    'Uncategorized',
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
                          '${selectedRows[i].transaction.type == TransactionType.income ? '+' : '-'} ${AppFormatters.currency(selectedRows[i].transaction.amount, symbol: currencySymbol)}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: selectedRows[i].transaction.type ==
                                    TransactionType.income
                                ? MoneyDesignColors.incomeGreen
                                : MoneyDesignColors.expenseRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < selectedRows.length - 1)
                  Divider(color: colorScheme.outlineVariant, height: 1),
              ],
            ],
          ],
        ),
      ),
    );
  }

  String _compactAmount(double amount, String symbol) {
    if (amount >= 100000) {
      return '$symbol${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      return '$symbol${(amount / 1000).toStringAsFixed(1)}k';
    }
    if (amount == amount.roundToDouble()) {
      return '$symbol${amount.toStringAsFixed(0)}';
    }
    return '$symbol${amount.toStringAsFixed(0)}';
  }

  Future<void> _deleteTx(
    BuildContext context,
    WidgetRef ref,
    FinanceTransaction tx,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Transaction?',
      message: 'Remove "${tx.title}" from your ledger?',
    );
    if (ok) {
      await ref.read(financeRepositoryProvider).deleteTransaction(tx.id);
    }
  }
}

class _DayStat extends StatelessWidget {
  const _DayStat({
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
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
