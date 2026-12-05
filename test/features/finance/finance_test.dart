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
  test(
      'FinanceRepository prevents duplicate categories and scales Weekly/Monthly/Yearly budgets',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = FinanceRepository(db.financeDao);
    final categories = await db.financeDao.getAllCategories();
    final salaryCat = categories.firstWhere((c) => c.name == 'Salary');
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Groceries');

    // Duplicate category check (case-insensitive) returns same id
    final dupId = await repo.createCategory(
      name: 'food & groceries',
      type: TransactionType.expense,
    );
    expect(dupId, foodCat.id);

    final customCatId = await repo.createCategory(
      name: 'Side Hustle',
      type: TransactionType.income,
    );
    expect(customCatId, greaterThan(0));

    // Weekly/Monthly/Yearly scaling
    expect(
      FinanceRepository.scaleMonthlyBudget(6500, BudgetPeriod.yearly),
      78000,
    );
    expect(
      FinanceRepository.scaleMonthlyBudget(6500, BudgetPeriod.weekly),
      1500,
    );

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
      'FinanceScreen focuses on Overview + Calendar, filters active categories, and tracks Category Budgets',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final categories = await db.financeDao.getAllCategories();
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Groceries');
    final transportCat =
        categories.firstWhere((c) => c.name == 'Transportation');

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

    // 1. Main screen Overview + Calendar tabs without budget clutter
    expect(find.text('Money'), findsOneWidget);
    expect(find.text('OVERVIEW'), findsOneWidget);
    expect(find.text('CALENDAR'), findsOneWidget);
    expect(find.text('Total Balance'), findsOneWidget);
    expect(find.text('Recent Transactions'), findsOneWidget);

    // 2. Add Expense into Food & Groceries via Searchable Category Picker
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
    await tester.tap(find.byKey(const Key('tx_category_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food & Groceries').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee Beans'), findsOneWidget);

    // 3. Calendar tab displays real daily totals and empty message on empty dates
    await tester.tap(find.text('CALENDAR'));
    await tester.pumpAndSettle();
    expect(find.text('Sun'), findsOneWidget);
    // Empty day selection (day 1 if today != 1, or pick day 28 if today != 28)
    final emptyDay = DateTime.now().day == 15 ? '16' : '15';
    await tester.tap(find.text(emptyDay));
    await tester.pumpAndSettle();
    expect(find.text('No transactions on this date.'), findsOneWidget);

    // Return to Overview -> See All -> All Transactions
    await tester.tap(find.text('OVERVIEW'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See All'));
    await tester.pumpAndSettle();
    expect(find.text('All Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);

    // Category filter sheet shows ONLY active used/created/budgeted categories (not unused 'Personal Care')
    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    final filterSheet = find.byType(BottomSheet);
    expect(
      find.descendant(
        of: filterSheet,
        matching: find.text('Food & Groceries'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: filterSheet,
        matching: find.text('Transportation'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: filterSheet,
        matching: find.text('Personal Care'),
      ),
      findsNothing,
    );
    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 4. Budgets screen shows ONLY active categories (Food & Groceries + Transportation, NOT Personal Care)
    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();

    expect(find.text('MONTHLY'), findsOneWidget);
    expect(find.text('WEEKLY'), findsOneWidget);
    expect(find.text('YEARLY'), findsOneWidget);
    expect(find.text(foodCat.name), findsOneWidget);
    expect(find.text('Personal Care'), findsNothing);

    // Set a budget on Food & Groceries -> navigate to Category Budget Details
    await tester.tap(find.text('Set Budget').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '1000',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1,000'), findsWidgets);

    await tester.tap(find.text(foodCat.name));
    await tester.pumpAndSettle();
    expect(find.text('Food & Groceries Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.text('Metro Ticket'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
