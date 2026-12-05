import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../data/finance_repository.dart';

/// Shared minimal palette for the Finance / Money module.
class MoneyDesignColors {
  MoneyDesignColors._();

  static const Color tealTop = Color(0xFF1F6B64);
  static const Color tealBottom = Color(0xFF185650);
  static const Color tealPrimary = Color(0xFF1B5E58);
  static const Color tealCard = Color(0xFF1B5E58);
  static const Color background = Color(0xFFF7F9F9);
  static const Color offWhite = Color(0xFFF7F9F9);
  static const Color tileBg = Color(0xFFF0F4F3);
  static const Color softRowBg = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF1A2221);
  static const Color incomeGreen = Color(0xFF1D7A4C);
  static const Color expenseRed = Color(0xFFC64545);
  static const Color borderGrey = Color(0xFFE1E7E6);
  static const Color mutedText = Color(0xFF64706F);
}

/// Statistics view matching Image 3:
/// - `Day` / `Week` / `Month` / `Year` period selector pills
/// - `Expense v` / `Income v` outlined dropdown
/// - Smooth curved #2F7E79 area LineChart with callout tooltip
/// - `Top Spending` section with highlighted #2F7E79 active card
class FinanceStatisticsView extends StatefulWidget {
  const FinanceStatisticsView({
    super.key,
    required this.transactions,
    required this.period,
    required this.currencySymbol,
    required this.chartType,
    required this.onPeriodChanged,
    required this.onChartTypeChanged,
    required this.onTapEntry,
    required this.onBack,
    required this.onOpenCategories,
  });

  final List<TransactionWithCategory> transactions;
  final FinancePeriod period;
  final String currencySymbol;
  final TransactionType chartType;
  final ValueChanged<FinancePeriod> onPeriodChanged;
  final ValueChanged<TransactionType> onChartTypeChanged;
  final ValueChanged<TransactionWithCategory> onTapEntry;
  final VoidCallback onBack;
  final VoidCallback onOpenCategories;

  @override
  State<FinanceStatisticsView> createState() => _FinanceStatisticsViewState();
}

class _FinanceStatisticsViewState extends State<FinanceStatisticsView> {
  bool _sortDescending = true;
  int _selectedTopIndex = 0;

  @override
  Widget build(BuildContext context) {
    final series = FinanceRepository.buildSeriesPoints(
      widget.transactions,
      widget.chartType,
      widget.period,
    );
    final topEntries = widget.transactions
        .where((t) => t.transaction.type == widget.chartType)
        .toList()
      ..sort(
        (a, b) => _sortDescending
            ? b.transaction.amount.compareTo(a.transaction.amount)
            : a.transaction.amount.compareTo(b.transaction.amount),
      );

    if (_selectedTopIndex >= topEntries.length) {
      _selectedTopIndex = 0;
    }

    final maxY = series.fold<double>(
      10,
      (prev, e) => e.amount > prev ? e.amount : prev,
    );

    return Scaffold(
      backgroundColor: MoneyDesignColors.background,
      appBar: AppBar(
        backgroundColor: MoneyDesignColors.background,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back to Money',
          icon: const Icon(Icons.chevron_left, color: Color(0xFF222222)),
          onPressed: widget.onBack,
        ),
        centerTitle: true,
        title: const Text(
          'Financial Reports',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: MoneyDesignColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Manage Categories',
            icon: const Icon(
              Icons.tune_rounded,
              color: Color(0xFF222222),
              size: 20,
            ),
            onPressed: widget.onOpenCategories,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          // Period Pills: Day | Week | Month | Year (All)
          Row(
            children: [
              _PeriodTabPill(
                label: 'Day',
                selected: widget.period == FinancePeriod.daily,
                onTap: () => widget.onPeriodChanged(FinancePeriod.daily),
              ),
              _PeriodTabPill(
                label: 'Week',
                selected: widget.period == FinancePeriod.weekly,
                onTap: () => widget.onPeriodChanged(FinancePeriod.weekly),
              ),
              _PeriodTabPill(
                label: 'Month',
                selected: widget.period == FinancePeriod.monthly,
                onTap: () => widget.onPeriodChanged(FinancePeriod.monthly),
              ),
              _PeriodTabPill(
                label: 'Year',
                selected: widget.period == FinancePeriod.all ||
                    widget.period == FinancePeriod.custom,
                onTap: () => widget.onPeriodChanged(FinancePeriod.all),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Right-aligned Expense / Income dropdown
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: MoneyDesignColors.borderGrey),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<TransactionType>(
                  value: widget.chartType,
                  icon: const Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: MoneyDesignColors.mutedText,
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: MoneyDesignColors.mutedText,
                  ),
                  onChanged: (v) {
                    if (v != null) widget.onChartTypeChanged(v);
                  },
                  items: const [
                    DropdownMenuItem(
                      value: TransactionType.expense,
                      child: Text('Expense'),
                    ),
                    DropdownMenuItem(
                      value: TransactionType.income,
                      child: Text('Income'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Smooth curved area LineChart
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY * 1.25,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFFF2F7F6),
                    tooltipBorder: const BorderSide(
                      color: MoneyDesignColors.tealPrimary,
                      width: 1,
                    ),
                    getTooltipItems: (spots) {
                      return spots
                          .map(
                            (s) => LineTooltipItem(
                              AppFormatters.currency(
                                s.y,
                                symbol: widget.currencySymbol,
                              ),
                              const TextStyle(
                                color: MoneyDesignColors.tealPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          )
                          .toList();
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= series.length) {
                          return const SizedBox.shrink();
                        }
                        if (series.length > 5 &&
                            idx % 2 != 0 &&
                            idx != series.length - 1) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            series[idx].label,
                            style: const TextStyle(
                              fontSize: 12,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < series.length; i++)
                        FlSpot(i.toDouble(), series[i].amount),
                    ],
                    isCurved: true,
                    curveSmoothness: 0.38,
                    color: MoneyDesignColors.tealPrimary,
                    barWidth: 2.2,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, pct, bar, idx) =>
                          FlDotCirclePainter(
                        radius: idx == series.length - 1 ? 5 : 3,
                        color: MoneyDesignColors.tealPrimary,
                        strokeWidth: 2.5,
                        strokeColor: Colors.white,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          MoneyDesignColors.tealPrimary.withValues(alpha: 0.28),
                          MoneyDesignColors.tealPrimary.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Top Spending / Top Income header + Sort toggle
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.chartType == TransactionType.expense
                      ? 'Top Spending'
                      : 'Top Income',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF222222),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Sort',
                onPressed: () =>
                    setState(() => _sortDescending = !_sortDescending),
                icon: const Icon(
                  Icons.swap_vert_rounded,
                  color: MoneyDesignColors.mutedText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (topEntries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No transactions in this period yet.',
                  style: TextStyle(color: MoneyDesignColors.mutedText),
                ),
              ),
            )
          else
            for (var i = 0; i < topEntries.length; i++) ...[
              _TopSpendingTile(
                row: topEntries[i],
                currencySymbol: widget.currencySymbol,
                highlighted: i == _selectedTopIndex,
                onTap: () {
                  setState(() => _selectedTopIndex = i);
                  widget.onTapEntry(topEntries[i]);
                },
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _PeriodTabPill extends StatelessWidget {
  const _PeriodTabPill({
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
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? MoneyDesignColors.tealPrimary
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? Colors.white : MoneyDesignColors.mutedText,
            ),
          ),
        ),
      ),
    );
  }
}

class _TopSpendingTile extends StatelessWidget {
  const _TopSpendingTile({
    required this.row,
    required this.currencySymbol,
    required this.highlighted,
    required this.onTap,
  });

  final TransactionWithCategory row;
  final String currencySymbol;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: highlighted
              ? MoneyDesignColors.tealPrimary
              : MoneyDesignColors.softRowBg,
          borderRadius: BorderRadius.circular(14),
          boxShadow: highlighted
              ? [
                  BoxShadow(
                    color: MoneyDesignColors.tealPrimary.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: highlighted
                    ? Colors.white.withValues(alpha: 0.2)
                    : MoneyDesignColors.tileBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isIncome
                    ? Icons.account_balance_wallet_outlined
                    : Icons.receipt_long_outlined,
                size: 20,
                color:
                    highlighted ? Colors.white : MoneyDesignColors.tealPrimary,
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
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color:
                          highlighted ? Colors.white : const Color(0xFF222222),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppFormatters.relativeDay(tx.transactionDate),
                    style: TextStyle(
                      fontSize: 12,
                      color: highlighted
                          ? Colors.white.withValues(alpha: 0.85)
                          : MoneyDesignColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isIncome ? '+ ' : '- '}${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: highlighted
                    ? Colors.white
                    : (isIncome
                        ? MoneyDesignColors.incomeGreen
                        : MoneyDesignColors.expenseRed),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
