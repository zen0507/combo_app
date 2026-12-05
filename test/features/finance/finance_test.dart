import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/database/tables/finance_tables.dart';
import 'package:combo_app/features/finance/data/finance_repository.dart';
import 'package:combo_app/features/finance/presentation/finance_screen.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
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

void main() {
  test('FinanceRepository computes daily/weekly/monthly ranges and breakdown',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = FinanceRepository(db.financeDao);
    final categories = await db.financeDao.getAllCategories();
    final salaryCat = categories.firstWhere((c) => c.name == 'Salary');
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Dining');

    final customCatId = await repo.createCategory(
      name: 'Side Hustle',
      type: TransactionType.income,
    );
    expect(customCatId, greaterThan(0));

    final now = DateTime.now();
    await repo.addTransaction(
      title: 'Paycheck',
      amount: 2000,
      type: TransactionType.income,
      categoryId: salaryCat.id,
      transactionDate: now,
    );
    await repo.addTransaction(
      title: 'Lunch',
      amount: 25,
      type: TransactionType.expense,
      categoryId: foodCat.id,
      transactionDate: now,
    );

    final dailyRange = FinanceRepository.rangeForPeriod(
      FinancePeriod.daily,
      now: DateTime(2026, 11, 27, 15, 30),
    );
    expect(dailyRange.start, DateTime(2026, 11, 27, 0, 0));

    final rows = await repo.watchTransactions().first;
    final expenseBreakdown =
        FinanceRepository.aggregateByCategory(rows, TransactionType.expense);
    expect(expenseBreakdown.length, 1);
    expect(expenseBreakdown.first.name, 'Food & Dining');
    expect(expenseBreakdown.first.percentage, closeTo(100.0, 0.01));
  });

  testWidgets(
      'Minimal FinanceScreen adds transactions, navigates to All Transactions, Budgets, and Category Details',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final categories = await db.financeDao.getAllCategories();
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Dining');
    final transportCat = categories.firstWhere((c) => c.name == 'Transport');

    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Metro Ticket',
        amount: 60,
        type: TransactionType.expense,
        categoryId: Value(transportCat.id),
        transactionDate: DateTime.now(),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
        ],
        child: const MaterialApp(
          home: FinanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Main screen shows compact overview, Quick Actions & Recent Transactions — NO budget clutter
    expect(find.text('Money'), findsOneWidget);
    expect(find.text('Total Balance'), findsOneWidget);
    expect(find.text('Recent Transactions'), findsOneWidget);
    expect(find.text('Monthly Budget Overview'), findsNothing);
    expect(find.text('Category Budgets'), findsNothing);

    // 1. Add Expense into Food & Dining directly from Main Screen
    await tester.tap(find.byKey(const Key('money_add_expense_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Coffee Beans',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount'),
      '240',
    );
    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Food & Dining').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.textContaining('240.00'), findsWidgets);

    // 2. Navigate via See All -> All Transactions screen
    await tester.tap(find.text('See All'));
    await tester.pumpAndSettle();
    expect(find.text('All Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.text('Metro Ticket'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 3. Navigate via Menu -> Budgets -> Category Budget Details (Food & Dining)
    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();

    expect(find.text('Budgets'), findsOneWidget);
    expect(find.text('Monthly Budget Overview'), findsOneWidget);
    expect(find.textContaining('35,000'), findsWidgets);
    expect(find.text(foodCat.name), findsOneWidget);

    // Tap Food & Dining -> only Food & Dining transactions show up
    await tester.tap(find.text(foodCat.name));
    await tester.pumpAndSettle();
    expect(find.text('Food & Dining Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.text('Metro Ticket'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
