import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';
import 'daos/finance_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/task_dao.dart';
import 'daos/vault_dao.dart';

/// Provides a replaceable AppDatabase singleton so backup/restore can cleanly
/// close and reopen the SQLite file when restoring a snapshot.
class AppDatabaseNotifier extends Notifier<AppDatabase> {
  @override
  AppDatabase build() {
    final db = AppDatabase();
    ref.onDispose(() => db.close());
    return db;
  }

  /// Replaces the active database instance (used after restoring a local backup).
  Future<void> reopenDatabase() async {
    final oldDb = state;
    await oldDb.close();
    state = AppDatabase();
  }
}

final appDatabaseProvider =
    NotifierProvider<AppDatabaseNotifier, AppDatabase>(AppDatabaseNotifier.new);

final vaultDaoProvider = Provider<VaultDao>(
  (ref) => ref.watch(appDatabaseProvider).vaultDao,
);

final financeDaoProvider = Provider<FinanceDao>(
  (ref) => ref.watch(appDatabaseProvider).financeDao,
);

final taskDaoProvider = Provider<TaskDao>(
  (ref) => ref.watch(appDatabaseProvider).taskDao,
);

final settingsDaoProvider = Provider<SettingsDao>(
  (ref) => ref.watch(appDatabaseProvider).settingsDao,
);
