import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/daos/vault_dao.dart';
import '../../../core/database/database_provider.dart';

/// Biometric / privacy visibility lock for the Home Finance card (locked by default).
class DashboardFinanceUnlockedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void unlock() => state = true;
  void lock() => state = false;
}

final dashboardFinanceUnlockedProvider =
    NotifierProvider<DashboardFinanceUnlockedNotifier, bool>(
  DashboardFinanceUnlockedNotifier.new,
);

/// Reactive dashboard streams aggregating Vault, Finance, and Task metrics.
final dashboardVaultStatsProvider = StreamProvider<VaultStats>((ref) {
  return ref.watch(vaultDaoProvider).watchVaultStats();
});

final dashboardMarkedVaultItemsProvider = StreamProvider<List<VaultItem>>((ref) {
  return ref.watch(vaultDaoProvider).watchItems().map((items) {
    final starred = items.where((i) => i.isFavourite).toList();
    final source = starred.isNotEmpty ? starred : items;
    return source.take(4).toList();
  });
});

final dashboardFinanceSummaryProvider = StreamProvider<FinanceSummary>((ref) {
  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);
  return ref.watch(financeDaoProvider).watchSummary(startDate: monthStart);
});

final dashboardRecentTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
  return ref.watch(financeDaoProvider).watchTransactions().map(
        (items) => items.take(3).toList(),
      );
});

final dashboardTaskStatsProvider = StreamProvider<TaskStats>((ref) {
  return ref.watch(taskDaoProvider).watchTaskStats();
});

final dashboardTodayTasksProvider = StreamProvider<List<TaskWithCategory>>((ref) {
  return ref.watch(taskDaoProvider).watchTasks().map((rows) {
    return rows.take(5).toList();
  });
});
