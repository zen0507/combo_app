import 'package:combo_app/app.dart';
import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/services/backup_service.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/core/services/security_service.dart';
import 'package:combo_app/core/theme/app_theme.dart';
import 'package:combo_app/features/settings/presentation/pin_lock_screen.dart';
import 'package:combo_app/features/settings/presentation/settings_screen.dart';
import 'package:combo_app/features/settings/viewmodel/settings_viewmodel.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySecretStore implements SecretStore {
  final Map<String, String> _map = {};

  @override
  Future<void> delete(String key) async => _map.remove(key);

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;
}

class _FakeBiometrics implements BiometricAuthenticator {
  _FakeBiometrics({this.available = true, this.shouldSucceed = true});
  final bool available;
  final bool shouldSucceed;

  @override
  Future<bool> authenticate(String reason) async => shouldSucceed;

  @override
  Future<bool> isBiometricAvailable() async => available;
}

class _TestDatabaseNotifier extends AppDatabaseNotifier {
  _TestDatabaseNotifier(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() {
    ref.onDispose(() => _db.close());
    return _db;
  }
}

void main() {
  test('SecurityService sets, verifies, and clears salted PIN', () async {
    final store = _InMemorySecretStore();
    final enc = EncryptionService(store);
    final sec = SecurityService(
      secretStore: store,
      encryptionService: enc,
      biometrics: _FakeBiometrics(),
    );

    expect(await sec.hasPinConfigured(), isFalse);
    await sec.setPin('4321');
    expect(await sec.hasPinConfigured(), isTrue);
    expect(await sec.verifyPin('4321'), isTrue);
    expect(await sec.verifyPin('0000'), isFalse);

    await sec.clearPin();
    expect(await sec.hasPinConfigured(), isFalse);
  });

  testWidgets('PinLockView rejects wrong PIN and unlocks on valid PIN',
      (tester) async {
    final store = _InMemorySecretStore();
    final enc = EncryptionService(store);
    final sec = SecurityService(
      secretStore: store,
      encryptionService: enc,
      biometrics: _FakeBiometrics(available: false, shouldSucceed: false),
    );
    await sec.setPin('1234');

    var unlocked = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secretStoreProvider.overrideWithValue(store),
          biometricAuthenticatorProvider
              .overrideWithValue(_FakeBiometrics(available: false)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: PinLockView(
              title: 'Locked',
              subtitle: 'Enter PIN',
              biometricEnabled: false,
              onUnlocked: () => unlocked = true,
            ),
          ),
        ),
      ),
    );

    // Wrong 6-digit attempt triggers error
    for (final d in ['9', '9', '9', '9', '9', '9']) {
      await tester.tap(find.text(d));
    }
    await tester.pump();
    expect(unlocked, isFalse);
    expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);

    // Valid 4-digit PIN unlocks immediately
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
    }
    await tester.pump();
    expect(unlocked, isTrue);
  });

  testWidgets('SettingsScreen toggles Light, Dark, and System Default and persists',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final store = _InMemorySecretStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
          secretStoreProvider.overrideWithValue(store),
          biometricAuthenticatorProvider
              .overrideWithValue(_FakeBiometrics(available: true)),
          localBackupsProvider.overrideWith((ref) async => const []),
        ],
        child: const ComboApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Settings via Home shield icon
    await tester.tap(find.byTooltip('Security, Settings & Backup'));
    await tester.pumpAndSettle();

    expect(find.text('Settings & Backup'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('System Default'), findsOneWidget);

    // 1. Switch to Dark -> scaffold background uses #202522 and persists
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(await db.settingsDao.getSetting('theme_mode'), 'dark');
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen)))
          .scaffoldBackgroundColor,
      const Color(0xFF202522),
    );

    // 2. Switch to Light -> scaffold background uses #F3F0E8 and persists
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(await db.settingsDao.getSetting('theme_mode'), 'light');
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.light,
    );
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen)))
          .scaffoldBackgroundColor,
      const Color(0xFFF3F0E8),
    );

    // 3. Switch to System Default -> follows OS brightness dynamically
    await tester.tap(find.text('System Default'));
    await tester.pumpAndSettle();
    expect(await db.settingsDao.getSetting('theme_mode'), 'system');

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.light,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('Startup preloaded preferences apply Dark theme on first frame without flash',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.settingsDao.setSetting('theme_mode', 'dark');
    final preloaded =
        AppPreferencesState.fromMap(await db.settingsDao.getAllSettings());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
          secretStoreProvider.overrideWithValue(_InMemorySecretStore()),
          biometricAuthenticatorProvider
              .overrideWithValue(_FakeBiometrics(available: false)),
          initialPreferencesProvider.overrideWithValue(preloaded),
        ],
        child: const ComboApp(),
      ),
    );
    // Single frame pump: no flash of Light theme even when platform is Light!
    await tester.pump();
    final ctx = tester.element(find.text('Abacus'));
    expect(Theme.of(ctx).brightness, Brightness.dark);
    expect(ctx.tokens.background, const Color(0xFF202522));
    expect(ctx.tokens.primary, const Color(0xFFC6A46A));

    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('SettingsScreen scopes render only module-specific settings',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final store = _InMemorySecretStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
          secretStoreProvider.overrideWithValue(store),
          biometricAuthenticatorProvider
              .overrideWithValue(_FakeBiometrics(available: true)),
          localBackupsProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(
          home: SettingsScreen(scope: SettingsScope.money),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Finance Settings'), findsOneWidget);
    expect(find.text('Finance Preferences'), findsOneWidget);
    expect(find.text('Currency'), findsOneWidget);
    expect(find.text('Default Summary Period'), findsOneWidget);
    expect(find.text('General Settings & Backup'), findsOneWidget);
    expect(find.text('General Settings & Local Backup'), findsOneWidget);
    expect(find.text('Lock Personal Vault'), findsNothing);
    expect(find.text('Task Reminder Alerts'), findsNothing);

    // Interactive check: Currency dropdown updates SQLite preference
    await tester.tap(find.text('₹ (INR)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(r'$ (USD)').last);
    await tester.pumpAndSettle();
    expect(await db.settingsDao.getSetting('currency_symbol'), r'$');

    // Interactive check: Default Summary Period dropdown updates SQLite preference
    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly').last);
    await tester.pumpAndSettle();
    expect(await db.settingsDao.getSetting('finance_default_period'), 'weekly');

    // Navigation check: General Settings & Local Backup opens home Settings
    await tester.tap(find.text('General Settings & Local Backup'));
    await tester.pumpAndSettle();
    expect(find.text('Settings & Backup'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
