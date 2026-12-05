import '../../../core/constants/app_constants.dart';
import '../../../core/database/daos/settings_dao.dart';

/// Repository encapsulating non-secret user preferences stored in Drift.
class SettingsRepository {
  SettingsRepository(this._settingsDao);

  final SettingsDao _settingsDao;

  Stream<Map<String, String>> watchAllSettings() =>
      _settingsDao.watchAllSettings();

  Future<Map<String, String>> getAllSettings() =>
      _settingsDao.getAllSettings();

  Future<String?> getSetting(String key) => _settingsDao.getSetting(key);

  Future<void> setThemeMode(String mode) =>
      _settingsDao.setSetting(AppConstants.prefThemeMode, mode);

  Future<void> setCurrencySymbol(String symbol) =>
      _settingsDao.setSetting(AppConstants.prefCurrencySymbol, symbol);

  Future<void> setMonthlyBudget(double budget) => _settingsDao.setSetting(
        AppConstants.prefMonthlyBudget,
        budget.toStringAsFixed(0),
      );

  Future<void> setVaultLockEnabled(bool enabled) => _settingsDao.setSetting(
        AppConstants.prefVaultLockEnabled,
        enabled.toString(),
      );

  Future<void> setBiometricEnabled(bool enabled) => _settingsDao.setSetting(
        AppConstants.prefBiometricEnabled,
        enabled.toString(),
      );

  Future<void> setNotificationsEnabled(bool enabled) =>
      _settingsDao.setSetting(
        AppConstants.prefNotificationsEnabled,
        enabled.toString(),
      );

  Future<void> setEncryptVaultFiles(bool enabled) => _settingsDao.setSetting(
        AppConstants.prefEncryptVaultFiles,
        enabled.toString(),
      );

  Future<void> setDefaultVaultView(String view) => _settingsDao.setSetting(
        AppConstants.prefDefaultVaultView,
        view,
      );

  Future<void> setBudgetMode(String mode) => _settingsDao.setSetting(
        AppConstants.prefBudgetMode,
        mode,
      );

  Future<void> setFinanceDefaultPeriod(String period) => _settingsDao.setSetting(
        AppConstants.prefFinanceDefaultPeriod,
        period,
      );

  Future<void> setTaskDefaultPriority(String priority) =>
      _settingsDao.setSetting(
        AppConstants.prefTaskDefaultPriority,
        priority,
      );

  Future<void> setTaskStartInSchedule(bool startInSchedule) =>
      _settingsDao.setSetting(
        AppConstants.prefTaskStartInSchedule,
        startInSchedule.toString(),
      );
}
