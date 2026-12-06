import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';

/// Budget status for a single expense category inside a selected [BudgetPeriod].
class CategoryBudgetStatus {
  const CategoryBudgetStatus({
    required this.category,
    required this.allocated,
    required this.spent,
    required this.remainingDays,
  });

  final FinanceCategory category;
  final double allocated;
  final double spent;
  final int remainingDays;

  double get remaining => allocated - spent;

  double get perDayRemaining {
    if (allocated <= 0 || remainingDays <= 0) return 0.0;
    return remaining / remainingDays;
  }

  double get progress {
    if (allocated <= 0) return spent > 0 ? 1.0 : 0.0;
    return (spent / allocated).clamp(0.0, 1.0);
  }

  bool get isOverBudget => allocated > 0 && spent > allocated;
}

/// Complete category-based budget overview for a period.
class FinanceBudgetOverview {
  const FinanceBudgetOverview({
    required this.period,
    required this.periodKey,
    required this.start,
    required this.end,
    required this.categories,
    required this.totalCategoryAllocated,
    required this.totalSpent,
    required this.remainingDays,
  });

  final BudgetPeriod period;
  final String periodKey;
  final DateTime start;
  final DateTime end;
  final List<CategoryBudgetStatus> categories;
  final double totalCategoryAllocated;
  final double totalSpent;
  final int remainingDays;

  double get effectiveTotalBudget => totalCategoryAllocated;

  double get remaining => totalCategoryAllocated - totalSpent;

  double get progress {
    if (totalCategoryAllocated <= 0) return 0.0;
    return (totalSpent / totalCategoryAllocated).clamp(0.0, 1.0);
  }

  bool get isOverBudget =>
      totalCategoryAllocated > 0 && totalSpent > totalCategoryAllocated;

  bool get isPastPeriod => remainingDays <= 0;
}

/// Active period + anchor date state for the Budgets screen.
class BudgetPeriodState {
  const BudgetPeriodState({
    required this.period,
    required this.anchorDate,
  });

  final BudgetPeriod period;
  final DateTime anchorDate;

  ({DateTime start, DateTime end}) get range =>
      FinanceRepository.rangeForBudgetPeriod(period, anchorDate);

  BudgetPeriodState copyWith({
    BudgetPeriod? period,
    DateTime? anchorDate,
  }) {
    return BudgetPeriodState(
      period: period ?? this.period,
      anchorDate: anchorDate ?? this.anchorDate,
    );
  }
}

class BudgetPeriodNotifier extends Notifier<BudgetPeriodState> {
  @override
  BudgetPeriodState build() {
    final now = DateTime.now();
    return BudgetPeriodState(
      period: BudgetPeriod.monthly,
      anchorDate: DateTime(now.year, now.month, now.day),
    );
  }

  void setPeriod(BudgetPeriod period) {
    state = state.copyWith(period: period);
  }

  void stepPeriod(int delta) {
    state = state.copyWith(
      anchorDate: FinanceRepository.stepBudgetAnchor(
        state.period,
        state.anchorDate,
        delta,
      ),
    );
  }
}

final budgetPeriodProvider =
    NotifierProvider<BudgetPeriodNotifier, BudgetPeriodState>(
  BudgetPeriodNotifier.new,
);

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

/// Stream of all period-specific category budget records across all months/weeks/years.
final financeAllCategoryBudgetsProvider =
    StreamProvider<List<CategoryBudget>>((ref) {
  return ref.watch(financeRepositoryProvider).watchCategoryBudgets();
});

/// Returns deduplicated categories actually used in transactions, created
/// manually by the user, or allocated a budget in any period.
final financeActiveFilterCategoriesProvider = Provider<List<FinanceCategory>>((ref) {
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];
  final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];

  final usedIds = <int>{
    for (final row in allTx)
      if (row.transaction.categoryId != null) row.transaction.categoryId!,
    for (final b in allBudgets)
      if (b.amount > 0) b.categoryId,
  };

  final seenIds = <int>{};
  final result = <FinanceCategory>[];
  for (final cat in categories) {
    if (seenIds.contains(cat.id)) continue;
    if (usedIds.contains(cat.id) || !cat.isDefault) {
      seenIds.add(cat.id);
      result.add(cat);
    }
  }
  result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return result;
});

/// Deduplicated expense categories eligible for the compact Add Budget picker:
/// ONLY categories the user has used in expenses, manually created, or
/// previously allocated a budget to (excluding the unused default library).
final financeBudgetSelectableCategoriesProvider =
    Provider<List<FinanceCategory>>((ref) {
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];
  final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];

  final eligibleIds = <int>{
    for (final row in allTx)
      if (row.transaction.type == TransactionType.expense &&
          row.transaction.categoryId != null)
        row.transaction.categoryId!,
    for (final b in allBudgets) b.categoryId,
  };

  final seenIds = <int>{};
  final result = <FinanceCategory>[];
  for (final cat in categories) {
    if (cat.type != TransactionType.expense || seenIds.contains(cat.id)) {
      continue;
    }
    if (eligibleIds.contains(cat.id) || !cat.isDefault) {
      seenIds.add(cat.id);
      result.add(cat);
    }
  }
  result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return result;
});

/// Period-aware budget overview showing ONLY budgets actually allocated for
/// the selected [BudgetPeriod] and date window, with expenses strictly inside [start]..[end].
final financePeriodBudgetOverviewProvider = Provider<FinanceBudgetOverview>((ref) {
  final periodState = ref.watch(budgetPeriodProvider);
  final range = periodState.range;
  final periodKey = FinanceRepository.periodKeyFor(
    periodState.period,
    periodState.anchorDate,
  );
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];

  return _buildOverviewForRange(
    period: periodState.period,
    periodKey: periodKey,
    start: range.start,
    end: range.end,
    categories: categories,
    allBudgets: allBudgets,
    allTransactions: allTx,
  );
});

/// Reactive preview of previous month's eligible positive remaining budgets
/// that can be carried forward into the selected month.
final financeCarryForwardPreviewProvider = Provider<CarryForwardPreview>((ref) {
  final periodState = ref.watch(budgetPeriodProvider);
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];

  return FinanceRepository.buildCarryForwardPreview(
    destinationMonthAnchor: periodState.anchorDate,
    categories: categories,
    allBudgets: allBudgets,
    allTransactions: allTx,
  );
});

/// Current month's budget overview used by Dashboard & monthly hints.
final financeBudgetOverviewProvider = Provider<FinanceBudgetOverview>((ref) {
  final now = DateTime.now();
  final range =
      FinanceRepository.rangeForBudgetPeriod(BudgetPeriod.monthly, now);
  final periodKey = FinanceRepository.periodKeyFor(BudgetPeriod.monthly, now);
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final allBudgets = ref.watch(financeAllCategoryBudgetsProvider).value ?? [];
  final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];

  return _buildOverviewForRange(
    period: BudgetPeriod.monthly,
    periodKey: periodKey,
    start: range.start,
    end: range.end,
    categories: categories,
    allBudgets: allBudgets,
    allTransactions: allTx,
  );
});

FinanceBudgetOverview _buildOverviewForRange({
  required BudgetPeriod period,
  required String periodKey,
  required DateTime start,
  required DateTime end,
  required List<FinanceCategory> categories,
  required List<CategoryBudget> allBudgets,
  required List<TransactionWithCategory> allTransactions,
}) {
  final periodType = FinanceRepository.toBudgetPeriodType(period);
  final catById = {for (final c in categories) c.id: c};

  final spentByCatId = <int, double>{};
  var totalSpent = 0.0;

  for (final row in allTransactions) {
    final tx = row.transaction;
    if (tx.type != TransactionType.expense) continue;
    if (!tx.transactionDate.isBefore(start) && !tx.transactionDate.isAfter(end)) {
      totalSpent += tx.amount;
      if (tx.categoryId != null) {
        spentByCatId[tx.categoryId!] =
            (spentByCatId[tx.categoryId!] ?? 0.0) + tx.amount;
      }
    }
  }

  final remainingDays = FinanceRepository.remainingDaysInRange(start, end);
  final seenCategoryIds = <int>{};
  final statuses = <CategoryBudgetStatus>[];
  var totalAllocated = 0.0;

  for (final budget in allBudgets) {
    if (budget.periodType != periodType ||
        budget.periodKey != periodKey ||
        budget.amount <= 0) {
      continue;
    }
    final cat = catById[budget.categoryId];
    if (cat == null ||
        cat.type != TransactionType.expense ||
        seenCategoryIds.contains(cat.id)) {
      continue;
    }

    seenCategoryIds.add(cat.id);
    totalAllocated += budget.amount;
    statuses.add(
      CategoryBudgetStatus(
        category: cat,
        allocated: budget.amount,
        spent: spentByCatId[cat.id] ?? 0.0,
        remainingDays: remainingDays,
      ),
    );
  }

  statuses.sort(
    (a, b) => a.category.name
        .toLowerCase()
        .compareTo(b.category.name.toLowerCase()),
  );

  return FinanceBudgetOverview(
    period: period,
    periodKey: periodKey,
    start: start,
    end: end,
    categories: statuses,
    totalCategoryAllocated: totalAllocated,
    totalSpent: totalSpent,
    remainingDays: remainingDays,
  );
}
