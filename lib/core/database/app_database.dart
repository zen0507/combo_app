import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import 'daos/finance_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/task_dao.dart';
import 'daos/vault_dao.dart';
import 'tables/finance_tables.dart';
import 'tables/settings_tables.dart';
import 'tables/task_tables.dart';
import 'tables/vault_tables.dart';

part 'app_database.g.dart';

/// Central Drift SQLite database for Combo App.
/// Stores structured metadata, finances, tasks, and preferences locally.
@DriftDatabase(
  tables: [
    VaultFolders,
    VaultItems,
    FinanceCategories,
    FinanceTransactions,
    TaskCategories,
    Tasks,
    Subtasks,
    AppSettings,
  ],
  daos: [
    VaultDao,
    FinanceDao,
    TaskDao,
    SettingsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
      onCreate: (Migrator m) async {
        await m.createAll();
        await _seedDefaults();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await m.addColumn(taskCategories, taskCategories.groupTag);
          await m.addColumn(taskCategories, taskCategories.description);
          await m.addColumn(taskCategories, taskCategories.startDate);
          await m.addColumn(taskCategories, taskCategories.endDate);
          await m.addColumn(tasks, tasks.status);
          await m.addColumn(tasks, tasks.startDate);
          await customStatement(
            "UPDATE tasks SET status = 'completed' WHERE is_completed = 1",
          );
        }
        if (from < 3) {
          await m.addColumn(financeCategories, financeCategories.budgetAmount);
        }
        if (from < 4) {
          final existing = await select(financeCategories).get();
          bool exists(String name, TransactionType type) => existing.any(
                (c) =>
                    c.type == type &&
                    c.name.trim().toLowerCase() == name.trim().toLowerCase(),
              );
          for (final cat in _defaultFinanceCategoryCompanions()) {
            if (!exists(cat.name.value, cat.type.value)) {
              await into(financeCategories).insert(cat);
            }
          }
        }
      },
    );
  }

  /// Resolves the SQLite database file location inside app-private storage.
  static Future<File> resolveDatabaseFile() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    return File(p.join(dbFolder.path, AppConstants.databaseFileName));
  }

  Future<void> _seedDefaults() async {
    await transaction(() async {
      // Seed default Vault folders
      final defaultVaultFolders = [
        VaultFoldersCompanion.insert(
          name: 'Documents',
          iconName: const Value('description'),
          colorValue: const Value(0xFF3949AB),
        ),
        VaultFoldersCompanion.insert(
          name: 'Photos & Media',
          iconName: const Value('photo_library'),
          colorValue: const Value(0xFF00897B),
        ),
        VaultFoldersCompanion.insert(
          name: 'Receipts & IDs',
          iconName: const Value('receipt_long'),
          colorValue: const Value(0xFF8E24AA),
        ),
      ];
      for (final folder in defaultVaultFolders) {
        await into(vaultFolders).insert(folder);
      }

      // Seed default Finance categories (no pre-allocated arbitrary budgets)
      for (final category in _defaultFinanceCategoryCompanions()) {
        await into(financeCategories).insert(category);
      }

      // Seed default Task groups / projects
      final defaultTaskCategories = [
        TaskCategoriesCompanion.insert(
          name: 'Office Project',
          groupTag: const Value('Work'),
          description: const Value('Work deliverables, meetings, and milestones'),
          iconName: const Value('work_outline'),
          colorValue: const Value(0xFFF43F5E),
          isDefault: const Value(true),
        ),
        TaskCategoriesCompanion.insert(
          name: 'Personal Project',
          groupTag: const Value('Personal'),
          description: const Value('Home routines, personal goals, and errands'),
          iconName: const Value('person'),
          colorValue: const Value(0xFF7C3AED),
          isDefault: const Value(true),
        ),
        TaskCategoriesCompanion.insert(
          name: 'Daily Study',
          groupTag: const Value('Study'),
          description: const Value('Reading, courses, and skill practice'),
          iconName: const Value('menu_book'),
          colorValue: const Value(0xFFF97316),
          isDefault: const Value(true),
        ),
        TaskCategoriesCompanion.insert(
          name: 'Finance & Bills',
          groupTag: const Value('Finance'),
          description: const Value('Bill payments, budgets, and tax filings'),
          iconName: const Value('account_balance_wallet'),
          colorValue: const Value(0xFF0EA5E9),
          isDefault: const Value(true),
        ),
      ];
      for (final category in defaultTaskCategories) {
        await into(taskCategories).insert(category);
      }

      // Seed default application preferences
      final defaults = {
        AppConstants.prefThemeMode: 'system',
        AppConstants.prefCurrencySymbol: AppConstants.defaultCurrencySymbol,
        AppConstants.prefMonthlyBudget:
            AppConstants.defaultMonthlyBudget.toStringAsFixed(0),
        AppConstants.prefVaultLockEnabled: 'false',
        AppConstants.prefBiometricEnabled: 'false',
        AppConstants.prefNotificationsEnabled: 'true',
        AppConstants.prefEncryptVaultFiles: 'true',
      };
      for (final entry in defaults.entries) {
        await into(appSettings).insert(
          AppSettingsCompanion.insert(
            key: entry.key,
            value: entry.value,
          ),
        );
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final file = await AppDatabase.resolveDatabaseFile();
    return NativeDatabase.createInBackground(file);
  });
}
