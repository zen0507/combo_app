import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../data/finance_repository.dart';

/// Financial Statistics & Trends view styled with Charcoal + Champagne tokens.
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
    final t = context.tokens;
    final series = FinanceRepository.buildSeriesPoints(
      widget.transactions,
      widget.chartType,
      widget.period,
    );
    final topEntries = widget.transactions
        .where((tx) => tx.transaction.type == widget.chartType)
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
    final lineColor =
        widget.chartType == TransactionType.income ? t.income : t.accent;

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.surface,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back to Finances',
          icon: Icon(Icons.chevron_left_rounded, color: t.textPrimary),
          onPressed: widget.onBack,
        ),
        centerTitle: true,
        title: Text(
          'Financial Reports',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Manage Categories',
            icon: Icon(
              Icons.tune_rounded,
              color: t.textPrimary,
              size: 20,
            ),
            onPressed: widget.onOpenCategories,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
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
          const SizedBox(height: AppSpacing.lg),

          // Right-aligned Expense / Income selector
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: t.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<TransactionType>(
                  value: widget.chartType,
                  dropdownColor: t.surface,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: t.textSecondary,
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: t.textPrimary,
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
          const SizedBox(height: AppSpacing.md),

          // Smooth curved area LineChart inside clean card
          Container(
            padding: const EdgeInsets.fromLTRB(12, 18, 16, 10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: t.border),
            ),
            child: SizedBox(
              height: 196,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: maxY * 1.25,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => t.surfaceSecondary,
                      tooltipBorder: BorderSide(color: t.accent, width: 1),
                      getTooltipItems: (spots) {
                        return spots
                            .map(
                              (s) => LineTooltipItem(
                                AppFormatters.currency(
                                  s.y,
                                  symbol: widget.currencySymbol,
                                ),
                                TextStyle(
                                  color: t.textPrimary,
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
                              style: TextStyle(
                                fontSize: 12,
                                color: t.textSecondary,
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
                      color: lineColor,
                      barWidth: 2.4,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, pct, bar, idx) =>
                            FlDotCirclePainter(
                          radius: idx == series.length - 1 ? 5 : 3,
                          color: lineColor,
                          strokeWidth: 2,
                          strokeColor: t.surface,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            lineColor.withValues(alpha: 0.25),
                            lineColor.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Top Spending / Top Income header + Sort toggle
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.chartType == TransactionType.expense
                      ? 'Top Spending'
                      : 'Top Income',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Sort',
                onPressed: () =>
                    setState(() => _sortDescending = !_sortDescending),
                icon: Icon(
                  Icons.swap_vert_rounded,
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (topEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No transactions in this period yet.',
                  style: TextStyle(color: t.textSecondary),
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
              const SizedBox(height: AppSpacing.md),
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
    final t = context.tokens;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? t.selected : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: selected ? Border.all(color: t.accent) : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? t.textPrimary : t.textSecondary,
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
    final t = context.tokens;
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;
    final catColor = AppCategoryColors.forName(
      row.category?.name ?? 'Others',
      storedColorValue: row.category?.colorValue,
    );

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: highlighted ? t.selected : t.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: highlighted ? t.accent : t.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppCategoryColors.iconBadgeBackground(
                  catColor,
                  t.brightness,
                ),
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: Icon(
                isIncome
                    ? Icons.account_balance_wallet_outlined
                    : Icons.receipt_long_outlined,
                size: 19,
                color: catColor,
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
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppFormatters.relativeDay(tx.transactionDate),
                    style: TextStyle(
                      fontSize: 12,
                      color: t.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${isIncome ? '+ ' : '- '}${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
              style: TextStyle(
                fontSize: 15.5,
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
