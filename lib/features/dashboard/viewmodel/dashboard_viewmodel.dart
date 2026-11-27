import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/daos/vault_dao.dart';
import '../../../core/database/database_provider.dart';

/// Reactive dashboard streams aggregating Vault, Finance, and Task metrics.
final dashboardVaultStatsProvider = StreamProvider<VaultStats>((ref) {
  return ref.watch(vaultDaoProvider).watchVaultStats();
});

final dashboardFinanceSummaryProvider = StreamProvider<FinanceSummary>((ref) {
  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);
  return ref.watch(financeDaoProvider).watchSummary(startDate: monthStart);
});

final dashboardOverallBalanceProvider = StreamProvider<FinanceSummary>((ref) {
  return ref.watch(financeDaoProvider).watchSummary();
});

final dashboardRecentTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
  return ref.watch(financeDaoProvider).watchTransactions().map(
        (items) => items.take(4).toList(),
      );
});

final dashboardTaskStatsProvider = StreamProvider<TaskStats>((ref) {
  return ref.watch(taskDaoProvider).watchTaskStats();
});

final dashboardUpcomingTasksProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(taskDaoProvider).watchUpcomingDeadlines(limit: 4);
});
