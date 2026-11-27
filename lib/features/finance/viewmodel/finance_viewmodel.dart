import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../data/finance_repository.dart';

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
  FinanceFilterState build() => const FinanceFilterState();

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
