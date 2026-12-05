import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';

/// Budget period granularity supported by the Budgets screen.
enum BudgetPeriodType {
  weekly,
  monthly,
  yearly,
}

/// Active period state for [BudgetsScreen] and [CategoryBudgetDetailsScreen].
class BudgetPeriodState {
  const BudgetPeriodState({
    required this.type,
    required this.anchorDate,
  });

  final BudgetPeriodType type;
  final DateTime anchorDate;

  /// Inclusive start and end timestamps for the selected period.
  ({DateTime start, DateTime end}) get range {
    switch (type) {
      case BudgetPeriodType.weekly:
        final day = DateTime(anchorDate.year, anchorDate.month, anchorDate.day);
        // Align to Sunday..Saturday week (or Monday..Sunday). Using Monday..Sunday for clear weekly budgeting:
        final offset = day.weekday - DateTime.monday;
        final start = day.subtract(Duration(days: offset));
        final end = DateTime(
          start.year,
          start.month,
          start.day + 6,
          23,
          59,
          59,
        );
        return (start: start, end: end);
      case BudgetPeriodType.monthly:
        final start = DateTime(anchorDate.year, anchorDate.month, 1);
        final end = DateTime(anchorDate.year, anchorDate.month + 1, 0, 23, 59, 59);
        return (start: start, end: end);
      case BudgetPeriodType.yearly:
        final start = DateTime(anchorDate.year, 1, 1);
        final end = DateTime(anchorDate.year, 12, 31, 23, 59, 59);
        return (start: start, end: end);
    }
  }

  /// Human-readable title for the period navigator bar.
  String get formattedLabel {
    final r = range;
    switch (type) {
      case BudgetPeriodType.weekly:
        final startFmt = DateFormat('d MMM').format(r.start);
        final endFmt = DateFormat('d MMM yyyy').format(r.end);
        return '$startFmt – $endFmt';
      case BudgetPeriodType.monthly:
        return DateFormat('MMMM yyyy').format(anchorDate);
      case BudgetPeriodType.yearly:
        return '${anchorDate.year}';
    }
  }

  /// Date range subtitle shown under the period selector.
  String get formattedDateRange {
    final r = range;
    return '${DateFormat('d MMM').format(r.start)} – ${DateFormat('d MMM yyyy').format(r.end)}';
  }

  BudgetPeriodState copyWith({
    BudgetPeriodType? type,
    DateTime? anchorDate,
  }) {
    return BudgetPeriodState(
      type: type ?? this.type,
      anchorDate: anchorDate ?? this.anchorDate,
    );
  }
}

class BudgetPeriodNotifier extends Notifier<BudgetPeriodState> {
  @override
  BudgetPeriodState build() {
    final now = DateTime.now();
    return BudgetPeriodState(
      type: BudgetPeriodType.monthly,
      anchorDate: DateTime(now.year, now.month, now.day),
    );
  }

  void setType(BudgetPeriodType type) {
    state = state.copyWith(type: type);
  }

  void previousPeriod() {
    final d = state.anchorDate;
    final nextDate = switch (state.type) {
      BudgetPeriodType.weekly => d.subtract(const Duration(days: 7)),
      BudgetPeriodType.monthly => DateTime(d.year, d.month - 1, 1),
      BudgetPeriodType.yearly => DateTime(d.year - 1, 1, 1),
    };
    state = state.copyWith(anchorDate: nextDate);
  }

  void nextPeriod() {
    final d = state.anchorDate;
    final nextDate = switch (state.type) {
      BudgetPeriodType.weekly => d.add(const Duration(days: 7)),
      BudgetPeriodType.monthly => DateTime(d.year, d.month + 1, 1),
      BudgetPeriodType.yearly => DateTime(d.year + 1, 1, 1),
    };
    state = state.copyWith(anchorDate: nextDate);
  }
}

final budgetPeriodProvider =
    NotifierProvider<BudgetPeriodNotifier, BudgetPeriodState>(
  BudgetPeriodNotifier.new,
);

/// Budget status for a single active expense category within the chosen period.
class CategoryBudgetStatus {
  const CategoryBudgetStatus({
    required this.category,
    required this.allocated,
    required this.spent,
  });

  final FinanceCategory category;
  final double allocated;
  final double spent;

  double get remaining => allocated - spent;

  double get progress {
    if (allocated <= 0) return spent > 0 ? 1.0 : 0.0;
    return (spent / allocated).clamp(0.0, 1.0);
  }

  bool get isOverBudget => allocated > 0 && spent > allocated;
}

/// Complete category-based budget overview for the selected period.
class FinanceBudgetOverview {
  const FinanceBudgetOverview({
    required this.categories,
    required this.totalCategoryAllocated,
    required this.totalSpent,
  });

  final List<CategoryBudgetStatus> categories;
  final double totalCategoryAllocated;
  final double totalSpent;

  double get effectiveTotalBudget => totalCategoryAllocated;

  double get remaining => totalCategoryAllocated - totalSpent;

  double get progress {
    if (totalCategoryAllocated <= 0) return 0.0;
    return (totalSpent / totalCategoryAllocated).clamp(0.0, 1.0);
  }

  bool get isOverBudget =>
      totalCategoryAllocated > 0 && totalSpent > totalCategoryAllocated;
}

/// Filter state for Finance Management overview & reports.
class FinanceFilterState {
  const FinanceFilterState({
    this.period = FinancePeriod.monthly,
    this.customStart,
    this.customEnd,
    this.typeFilter,
    this.categoryId,
    this.searchQuery = '',
    this.chartType = TransactionType.expense,
  });

  final FinancePeriod period;
  final DateTime? customStart;
  final DateTime? customEnd;
  final TransactionType? typeFilter;
  final int? categoryId;
  final String searchQuery;
  final TransactionType chartType;

  ({DateTime? start, DateTime? end}) get dateRange =>
      FinanceRepository.rangeForPeriod(
        period,
        customStart: customStart,
        customEnd: customEnd,
      );

  FinanceFilterState copyWith({
    FinancePeriod? period,
    DateTime? Function()? customStart,
    DateTime? Function()? customEnd,
    TransactionType? Function()? typeFilter,
    int? Function()? categoryId,
    String? searchQuery,
    TransactionType? chartType,
  }) {
    return FinanceFilterState(
      period: period ?? this.period,
      customStart: customStart != null ? customStart() : this.customStart,
      customEnd: customEnd != null ? customEnd() : this.customEnd,
      typeFilter: typeFilter != null ? typeFilter() : this.typeFilter,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      searchQuery: searchQuery ?? this.searchQuery,
      chartType: chartType ?? this.chartType,
    );
  }
}

class FinanceFilterNotifier extends Notifier<FinanceFilterState> {
  @override
  FinanceFilterState build() {
    final defaultPeriod = ref.watch(appPreferencesProvider).financeDefaultPeriod;
    return FinanceFilterState(period: defaultPeriod);
  }

  void setPeriod(FinancePeriod period) => state = state.copyWith(period: period);

  void setCustomRange(DateTime start, DateTime end) {
    state = state.copyWith(
      period: FinancePeriod.custom,
      customStart: () => start,
      customEnd: () => end,
    );
  }

  void setTypeFilter(TransactionType? type) =>
      state = state.copyWith(typeFilter: () => type, categoryId: () => null);

  void setCategoryId(int? id) =>
      state = state.copyWith(categoryId: () => id);

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void setChartType(TransactionType type) =>
      state = state.copyWith(chartType: type);
}

final financeFilterProvider =
    NotifierProvider<FinanceFilterNotifier, FinanceFilterState>(
  FinanceFilterNotifier.new,
);

final financeCategoriesProvider = StreamProvider<List<FinanceCategory>>((ref) {
  return ref.watch(financeRepositoryProvider).watchCategories();
});

final financeTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
  final filter = ref.watch(financeFilterProvider);
  final range = filter.dateRange;
  return ref.watch(financeRepositoryProvider).watchTransactions(
        type: filter.typeFilter,
        categoryId: filter.categoryId,
        startDate: range.start,
        endDate: range.end,
        searchQuery: filter.searchQuery,
      );
});

/// Unfiltered stream of all recorded transactions across all dates.
final financeAllTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
  return ref.watch(financeRepositoryProvider).watchTransactions();
});

final financePeriodSummaryProvider = StreamProvider<FinanceSummary>((ref) {
  final filter = ref.watch(financeFilterProvider);
  final range = filter.dateRange;
  return ref.watch(financeRepositoryProvider).watchSummary(
        startDate: range.start,
        endDate: range.end,
      );
});

final financeAllTimeSummaryProvider = StreamProvider<FinanceSummary>((ref) {
  return ref.watch(financeRepositoryProvider).watchSummary();
});

/// Returns ONLY unique categories that the user has actually used in a
/// transaction, created manually, or explicitly allocated a budget to.
final activeFinanceCategoriesProvider = Provider<List<FinanceCategory>>((ref) {
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];

  final usedCatIds = <int>{};
  for (final row in allTx) {
    final cid = row.transaction.categoryId;
    if (cid != null) usedCatIds.add(cid);
  }

  final seenKeys = <String>{};
  final result = <FinanceCategory>[];
  for (final cat in categories) {
    final isRelevant =
        !cat.isDefault || cat.budgetAmount > 0 || usedCatIds.contains(cat.id);
    if (!isRelevant) continue;
    final key = '${cat.type.name}:${cat.name.trim().toLowerCase()}';
    if (seenKeys.add(key)) {
      result.add(cat);
    }
  }
  return result;
});

/// Category-based budget overview for the currently selected [budgetPeriodProvider]
/// (Monthly / Weekly / Yearly). Includes only active/selected/created/budgeted
/// expense categories without duplicating any category.
final financeBudgetOverviewProvider = Provider<FinanceBudgetOverview>((ref) {
  final activeCategories = ref.watch(activeFinanceCategoriesProvider);
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];
  final period = ref.watch(budgetPeriodProvider);
  final range = period.range;

  final expenseCategories = activeCategories
      .where((c) => c.type == TransactionType.expense)
      .toList();

  final spentByCatId = <int, double>{};
  var totalSpent = 0.0;
  for (final row in allTx) {
    final tx = row.transaction;
    if (tx.type != TransactionType.expense) continue;
    if (tx.transactionDate.isBefore(range.start) ||
        tx.transactionDate.isAfter(range.end)) {
      continue;
    }
    totalSpent += tx.amount;
    final cid = tx.categoryId;
    if (cid != null) {
      spentByCatId[cid] = (spentByCatId[cid] ?? 0.0) + tx.amount;
    }
  }

  var totalAllocated = 0.0;
  final statuses = <CategoryBudgetStatus>[];
  for (final cat in expenseCategories) {
    totalAllocated += cat.budgetAmount;
    statuses.add(
      CategoryBudgetStatus(
        category: cat,
        allocated: cat.budgetAmount,
        spent: spentByCatId[cat.id] ?? 0.0,
      ),
    );
  }

  return FinanceBudgetOverview(
    categories: statuses,
    totalCategoryAllocated: totalAllocated,
    totalSpent: totalSpent,
  );
});
