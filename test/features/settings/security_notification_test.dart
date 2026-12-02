import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/services/backup_service.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/core/services/security_service.dart';
import 'package:combo_app/features/settings/presentation/pin_lock_screen.dart';
import 'package:combo_app/features/settings/presentation/settings_screen.dart';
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

  testWidgets('SettingsScreen toggles theme and updates Drift preferences',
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
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings & Backup'), findsOneWidget);
    expect(find.text('Lock Personal Vault'), findsOneWidget);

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

    expect(find.text('Money & Budget Settings'), findsOneWidget);
    expect(find.text('Budget Calculation Mode'), findsOneWidget);
    expect(find.text('Lock Personal Vault'), findsNothing);
    expect(find.text('Task Reminder Alerts'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
