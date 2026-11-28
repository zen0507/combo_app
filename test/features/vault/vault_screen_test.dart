import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/features/vault/presentation/vault_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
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
  final Map<String, String> _store = {};
  @override
  Future<void> delete(String key) async => _store.remove(key);
  @override
  Future<String?> read(String key) async => _store[key];
  @override
  Future<void> write(String key, String value) async => _store[key] = value;
}

void main() {
  testWidgets('VaultScreen creates and displays an encrypted note via quick capture',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
          secretStoreProvider.overrideWithValue(_FakeSecretStore()),
        ],
        child: const MaterialApp(
          home: VaultScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your Vault is Empty'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Images'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Docs'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('vault_quick_input')),
      'Wi-Fi router admin password',
    );
    await tester.tap(find.byKey(const Key('vault_send_button')));
    await tester.pumpAndSettle();

    expect(find.text('Wi-Fi router admin password'), findsOneWidget);
    expect(find.text('Marked · Note'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
