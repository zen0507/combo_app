import 'package:combo_app/app.dart';
import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/core/services/security_service.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestDatabaseNotifier extends AppDatabaseNotifier {
  _TestDatabaseNotifier(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() {
    ref.onDispose(() => _db.close());
    return _db;
  }
}

class _FakeSecretStore implements SecretStore {
  final Map<String, String> _map = {};
  @override
  Future<void> delete(String key) async => _map.remove(key);
  @override
  Future<String?> read(String key) async => _map[key];
  @override
  Future<void> write(String key, String value) async => _map[key] = value;
}

class _FakeBiometrics implements BiometricAuthenticator {
  @override
  Future<bool> authenticate(String reason) async => true;
  @override
  Future<bool> isBiometricAvailable() async => false;
}

void main() {
  testWidgets('Dashboard renders Stitch modules, unlocks Finance, and navigates',
      (tester) async {
    final testDb = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(testDb)),
          secretStoreProvider.overrideWithValue(_FakeSecretStore()),
          biometricAuthenticatorProvider.overrideWithValue(_FakeBiometrics()),
        ],
        child: const ComboApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Abacus'), findsOneWidget);
    expect(find.text('Offline · On device'), findsOneWidget);
    expect(find.text('Finance (₹)'), findsOneWidget);
    expect(find.text("Today's tasks"), findsOneWidget);

    // Unlock Finance card on Home
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Money in'), findsOneWidget);
    expect(find.text('Monthly budget'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Quick vault'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quick vault'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Financial Calendar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Financial Calendar'), findsOneWidget);

    await tester.tap(find.text('Vault'));
    await tester.pumpAndSettle();
    expect(find.text('Vault'), findsWidgets);

    await tester.tap(find.text('Money'));
    await tester.pumpAndSettle();
    expect(find.text('Money'), findsWidgets);

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
