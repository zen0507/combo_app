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
  int get schemaVersion => 1;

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
        // Explicit versioned migration path for future schema evolutions.
        // Example:
        // if (from < 2) { ... }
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

      // Seed default Finance categories
      final defaultFinanceCategories = [
        FinanceCategoriesCompanion.insert(
          name: 'Salary',
          type: TransactionType.income,
          iconName: const Value('payments'),
          colorValue: const Value(0xFF1B8A5A),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Freelance',
          type: TransactionType.income,
          iconName: const Value('work'),
          colorValue: const Value(0xFF2E7D32),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Investments',
          type: TransactionType.income,
          iconName: const Value('trending_up'),
          colorValue: const Value(0xFF00897B),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Food & Dining',
          type: TransactionType.expense,
          iconName: const Value('restaurant'),
          colorValue: const Value(0xFFE53935),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Transport',
          type: TransactionType.expense,
          iconName: const Value('directions_car'),
          colorValue: const Value(0xFFFB8C00),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Housing & Bills',
          type: TransactionType.expense,
          iconName: const Value('home'),
          colorValue: const Value(0xFF5E35B1),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Shopping',
          type: TransactionType.expense,
          iconName: const Value('shopping_bag'),
          colorValue: const Value(0xFFD81B60),
          isDefault: const Value(true),
        ),
        FinanceCategoriesCompanion.insert(
          name: 'Health',
          type: TransactionType.expense,
          iconName: const Value('medical_services'),
          colorValue: const Value(0xFF039BE5),
          isDefault: const Value(true),
        ),
      ];
      for (final category in defaultFinanceCategories) {
        await into(financeCategories).insert(category);
      }

      // Seed default Task categories
      final defaultTaskCategories = [
        TaskCategoriesCompanion.insert(
          name: 'Personal',
          iconName: const Value('person'),
          colorValue: const Value(0xFF1D5D9B),
          isDefault: const Value(true),
        ),
        TaskCategoriesCompanion.insert(
          name: 'Work',
          iconName: const Value('work_outline'),
          colorValue: const Value(0xFFE07A2F),
          isDefault: const Value(true),
        ),
        TaskCategoriesCompanion.insert(
          name: 'Finance',
          iconName: const Value('account_balance_wallet'),
          colorValue: const Value(0xFF1B8A5A),
          isDefault: const Value(true),
        ),
        TaskCategoriesCompanion.insert(
          name: 'Errands',
          iconName: const Value('shopping_cart'),
          colorValue: const Value(0xFF8E24AA),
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
