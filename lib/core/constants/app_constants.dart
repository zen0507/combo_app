/// Application-wide constants for Combo App.
class AppConstants {
  AppConstants._();

  static const String appName = 'Combo App';
  static const String appTagline = 'Offline-First Personal Hub';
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
  static const String prefVaultLockEnabled = 'vault_lock_enabled';
  static const String prefBiometricEnabled = 'biometric_enabled';
  static const String prefNotificationsEnabled = 'notifications_enabled';
  static const String prefEncryptVaultFiles = 'encrypt_vault_files';
  static const String prefDefaultVaultView = 'default_vault_view';

  // Spacing & layout constants
  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  static const double radiusSm = 10.0;
  static const double radiusMd = 16.0;
  static const double radiusLg = 22.0;
}
