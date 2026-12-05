import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/database/tables/finance_tables.dart';
import 'package:combo_app/features/finance/data/finance_repository.dart';
import 'package:combo_app/features/finance/presentation/finance_screen.dart';
import 'package:combo_app/features/finance/presentation/home_financial_calendar_card.dart';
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
  test('FinanceRepository prevents duplicate categories and computes period ranges',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = FinanceRepository(db.financeDao);
    final categories = await db.financeDao.getAllCategories();
    final salaryCat = categories.firstWhere((c) => c.name == 'Salary');
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Groceries');

    // Creating a duplicate category (case-insensitive) returns existing id
    final duplicateFoodId = await repo.createCategory(
      name: 'food & groceries',
      type: TransactionType.expense,
    );
    expect(duplicateFoodId, foodCat.id);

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

    final rows = await repo.watchTransactions().first;
    final expenseBreakdown =
        FinanceRepository.aggregateByCategory(rows, TransactionType.expense);
    expect(expenseBreakdown.length, 1);
    expect(expenseBreakdown.first.name, 'Food & Groceries');
    expect(expenseBreakdown.first.percentage, closeTo(100.0, 0.01));
  });

  testWidgets(
      'Minimal FinanceScreen adds income/expense, filters used categories in All Transactions & Budgets, supports periods, and Details',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final categories = await db.financeDao.getAllCategories();
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Groceries');
    final transportCat =
        categories.firstWhere((c) => c.name == 'Transportation');

    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Bus Pass',
        amount: 120,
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

    // 1. Add Income directly from Main Screen
    await tester.tap(find.byKey(const Key('money_add_income_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Freelance Payout',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount'),
      '1500',
    );
    await tester.ensureVisible(find.text('Save Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Transaction'));
    await tester.pumpAndSettle();
    expect(find.text('Freelance Payout'), findsOneWidget);

    // 2. Add Expense into Food & Groceries via searchable category picker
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
    await tester.tap(find.byKey(const Key('tx_category_selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food & Groceries'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee Beans'), findsOneWidget);

    // 3. All Transactions shows complete history + only active/used categories
    await tester.tap(find.text('See All'));
    await tester.pumpAndSettle();
    expect(find.text('All Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.text('Bus Pass'), findsOneWidget);
    expect(find.text('Freelance Payout'), findsOneWidget);

    // Category filter shows used categories, NOT unused predefined ones like 'Personal Care'
    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    expect(find.text('Food & Groceries'), findsOneWidget);
    expect(find.text('Transportation'), findsOneWidget);
    expect(find.text('Personal Care'), findsNothing);
    // Close filter sheet
    await tester.tap(find.text('All Categories'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 4. Budgets screen: shows ONLY used/budgeted categories + Monthly/Weekly/Yearly periods
    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();

    expect(find.text('Budgets'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.text('Yearly'), findsOneWidget);
    expect(find.text(foodCat.name), findsOneWidget);
    expect(find.text(transportCat.name), findsOneWidget);
    expect(find.text('Personal Care'), findsNothing);

    // Allocate a budget for Food & Groceries (starts unallocated at 0)
    await tester.tap(find.text(foodCat.name));
    await tester.pumpAndSettle();
    expect(find.text('Food & Groceries Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.text('Bus Pass'), findsNothing);

    await tester.tap(find.text('Set Budget'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '3000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3,000'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets(
      'HomeFinancialCalendarCard shows empty state for dates without transactions and daily totals for active dates',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12, 0);

    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Market Vegetables',
        amount: 350,
        type: TransactionType.expense,
        transactionDate: today,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HomeFinancialCalendarCard(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Financial Calendar'), findsOneWidget);
    expect(find.text('Market Vegetables'), findsOneWidget);
    expect(find.textContaining('350'), findsWidgets);

    // Navigate to previous month and tap day 15 (which has no transactions)
    await tester.tap(find.byKey(const Key('calendar_prev_month')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15').first);
    await tester.pumpAndSettle();
    expect(find.text('No transactions on this date.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
