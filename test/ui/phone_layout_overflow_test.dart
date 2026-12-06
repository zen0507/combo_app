import 'package:combo_app/app.dart';
import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/database/tables/finance_tables.dart';
import 'package:combo_app/core/database/tables/task_tables.dart';
import 'package:combo_app/core/database/tables/vault_tables.dart';
import 'package:combo_app/core/services/backup_service.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/core/services/security_service.dart';
import 'package:combo_app/features/finance/data/finance_repository.dart';
import 'package:drift/drift.dart';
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
  Future<bool> isBiometricAvailable() async => true;
}

void main() {
  testWidgets(
      'All screens render cleanly without overflow on 360x800 phone with 1.15x text scale',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());

    final finCats = await db.financeDao.getAllCategories();
    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Monthly Salary Deposit From Employer',
        amount: 165000.0,
        type: TransactionType.income,
        categoryId: Value(finCats.first.id),
        transactionDate: DateTime.now(),
      ),
    );
    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Groceries & Household Essentials',
        amount: 22450.50,
        type: TransactionType.expense,
        categoryId: Value(finCats.last.id),
        transactionDate: DateTime.now(),
      ),
    );

    final taskCats = await db.taskDao.getAllCategories();
    final taskId = await db.taskDao.insertTask(
      TasksCompanion.insert(
        title: 'Submit annual tax documents and receipts',
        categoryId: Value(taskCats.first.id),
        priority: const Value(TaskPriority.urgent),
        dueDate: Value(DateTime.now()),
        reminderAt: Value(DateTime.now().add(const Duration(hours: 2))),
      ),
    );
    await db.taskDao.insertSubtask(
      SubtasksCompanion.insert(taskId: taskId, title: 'Download Form 16'),
    );

    await db.vaultDao.insertItem(
      VaultItemsCompanion.insert(
        title: 'House Rental Agreement 2026 Signed Copy',
        originalFileName: 'house_rental_agreement_2026.pdf',
        relativePath: '',
        itemType: VaultItemType.pdf,
        sizeBytes: const Value(1840000),
        isFavourite: const Value(true),
      ),
    );

    final financeCats = await db.financeDao.getAllCategories();
    final foodCat =
        financeCats.firstWhere((c) => c.name == 'Food & Groceries');
    final now = DateTime.now();
    await db.financeDao.upsertCategoryBudget(
      categoryId: foodCat.id,
      periodType: BudgetPeriodType.monthly,
      periodKey: FinanceRepository.periodKeyFor(BudgetPeriod.monthly, now),
      amount: 5000,
    );
    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Fresh Vegetables',
        amount: 320,
        type: TransactionType.expense,
        categoryId: Value(foodCat.id),
        transactionDate: DateTime.now(),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
          secretStoreProvider.overrideWithValue(_FakeSecretStore()),
          biometricAuthenticatorProvider.overrideWithValue(_FakeBiometrics()),
          localBackupsProvider.overrideWith((ref) async => const []),
        ],
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.15),
          ),
          child: const ComboApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Home
    expect(find.text('Abacus'), findsOneWidget);
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly budget'), findsOneWidget);

    // 2. Vault (Local storage + category pills + feed + capture bar)
    await tester.tap(find.text('Vault'));
    await tester.pumpAndSettle();
    expect(find.text('Local storage'), findsOneWidget);
    await tester.ensureVisible(find.text('Docs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Docs'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Vault Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Vault Settings'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 3. Finances (Minimal Overview + Calendar + All Transactions + Budgets + Category Details + Reports + Settings)
    await tester.tap(find.text('Finances'));
    await tester.pumpAndSettle();
    expect(find.text('Offline · On device'), findsNothing);
    expect(find.text('Total Balance'), findsOneWidget);
    expect(find.text('Recent Transactions'), findsOneWidget);

    await tester.tap(find.text('CALENDAR'));
    await tester.pumpAndSettle();
    expect(find.text('Sun'), findsOneWidget);
    await tester.tap(find.text('OVERVIEW'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('See All'));
    await tester.pumpAndSettle();
    expect(find.text('All Transactions'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();
    expect(find.text('MONTHLY'), findsOneWidget);

    // Open compact Add Budget modal on 360x800 @ 1.15x scale -> no overflow
    await tester.tap(find.byKey(const Key('budgets_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Add Budget'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Food & Groceries'));
    await tester.pumpAndSettle();
    expect(find.text('Food & Groceries Transactions'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Financial Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Financial Reports'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to Finances'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finance Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Finance Settings'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 4. Tasks (Purple Dashboard -> Add Project -> Add Task -> Today's Tasks -> Back)
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks_view_schedule_btn')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Task Groups'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Task Groups'), findsOneWidget);
    await tester.tap(find.text('+ Project'));
    await tester.pumpAndSettle();
    expect(find.text('Add Project'), findsWidgets);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tasks_full_editor_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Add Task'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('tasks_view_schedule_btn')),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const Key('tasks_view_schedule_btn')));
    await tester.pumpAndSettle();
    expect(find.text("Today's Tasks"), findsOneWidget);
    await tester.tap(find.byTooltip('Back to Tasks Overview'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tasks Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks Settings'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 5. Settings (via Home top bar) & verify Dark Mode across all 4 tabs
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Security, Settings & Backup'));
    await tester.pumpAndSettle();
    expect(find.text('Settings & Backup'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vault'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finances'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finance Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Currency'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
