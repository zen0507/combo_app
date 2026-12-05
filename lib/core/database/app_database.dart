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
    CategoryBudgets,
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
  int get schemaVersion => 5;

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
          bool hasMatch(String name, TransactionType type) {
            final lower = name.trim().toLowerCase();
            return existing.any((c) {
              if (c.type != type) return false;
              final existingLower = c.name.trim().toLowerCase();
              if (existingLower == lower) return true;
              if (lower == 'food & groceries' &&
                  existingLower == 'food & dining') {
                return true;
              }
              if (lower == 'transportation' && existingLower == 'transport') {
                return true;
              }
              if (lower == 'investments / interest' &&
                  existingLower == 'investments') {
                return true;
              }
              return false;
            });
          }

          for (final cat in _defaultFinanceCategoryCompanions()) {
            if (!hasMatch(cat.name.value, cat.type.value)) {
              await into(financeCategories).insert(cat);
            }
          }
        }
        if (from < 5) {
          await m.createTable(categoryBudgets);

          final now = DateTime.now();
          final currentMonthKey =
              '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';

          final cats = await select(financeCategories).get();
          for (final cat in cats) {
            if (cat.budgetAmount > 0 && cat.type == TransactionType.expense) {
              await into(categoryBudgets).insert(
                CategoryBudgetsCompanion.insert(
                  categoryId: cat.id,
                  periodType: BudgetPeriodType.monthly,
                  periodKey: currentMonthKey,
                  amount: cat.budgetAmount,
                ),
              );
              await (update(financeCategories)
                    ..where((t) => t.id.equals(cat.id)))
                  .write(
                const FinanceCategoriesCompanion(budgetAmount: Value(0.0)),
              );
            }
          }

          // Clean up only unused accidental default-seed duplicates from v4
          // (never touching custom categories or categories with transactions/budgets).
          final txs = await select(financeTransactions).get();
          final budgets = await select(categoryBudgets).get();
          final usedCatIds = <int>{
            for (final t in txs)
              if (t.categoryId != null) t.categoryId!,
            for (final b in budgets) b.categoryId,
          };

          Future<void> dedupeDefaultPair(
            String legacyName,
            String newerName,
            TransactionType type,
          ) async {
            final legacy = cats
                .where(
                  (c) =>
                      c.type == type &&
                      c.isDefault &&
                      c.name.trim().toLowerCase() == legacyName.toLowerCase(),
                )
                .firstOrNull;
            final newer = cats
                .where(
                  (c) =>
                      c.type == type &&
                      c.isDefault &&
                      c.name.trim().toLowerCase() == newerName.toLowerCase(),
                )
                .firstOrNull;
            if (legacy != null && newer != null) {
              if (!usedCatIds.contains(newer.id)) {
                await (delete(financeCategories)
                      ..where((t) => t.id.equals(newer.id)))
                    .go();
              } else if (!usedCatIds.contains(legacy.id)) {
                await (delete(financeCategories)
                      ..where((t) => t.id.equals(legacy.id)))
                    .go();
              }
            }
          }

          await dedupeDefaultPair(
            'Food & Dining',
            'Food & Groceries',
            TransactionType.expense,
          );
          await dedupeDefaultPair(
            'Transport',
            'Transportation',
            TransactionType.expense,
          );
          await dedupeDefaultPair(
            'Investments',
            'Investments / Interest',
            TransactionType.income,
          );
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

  static List<FinanceCategoriesCompanion> _defaultFinanceCategoryCompanions() {
    return [
      // Income categories (separate list)
      FinanceCategoriesCompanion.insert(
        name: 'Salary',
        type: TransactionType.income,
        iconName: const Value('payments'),
        colorValue: const Value(0xFF1D7A4C),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Freelance',
        type: TransactionType.income,
        iconName: const Value('work'),
        colorValue: const Value(0xFF1D7A4C),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Business',
        type: TransactionType.income,
        iconName: const Value('storefront'),
        colorValue: const Value(0xFF1D7A4C),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Investments / Interest',
        type: TransactionType.income,
        iconName: const Value('trending_up'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Gifts',
        type: TransactionType.income,
        iconName: const Value('card_giftcard'),
        colorValue: const Value(0xFF1D7A4C),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Other Income',
        type: TransactionType.income,
        iconName: const Value('account_balance_wallet'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      // Expense categories (10 practical everyday defaults, 0.0 budget until allocated)
      FinanceCategoriesCompanion.insert(
        name: 'Food & Groceries',
        type: TransactionType.expense,
        iconName: const Value('restaurant'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Housing & Bills',
        type: TransactionType.expense,
        iconName: const Value('home'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Transportation',
        type: TransactionType.expense,
        iconName: const Value('directions_car'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Health',
        type: TransactionType.expense,
        iconName: const Value('medical_services'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Education',
        type: TransactionType.expense,
        iconName: const Value('school'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Shopping',
        type: TransactionType.expense,
        iconName: const Value('shopping_bag'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Entertainment',
        type: TransactionType.expense,
        iconName: const Value('movie'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Personal Care',
        type: TransactionType.expense,
        iconName: const Value('spa'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Finance',
        type: TransactionType.expense,
        iconName: const Value('account_balance'),
        colorValue: const Value(0xFF1B5E58),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
      FinanceCategoriesCompanion.insert(
        name: 'Others',
        type: TransactionType.expense,
        iconName: const Value('category'),
        colorValue: const Value(0xFF64706F),
        budgetAmount: const Value(0.0),
        isDefault: const Value(true),
      ),
    ];
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final file = await AppDatabase.resolveDatabaseFile();
    return NativeDatabase.createInBackground(file);
  });
}
