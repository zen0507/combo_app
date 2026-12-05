import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/tables/finance_tables.dart';

/// Time period presets for Finance summaries and filtering.
enum FinancePeriod {
  daily,
  weekly,
  monthly,
  all,
  custom,
}

/// Budget period granularity shown on the Budgets screen.
enum BudgetPeriod {
  monthly,
  weekly,
  yearly,
}

/// Aggregated total for a single category (used by charts and breakdown lists).
class CategoryTotal {
  const CategoryTotal({
    required this.name,
    required this.colorValue,
    required this.amount,
    required this.percentage,
  });

  final String name;
  final int colorValue;
  final double amount;
  final double percentage;
}

/// Chronological point for the Finance area line chart.
class FinanceSeriesPoint {
  const FinanceSeriesPoint({
    required this.label,
    required this.amount,
  });

  final String label;
  final double amount;
}

/// Repository for Finance Management transactions, categories, and analytics.
class FinanceRepository {
  FinanceRepository(this._financeDao);

  final FinanceDao _financeDao;

  Stream<List<FinanceCategory>> watchCategories({TransactionType? type}) =>
      _financeDao.watchCategories(type: type);

  Future<int> createCategory({
    required String name,
    required TransactionType type,
    double budgetAmount = 0.0,
    int colorValue = 0xFF1B5E58,
    String iconName = 'category',
  }) async {
    final normalized = _normalizeCategoryName(name);
    final existing = await _financeDao.getAllCategories();
    final dup = existing.where(
      (c) =>
          c.type == type &&
          _normalizeCategoryName(c.name).toLowerCase() ==
              normalized.toLowerCase(),
    );
    if (dup.isNotEmpty) {
      return dup.first.id;
    }

    return _financeDao.insertCategory(
      FinanceCategoriesCompanion.insert(
        name: normalized,
        type: type,
        budgetAmount: Value(budgetAmount < 0 ? 0.0 : budgetAmount),
        colorValue: Value(colorValue),
        iconName: Value(iconName),
        isDefault: const Value(false),
      ),
    );
  }

  static String _normalizeCategoryName(String raw) =>
      raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Checks whether a category with [name] already exists for [type].
  Future<bool> categoryExists({
    required String name,
    required TransactionType type,
  }) async {
    final normalized = _normalizeCategoryName(name).toLowerCase();
    final existing = await _financeDao.getAllCategories();
    return existing.any(
      (c) =>
          c.type == type &&
          _normalizeCategoryName(c.name).toLowerCase() == normalized,
    );
  }

  Stream<List<CategoryBudget>> watchCategoryBudgets({
    BudgetPeriodType? periodType,
    String? periodKey,
  }) =>
      _financeDao.watchCategoryBudgets(
        periodType: periodType,
        periodKey: periodKey,
      );

  /// Creates, updates, or clears (when [amount] <= 0) the budget for
  /// ([categoryId], [period], [anchorDate]) without affecting other periods.
  Future<void> setCategoryPeriodBudget({
    required int categoryId,
    required BudgetPeriod period,
    required DateTime anchorDate,
    required double amount,
  }) {
    return _financeDao.upsertCategoryBudget(
      categoryId: categoryId,
      periodType: toBudgetPeriodType(period),
      periodKey: periodKeyFor(period, anchorDate),
      amount: amount,
    );
  }

  Future<int> deleteCategory(int id) => _financeDao.deleteCategory(id);

  Stream<List<TransactionWithCategory>> watchTransactions({
    TransactionType? type,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
    String searchQuery = '',
  }) {
    return _financeDao.watchTransactions(
      type: type,
      categoryId: categoryId,
      startDate: startDate,
      endDate: endDate,
      searchQuery: searchQuery,
    );
  }

  Stream<FinanceSummary> watchSummary({
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return _financeDao.watchSummary(startDate: startDate, endDate: endDate);
  }

  Future<int> addTransaction({
    required String title,
    required double amount,
    required TransactionType type,
    int? categoryId,
    String? notes,
    required DateTime transactionDate,
  }) {
    return _financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: title.trim(),
        amount: amount,
        type: type,
        categoryId: Value(categoryId),
        notes: Value(notes?.trim().isEmpty == true ? null : notes?.trim()),
        transactionDate: transactionDate,
      ),
    );
  }

  Future<int> updateTransaction({
    required int id,
    required String title,
    required double amount,
    required TransactionType type,
    int? categoryId,
    String? notes,
    required DateTime transactionDate,
  }) {
    return _financeDao.updateTransaction(
      id,
      FinanceTransactionsCompanion(
        title: Value(title.trim()),
        amount: Value(amount),
        type: Value(type),
        categoryId: Value(categoryId),
        notes: Value(notes?.trim().isEmpty == true ? null : notes?.trim()),
        transactionDate: Value(transactionDate),
      ),
    );
  }

  Future<int> deleteTransaction(int id) => _financeDao.deleteTransaction(id);

  /// Resolves inclusive start/end boundaries for daily, weekly, and monthly periods.
  static ({DateTime? start, DateTime? end}) rangeForPeriod(
    FinancePeriod period, {
    DateTime? now,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final refNow = now ?? DateTime.now();
    switch (period) {
      case FinancePeriod.daily:
        final start = DateTime(refNow.year, refNow.month, refNow.day);
        final end = DateTime(refNow.year, refNow.month, refNow.day, 23, 59, 59);
        return (start: start, end: end);
      case FinancePeriod.weekly:
        final todayStart = DateTime(refNow.year, refNow.month, refNow.day);
        final weekdayOffset = todayStart.weekday - DateTime.monday;
        final start = todayStart.subtract(Duration(days: weekdayOffset));
        final end = DateTime(refNow.year, refNow.month, refNow.day, 23, 59, 59);
        return (start: start, end: end);
      case FinancePeriod.monthly:
        final start = DateTime(refNow.year, refNow.month, 1);
        final end = DateTime(refNow.year, refNow.month + 1, 0, 23, 59, 59);
        return (start: start, end: end);
      case FinancePeriod.all:
        return (start: null, end: null);
      case FinancePeriod.custom:
        final start = customStart != null
            ? DateTime(customStart.year, customStart.month, customStart.day)
            : null;
        final end = customEnd != null
            ? DateTime(
                customEnd.year,
                customEnd.month,
                customEnd.day,
                23,
                59,
                59,
              )
            : null;
        return (start: start, end: end);
    }
  }

  /// Groups transactions of a given [TransactionType] by category for chart rendering.
  static List<CategoryTotal> aggregateByCategory(
    List<TransactionWithCategory> rows,
    TransactionType type,
  ) {
    final totals = <String, ({double amount, int colorValue})>{};
    var grandTotal = 0.0;

    for (final row in rows) {
      if (row.transaction.type != type) continue;
      final name = row.category?.name ?? 'Uncategorized';
      final color = row.category?.colorValue ??
          (type == TransactionType.income ? 0xFF1B8A5A : 0xFFD64545);
      final prev = totals[name]?.amount ?? 0.0;
      totals[name] = (amount: prev + row.transaction.amount, colorValue: color);
      grandTotal += row.transaction.amount;
    }

    if (grandTotal <= 0) return const [];

    final list = totals.entries
        .map(
          (e) => CategoryTotal(
            name: e.key,
            colorValue: e.value.colorValue,
            amount: e.value.amount,
            percentage: (e.value.amount / grandTotal) * 100,
          ),
        )
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  /// Aggregates transactions into chronological buckets for the Statistics line chart.
  static List<FinanceSeriesPoint> buildSeriesPoints(
    List<TransactionWithCategory> rows,
    TransactionType type,
    FinancePeriod period,
  ) {
    final filtered =
        rows.where((r) => r.transaction.type == type).toList()
          ..sort(
            (a, b) => a.transaction.transactionDate
                .compareTo(b.transaction.transactionDate),
          );

    if (filtered.isEmpty) {
      return const [
        FinanceSeriesPoint(label: 'Start', amount: 0),
        FinanceSeriesPoint(label: 'Now', amount: 0),
      ];
    }

    final buckets = <String, double>{};
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    for (final row in filtered) {
      final dt = row.transaction.transactionDate;
      final label = switch (period) {
        FinancePeriod.daily => '${dt.hour.toString().padLeft(2, '0')}:00',
        FinancePeriod.weekly || FinancePeriod.monthly || FinancePeriod.custom =>
          '${dt.day} ${months[dt.month - 1]}',
        FinancePeriod.all => months[dt.month - 1],
      };
      buckets[label] = (buckets[label] ?? 0.0) + row.transaction.amount;
    }

    final points = buckets.entries
        .map((e) => FinanceSeriesPoint(label: e.key, amount: e.value))
        .toList();

    if (points.length == 1) {
      return [
        const FinanceSeriesPoint(label: '', amount: 0),
        points.first,
      ];
    }
    return points;
  }

  /// Resolves inclusive start & end boundaries for a [BudgetPeriod] centered at [anchor].
  static ({DateTime start, DateTime end}) rangeForBudgetPeriod(
    BudgetPeriod period,
    DateTime anchor,
  ) {
    switch (period) {
      case BudgetPeriod.monthly:
        final start = DateTime(anchor.year, anchor.month, 1);
        final end = DateTime(anchor.year, anchor.month + 1, 0, 23, 59, 59);
        return (start: start, end: end);
      case BudgetPeriod.weekly:
        final dayStart = DateTime(anchor.year, anchor.month, anchor.day);
        final start =
            dayStart.subtract(Duration(days: dayStart.weekday - DateTime.monday));
        final endDay = start.add(const Duration(days: 6));
        final end = DateTime(endDay.year, endDay.month, endDay.day, 23, 59, 59);
        return (start: start, end: end);
      case BudgetPeriod.yearly:
        final start = DateTime(anchor.year, 1, 1);
        final end = DateTime(anchor.year, 12, 31, 23, 59, 59);
        return (start: start, end: end);
    }
  }

  /// Converts [BudgetPeriod] UI enum to persisted [BudgetPeriodType].
  static BudgetPeriodType toBudgetPeriodType(BudgetPeriod period) {
    return switch (period) {
      BudgetPeriod.monthly => BudgetPeriodType.monthly,
      BudgetPeriod.weekly => BudgetPeriodType.weekly,
      BudgetPeriod.yearly => BudgetPeriodType.yearly,
    };
  }

  /// Canonical storage key identifying the exact month, week, or year for [anchor].
  static String periodKeyFor(BudgetPeriod period, DateTime anchor) {
    switch (period) {
      case BudgetPeriod.monthly:
        final y = anchor.year.toString().padLeft(4, '0');
        final m = anchor.month.toString().padLeft(2, '0');
        return '$y-$m';
      case BudgetPeriod.weekly:
        final start = rangeForBudgetPeriod(BudgetPeriod.weekly, anchor).start;
        final y = start.year.toString().padLeft(4, '0');
        final m = start.month.toString().padLeft(2, '0');
        final d = start.day.toString().padLeft(2, '0');
        return '$y-$m-$d';
      case BudgetPeriod.yearly:
        return anchor.year.toString().padLeft(4, '0');
    }
  }

  /// Steps [anchor] backward or forward by one [BudgetPeriod].
  static DateTime stepBudgetAnchor(
    BudgetPeriod period,
    DateTime anchor,
    int delta,
  ) {
    switch (period) {
      case BudgetPeriod.monthly:
        return DateTime(anchor.year, anchor.month + delta, 1);
      case BudgetPeriod.weekly:
        return anchor.add(Duration(days: 7 * delta));
      case BudgetPeriod.yearly:
        return DateTime(anchor.year + delta, anchor.month, 1);
    }
  }

  /// Number of remaining days in [start]..[end] relative to [now],
  /// or `0` if the period has already ended in the past.
  static int remainingDaysInRange(DateTime start, DateTime end, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final endDay = DateTime(end.year, end.month, end.day);
    if (today.isAfter(endDay)) return 0;
    final startDay = DateTime(start.year, start.month, start.day);
    final effectiveStart = today.isBefore(startDay) ? startDay : today;
    return endDay.difference(effectiveStart).inDays + 1;
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>(
  (ref) => FinanceRepository(ref.watch(financeDaoProvider)),
);
