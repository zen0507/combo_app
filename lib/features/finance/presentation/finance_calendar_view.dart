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

/// Monthly Financial Calendar integrated inside the Money screen:
/// - 7-column Sunday-to-Saturday grid
/// - Previous / next month navigation bar (`< 01-Dec-2026 -> 31-Dec-2026 >`)
/// - Shows real daily income/expense amounts on dates with transactions (empty otherwise)
/// - Tapping any date shows daily Income, Expense, Balance & transaction list
/// - Sticky bottom monthly totals bar (`Total Income | Total Expense | Balance`)
class FinanceCalendarView extends ConsumerStatefulWidget {
  const FinanceCalendarView({super.key});

  @override
  ConsumerState<FinanceCalendarView> createState() =>
      _FinanceCalendarViewState();
}

class _FinanceCalendarViewState extends ConsumerState<FinanceCalendarView> {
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
    final symbol = prefs.currencySymbol;
    final allRows = ref.watch(financeAllTransactionsProvider).value ?? [];

    final monthStart = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final monthEnd =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0, 23, 59, 59);
    final daysInMonth = monthEnd.day;

    // Aggregate daily & monthly totals from actual persisted transactions
    final byDay = <DateTime, List<TransactionWithCategory>>{};
    final dailyTotals = <DateTime, ({double income, double expense})>{};
    var monthIncome = 0.0;
    var monthExpense = 0.0;

    for (final row in allRows) {
      final tx = row.transaction;
      final dt = tx.transactionDate;
      if (dt.isBefore(monthStart) || dt.isAfter(monthEnd)) continue;

      final dayKey = DateTime(dt.year, dt.month, dt.day);
      byDay.putIfAbsent(dayKey, () => []).add(row);
      final prev = dailyTotals[dayKey] ?? (income: 0.0, expense: 0.0);
      if (tx.type == TransactionType.income) {
        monthIncome += tx.amount;
        dailyTotals[dayKey] = (
          income: prev.income + tx.amount,
          expense: prev.expense,
        );
      } else {
        monthExpense += tx.amount;
        dailyTotals[dayKey] = (
          income: prev.income,
          expense: prev.expense + tx.amount,
        );
      }
    }

    final monthBalance = monthIncome - monthExpense;

    // Sunday = 0 .. Saturday = 6 leading empty cells
    final leadingEmpty = monthStart.weekday % 7;
    final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;
    final now = DateTime.now();
    final todayKey = DateTime(now.year, now.month, now.day);

    final selectedRows = byDay[_selectedDate] ?? const [];
    final selectedDaySums =
        dailyTotals[_selectedDate] ?? (income: 0.0, expense: 0.0);
    final selectedBalance = selectedDaySums.income - selectedDaySums.expense;

    return Column(
      children: [
        // Dark-teal month navigation strip
        Container(
          color: MoneyDesignColors.tealPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous Month',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _visibleMonth =
                      DateTime(_visibleMonth.year, _visibleMonth.month - 1, 1);
                  _selectedDate = DateTime(
                    _visibleMonth.year,
                    _visibleMonth.month,
                    1,
                  );
                }),
                icon: const Icon(Icons.chevron_left, color: Colors.white),
              ),
              Expanded(
                child: Text(
                  '${DateFormat('dd-MMM-yyyy').format(monthStart)} -> ${DateFormat('dd-MMM-yyyy').format(monthEnd)}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next Month',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _visibleMonth =
                      DateTime(_visibleMonth.year, _visibleMonth.month + 1, 1);
                  _selectedDate = DateTime(
                    _visibleMonth.year,
                    _visibleMonth.month,
                    1,
                  );
                }),
                icon: const Icon(Icons.chevron_right, color: Colors.white),
              ),
            ],
          ),
        ),

        // Weekday headers (Sun - Sat)
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: const Row(
            children: [
              _WeekdayLabel('Sun'),
              _WeekdayLabel('Mon'),
              _WeekdayLabel('Tue'),
              _WeekdayLabel('Wed'),
              _WeekdayLabel('Thu'),
              _WeekdayLabel('Fri'),
              _WeekdayLabel('Sat'),
            ],
          ),
        ),
        const Divider(height: 1, color: MoneyDesignColors.borderGrey),

        // Scrollable calendar grid + Selected Day summary
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Calendar Grid
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: totalCells,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 3,
                      crossAxisSpacing: 3,
                      mainAxisExtent: 58,
                    ),
                  itemBuilder: (context, index) {
                    final dayNumber = index - leadingEmpty + 1;
                    if (dayNumber < 1 || dayNumber > daysInMonth) {
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: MoneyDesignColors.borderGrey
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      );
                    }

                    final date = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month,
                      dayNumber,
                    );
                    final isToday = date == todayKey;
                    final isSelected = date == _selectedDate;
                    final sums = dailyTotals[date];
                    final income = sums?.income ?? 0.0;
                    final expense = sums?.expense ?? 0.0;

                    return InkWell(
                      borderRadius: BorderRadius.circular(5),
                      onTap: () => setState(() => _selectedDate = date),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? MoneyDesignColors.tileBg
                              : Colors.white,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isSelected
                                ? MoneyDesignColors.tealPrimary
                                : (isToday
                                    ? MoneyDesignColors.tealPrimary
                                        .withValues(alpha: 0.5)
                                    : MoneyDesignColors.borderGrey),
                            width: isSelected ? 1.4 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$dayNumber',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isToday || isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isToday || isSelected
                                    ? MoneyDesignColors.tealPrimary
                                    : MoneyDesignColors.textPrimary,
                              ),
                            ),
                            if (income > 0 || expense > 0)
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (income > 0)
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '+${_compactNumber(income)}',
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: MoneyDesignColors.incomeGreen,
                                        ),
                                      ),
                                    ),
                                  if (expense > 0)
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _compactNumber(expense),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: MoneyDesignColors.expenseRed,
                                        ),
                                      ),
                                    ),
                                ],
                              )
                            else
                              const SizedBox.shrink(),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Selected Date Transactions & Totals
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Container(
                  padding: const EdgeInsets.all(14),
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
                          Expanded(
                            child: Text(
                              DateFormat('EEE, d MMM yyyy')
                                  .format(_selectedDate),
                              style: const TextStyle(
                                fontSize: 14.5,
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
                            onPressed: () => showTransactionEditorSheet(
                              context,
                              initialType: TransactionType.expense,
                              initialDate: _selectedDate,
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add'),
                          ),
                        ],
                      ),
                      if (selectedRows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            'No transactions on this date.',
                            style: TextStyle(
                              fontSize: 13,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ),
                        )
                      else ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: _DayStat(
                                label: 'Income',
                                value: AppFormatters.currency(
                                  selectedDaySums.income,
                                  symbol: symbol,
                                ),
                                color: MoneyDesignColors.incomeGreen,
                              ),
                            ),
                            Expanded(
                              child: _DayStat(
                                label: 'Expense',
                                value: AppFormatters.currency(
                                  selectedDaySums.expense,
                                  symbol: symbol,
                                ),
                                color: MoneyDesignColors.expenseRed,
                              ),
                            ),
                            Expanded(
                              child: _DayStat(
                                label: 'Balance',
                                value: AppFormatters.currency(
                                  selectedBalance,
                                  symbol: symbol,
                                ),
                                color: selectedBalance >= 0
                                    ? MoneyDesignColors.incomeGreen
                                    : MoneyDesignColors.expenseRed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(
                          height: 1,
                          color: MoneyDesignColors.borderGrey,
                        ),
                        for (var i = 0; i < selectedRows.length; i++) ...[
                          InkWell(
                            onTap: () => showTransactionDetailsSheet(
                              context,
                              row: selectedRows[i],
                              currencySymbol: symbol,
                              onDelete: () => _confirmDelete(
                                selectedRows[i].transaction,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          selectedRows[i].transaction.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color:
                                                MoneyDesignColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          selectedRows[i].category?.name ??
                                              'Uncategorized',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: MoneyDesignColors.mutedText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${selectedRows[i].transaction.type == TransactionType.income ? '+' : '-'} ${AppFormatters.currency(selectedRows[i].transaction.amount, symbol: symbol)}',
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
                            const Divider(
                              height: 1,
                              color: MoneyDesignColors.borderGrey,
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              ],
            ),
          ),
        ),

        // Bottom Monthly Totals Summary Bar (matching Calendar reference screenshot)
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
                child: _BottomTotalColumn(
                  label: 'Total Income',
                  value: AppFormatters.currency(monthIncome, symbol: symbol),
                  color: MoneyDesignColors.incomeGreen,
                ),
              ),
              Container(
                width: 1,
                height: 28,
                color: MoneyDesignColors.borderGrey,
              ),
              Expanded(
                child: _BottomTotalColumn(
                  label: 'Total Expense',
                  value: AppFormatters.currency(monthExpense, symbol: symbol),
                  color: MoneyDesignColors.expenseRed,
                ),
              ),
              Container(
                width: 1,
                height: 28,
                color: MoneyDesignColors.borderGrey,
              ),
              Expanded(
                child: _BottomTotalColumn(
                  label: 'Balance',
                  value: AppFormatters.currency(monthBalance, symbol: symbol),
                  color: monthBalance >= 0
                      ? MoneyDesignColors.incomeGreen
                      : MoneyDesignColors.expenseRed,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _compactNumber(double val) {
    if (val == val.roundToDouble()) {
      return NumberFormat.decimalPattern('en_IN').format(val.round());
    }
    return NumberFormat('#,##0.##', 'en_IN').format(val);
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
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: MoneyDesignColors.textPrimary,
        ),
      ),
    );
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: MoneyDesignColors.mutedText,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _BottomTotalColumn extends StatelessWidget {
  const _BottomTotalColumn({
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
            maxLines: 1,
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
