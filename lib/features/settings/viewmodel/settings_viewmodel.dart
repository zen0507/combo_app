import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_provider.dart';
import '../data/settings_repository.dart';

/// Immutable representation of user preferences.
class AppPreferencesState {
  const AppPreferencesState({
    this.themeMode = ThemeMode.system,
    this.currencySymbol = AppConstants.defaultCurrencySymbol,
    this.monthlyBudget = AppConstants.defaultMonthlyBudget,
    this.vaultLockEnabled = false,
    this.biometricEnabled = false,
    this.notificationsEnabled = true,
    this.encryptVaultFiles = true,
  });

  final ThemeMode themeMode;
  final String currencySymbol;
  final double monthlyBudget;
  final bool vaultLockEnabled;
  final bool biometricEnabled;
  final bool notificationsEnabled;
  final bool encryptVaultFiles;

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

    return AppPreferencesState(
      themeMode: themeMode,
      currencySymbol:
          map[AppConstants.prefCurrencySymbol] ?? AppConstants.defaultCurrencySymbol,
      monthlyBudget: budgetRaw > 0 ? budgetRaw : AppConstants.defaultMonthlyBudget,
      vaultLockEnabled: map[AppConstants.prefVaultLockEnabled] == 'true',
      biometricEnabled: map[AppConstants.prefBiometricEnabled] == 'true',
      notificationsEnabled:
          (map[AppConstants.prefNotificationsEnabled] ?? 'true') == 'true',
      encryptVaultFiles:
          (map[AppConstants.prefEncryptVaultFiles] ?? 'true') == 'true',
    );
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(settingsDaoProvider)),
);

final appPreferencesStreamProvider = StreamProvider<AppPreferencesState>((ref) {
  return ref
      .watch(settingsRepositoryProvider)
      .watchAllSettings()
      .map(AppPreferencesState.fromMap);
});

final appPreferencesProvider = Provider<AppPreferencesState>((ref) {
  return ref
      .watch(appPreferencesStreamProvider)
      .maybeWhen(data: (v) => v, orElse: () => const AppPreferencesState());
});
