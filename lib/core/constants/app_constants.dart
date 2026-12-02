/// Application-wide constants for Combo App.
class AppConstants {
  AppConstants._();

  static const String appName = 'Abacus';
  static const String appFullName = 'Abacus';
  static const String appTagline = 'Offline · On device';
  static const String databaseFileName = 'combo_app.sqlite';
  static const String vaultDirectoryName = 'combo_vault';
  static const String vaultTempDirectoryName = 'combo_vault_preview';
  static const String backupDirectoryName = 'combo_backups';

  // Secure storage keys
  static const String vaultPinHashKey = 'combo_vault_pin_hash';
  static const String vaultPinSaltKey = 'combo_vault_pin_salt';
  static const String vaultEncryptionKey = 'combo_vault_aes_key';
  static const String vaultBiometricEnabledKey = 'combo_vault_biometric_enabled';
  static const String appLockEnabledKey = 'combo_app_lock_enabled';

  // Default preference keys stored in Drift AppSettings table
  static const String prefThemeMode = 'theme_mode';
  static const String prefCurrencySymbol = 'currency_symbol';
  static const String prefMonthlyBudget = 'monthly_budget';
  static const String prefVaultLockEnabled = 'vault_lock_enabled';
  static const String prefBiometricEnabled = 'biometric_enabled';
  static const String prefNotificationsEnabled = 'notifications_enabled';
  static const String prefEncryptVaultFiles = 'encrypt_vault_files';
  static const String prefDefaultVaultView = 'default_vault_view';
  static const String prefBudgetMode = 'finance_budget_mode';
  static const String prefFinanceDefaultPeriod = 'finance_default_period';
  static const String prefTaskDefaultPriority = 'task_default_priority';
  static const String prefTaskStartInSchedule = 'task_start_in_schedule';

  static const String defaultCurrencySymbol = '₹';
  static const double defaultMonthlyBudget = 35000.0;

  // Spacing & layout constants
  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  static const double radiusSm = 6.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 24.0;
}
