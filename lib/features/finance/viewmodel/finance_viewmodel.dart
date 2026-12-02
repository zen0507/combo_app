import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';

/// Budget status for a single expense category.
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

/// Complete budget calculation across category budgets or single overall limit.
class FinanceBudgetOverview {
  const FinanceBudgetOverview({
    required this.mode,
    required this.categories,
    required this.totalCategoryAllocated,
    required this.singleOverallLimit,
    required this.totalSpent,
  });

  final BudgetMode mode;
  final List<CategoryBudgetStatus> categories;
  final double totalCategoryAllocated;
  final double singleOverallLimit;
  final double totalSpent;

  double get effectiveTotalBudget => mode == BudgetMode.categoryDivided
      ? totalCategoryAllocated
      : singleOverallLimit;

  double get remaining => effectiveTotalBudget - totalSpent;

  double get progress {
    if (effectiveTotalBudget <= 0) return 0.0;
    return (totalSpent / effectiveTotalBudget).clamp(0.0, 1.0);
  }

  bool get isOverBudget =>
      effectiveTotalBudget > 0 && totalSpent > effectiveTotalBudget;
}

/// Filter state for Finance Management.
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

final financeBudgetOverviewProvider = Provider<FinanceBudgetOverview>((ref) {
  final prefs = ref.watch(appPreferencesProvider);
  final categories = ref.watch(financeCategoriesProvider).value ?? [];
  final transactions = ref.watch(financeTransactionsProvider).value ?? [];

  final expenseCategories =
      categories.where((c) => c.type == TransactionType.expense).toList();

  final spentByCatId = <int, double>{};
  var totalSpent = 0.0;
  for (final row in transactions) {
    if (row.transaction.type == TransactionType.expense) {
      totalSpent += row.transaction.amount;
      final cid = row.transaction.categoryId;
      if (cid != null) {
        spentByCatId[cid] = (spentByCatId[cid] ?? 0.0) + row.transaction.amount;
      }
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
    mode: prefs.budgetMode,
    categories: statuses,
    totalCategoryAllocated: totalAllocated,
    singleOverallLimit: prefs.monthlyBudget,
    totalSpent: totalSpent,
  );
});
