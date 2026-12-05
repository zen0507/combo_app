import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../finance/data/finance_repository.dart';
import '../data/settings_repository.dart';

/// How monthly budget limits are calculated in the Money module.
enum BudgetMode {
  /// Total monthly budget is calculated as the sum of category budgets.
  categoryDivided,

  /// Single unified monthly budget limit without splitting by category.
  singleOverall,
}

/// Immutable representation of user preferences.
class AppPreferencesState {
  const AppPreferencesState({
    this.themeMode = ThemeMode.system,
    this.currencySymbol = AppConstants.defaultCurrencySymbol,
    this.monthlyBudget = AppConstants.defaultMonthlyBudget,
    this.budgetMode = BudgetMode.categoryDivided,
    this.financeDefaultPeriod = FinancePeriod.monthly,
    this.vaultLockEnabled = false,
    this.biometricEnabled = false,
    this.notificationsEnabled = true,
    this.encryptVaultFiles = true,
    this.defaultVaultView = 'all',
    this.taskDefaultPriority = TaskPriority.medium,
    this.taskStartInSchedule = false,
  });

  final ThemeMode themeMode;
  final String currencySymbol;
  final double monthlyBudget;
  final BudgetMode budgetMode;
  final FinancePeriod financeDefaultPeriod;
  final bool vaultLockEnabled;
  final bool biometricEnabled;
  final bool notificationsEnabled;
  final bool encryptVaultFiles;
  final String defaultVaultView;
  final TaskPriority taskDefaultPriority;
  final bool taskStartInSchedule;

  factory AppPreferencesState.fromMap(Map<String, String> map) {
    final themeStr = map[AppConstants.prefThemeMode] ?? 'system';
    final themeMode = switch (themeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final budgetRaw =
        double.tryParse(map[AppConstants.prefMonthlyBudget] ?? '') ??
            AppConstants.defaultMonthlyBudget;
    final budgetModeStr = map[AppConstants.prefBudgetMode] ?? 'category';
    final budgetMode = budgetModeStr == 'single'
        ? BudgetMode.singleOverall
        : BudgetMode.categoryDivided;

    final periodStr = map[AppConstants.prefFinanceDefaultPeriod] ?? 'monthly';
    final financePeriod = switch (periodStr) {
      'daily' => FinancePeriod.daily,
      'weekly' => FinancePeriod.weekly,
      'all' => FinancePeriod.all,
      _ => FinancePeriod.monthly,
    };

    final priorityStr = map[AppConstants.prefTaskDefaultPriority] ?? 'medium';
    final taskPriority = TaskPriority.values.firstWhere(
      (p) => p.name == priorityStr,
      orElse: () => TaskPriority.medium,
    );

    final vaultViewStr = map[AppConstants.prefDefaultVaultView] ?? 'all';
    final defaultVaultView =
        const ['all', 'images', 'notes', 'docs'].contains(vaultViewStr)
            ? vaultViewStr
            : 'all';

    return AppPreferencesState(
      themeMode: themeMode,
      currencySymbol:
          map[AppConstants.prefCurrencySymbol] ?? AppConstants.defaultCurrencySymbol,
      monthlyBudget: budgetRaw > 0 ? budgetRaw : AppConstants.defaultMonthlyBudget,
      budgetMode: budgetMode,
      financeDefaultPeriod: financePeriod,
      vaultLockEnabled: map[AppConstants.prefVaultLockEnabled] == 'true',
      biometricEnabled: map[AppConstants.prefBiometricEnabled] == 'true',
      notificationsEnabled:
          (map[AppConstants.prefNotificationsEnabled] ?? 'true') == 'true',
      encryptVaultFiles:
          (map[AppConstants.prefEncryptVaultFiles] ?? 'true') == 'true',
      defaultVaultView: defaultVaultView,
      taskDefaultPriority: taskPriority,
      taskStartInSchedule:
          map[AppConstants.prefTaskStartInSchedule] == 'true',
    );
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(settingsDaoProvider)),
);

/// Synchronous bootstrap preferences loaded before [runApp] to prevent theme flash.
final initialPreferencesProvider = Provider<AppPreferencesState?>((ref) => null);

final appPreferencesStreamProvider = StreamProvider<AppPreferencesState>((ref) {
  return ref
      .watch(settingsRepositoryProvider)
      .watchAllSettings()
      .map(AppPreferencesState.fromMap);
});

final appPreferencesProvider = Provider<AppPreferencesState>((ref) {
  final preloaded = ref.watch(initialPreferencesProvider);
  return ref.watch(appPreferencesStreamProvider).maybeWhen(
        data: (v) => v,
        orElse: () => preloaded ?? const AppPreferencesState(),
      );
});
