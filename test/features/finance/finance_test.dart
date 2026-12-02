import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/database/tables/finance_tables.dart';
import 'package:combo_app/features/finance/data/finance_repository.dart';
import 'package:combo_app/features/finance/presentation/finance_screen.dart';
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
      'FinanceScreen computes category-based total budget, allows adding budget categories & transactions',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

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

    expect(find.text('Money'), findsOneWidget);
    expect(find.text('Monthly Budget'), findsOneWidget);
    expect(find.text('By Category'), findsOneWidget);
    expect(find.text('Category Budgets'), findsOneWidget);
    // Default 5 expense categories sum to 35,000
    expect(find.textContaining('35,000'), findsWidgets);

    // Add a custom budget category with a 5,000 limit
    await tester.tap(find.text('Add Budget'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Category Name'),
      'Entertainment',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Monthly Budget (optional)'),
      '5000',
    );
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();

    // Calculated total budget automatically rises to 40,000
    expect(find.textContaining('40,000'), findsWidgets);

    // Toggle to Single Budget mode & verify pill updates
    await tester.tap(find.text('By Category'));
    await tester.pumpAndSettle();
    expect(find.text('Single Budget'), findsOneWidget);

    // Switch back to By Category
    await tester.tap(find.text('Single Budget'));
    await tester.pumpAndSettle();
    expect(find.text('By Category'), findsOneWidget);

    // Add an expense transaction
    await tester.tap(find.byKey(const Key('money_add_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Coffee Beans',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount'),
      '18.50',
    );
    await tester.ensureVisible(find.text('Save Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Transaction'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Coffee Beans'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.textContaining('18.50'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
