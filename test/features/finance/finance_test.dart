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
      'FinanceRepository prevents duplicate categories and keeps Monthly/Weekly/Yearly budgets strictly isolated',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = FinanceRepository(db.financeDao);
    final categories = await db.financeDao.getAllCategories();
    final salaryCat = categories.firstWhere((c) => c.name == 'Salary');
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Groceries');
    final shoppingCat = categories.firstWhere((c) => c.name == 'Shopping');

    // Duplicate category check (case & whitespace normalized) returns existing ID
    final dupId = await repo.createCategory(
      name: '  food   &  groceries ',
      type: TransactionType.expense,
    );
    expect(dupId, foodCat.id);

    final customCatId = await repo.createCategory(
      name: 'Education',
      type: TransactionType.expense,
    );
    expect(customCatId, greaterThan(0));

    // Period-specific budgets: November vs December, plus Weekly and Yearly
    final novAnchor = DateTime(2026, 11, 10);
    final decAnchor = DateTime(2026, 12, 5);

    await repo.setCategoryPeriodBudget(
      categoryId: foodCat.id,
      period: BudgetPeriod.monthly,
      anchorDate: novAnchor,
      amount: 6500,
    );
    await repo.setCategoryPeriodBudget(
      categoryId: shoppingCat.id,
      period: BudgetPeriod.monthly,
      anchorDate: decAnchor,
      amount: 2200,
    );
    await repo.setCategoryPeriodBudget(
      categoryId: foodCat.id,
      period: BudgetPeriod.weekly,
      anchorDate: decAnchor,
      amount: 1500,
    );
    await repo.setCategoryPeriodBudget(
      categoryId: customCatId,
      period: BudgetPeriod.yearly,
      anchorDate: decAnchor,
      amount: 45000,
    );

    // Updating the same category & period overwrites cleanly with zero duplicates
    await repo.setCategoryPeriodBudget(
      categoryId: foodCat.id,
      period: BudgetPeriod.monthly,
      anchorDate: novAnchor,
      amount: 7000,
    );

    final allBudgets = await db.financeDao.getAllCategoryBudgets();
    final novKey = FinanceRepository.periodKeyFor(BudgetPeriod.monthly, novAnchor);
    final decKey = FinanceRepository.periodKeyFor(BudgetPeriod.monthly, decAnchor);
    final weekKey = FinanceRepository.periodKeyFor(BudgetPeriod.weekly, decAnchor);
    final yearKey = FinanceRepository.periodKeyFor(BudgetPeriod.yearly, decAnchor);

    final novBudgets = allBudgets
        .where(
          (b) =>
              b.periodType == BudgetPeriodType.monthly && b.periodKey == novKey,
        )
        .toList();
    final decBudgets = allBudgets
        .where(
          (b) =>
              b.periodType == BudgetPeriodType.monthly && b.periodKey == decKey,
        )
        .toList();
    final weekBudgets = allBudgets
        .where(
          (b) =>
              b.periodType == BudgetPeriodType.weekly && b.periodKey == weekKey,
        )
        .toList();
    final yearBudgets = allBudgets
        .where(
          (b) =>
              b.periodType == BudgetPeriodType.yearly && b.periodKey == yearKey,
        )
        .toList();

    expect(novBudgets.length, 1);
    expect(novBudgets.single.categoryId, foodCat.id);
    expect(novBudgets.single.amount, 7000);

    expect(decBudgets.length, 1);
    expect(decBudgets.single.categoryId, shoppingCat.id);
    expect(decBudgets.single.amount, 2200);

    expect(weekBudgets.single.amount, 1500);
    expect(yearBudgets.single.amount, 45000);

    // Transaction attachment remains intact across categories
    await repo.addTransaction(
      title: 'Paycheck',
      amount: 2000,
      type: TransactionType.income,
      categoryId: salaryCat.id,
      transactionDate: decAnchor,
    );
    await repo.addTransaction(
      title: 'Lunch',
      amount: 250,
      type: TransactionType.expense,
      categoryId: foodCat.id,
      transactionDate: decAnchor,
    );

    final rows = await repo.watchTransactions().first;
    final expenseBreakdown =
        FinanceRepository.aggregateByCategory(rows, TransactionType.expense);
    expect(expenseBreakdown.length, 1);
    expect(expenseBreakdown.first.name, 'Food & Groceries');
    expect(expenseBreakdown.first.percentage, closeTo(100.0, 0.01));
  });

  testWidgets(
      'FinanceScreen focuses on Overview + Calendar, removes repeated fixed bottom footers, and isolates Budgets by period',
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

    // 1. Main Overview renders Finances title without Offline subtitle, plus Overview/Calendar tabs
    expect(find.text('Finances'), findsOneWidget);
    expect(find.text('Offline · On device'), findsNothing);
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

    // 3. Calendar tab: no fixed Total Income / Total Expense / Balance footer;
    // displays selected date details instead
    await tester.tap(find.text('CALENDAR'));
    await tester.pumpAndSettle();
    expect(find.text('Sun'), findsOneWidget);
    expect(find.text('Total Income'), findsNothing);
    expect(find.text('Total Expense'), findsNothing);

    final emptyDay = DateTime.now().day == 15 ? '16' : '15';
    await tester.tap(find.text(emptyDay));
    await tester.pumpAndSettle();
    expect(find.text('No transactions on this date.'), findsOneWidget);

    // Return to Overview -> See All -> All Transactions (no fixed footer)
    await tester.tap(find.text('OVERVIEW'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See All'));
    await tester.pumpAndSettle();
    expect(find.text('All Transactions'), findsOneWidget);
    expect(find.text('Total Income'), findsNothing);
    expect(find.text('Coffee Beans'), findsOneWidget);

    // Category filter sheet shows ONLY active used categories (not unused 'Personal Care')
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
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 4. Budgets screen: period-isolated empty state -> add budget in current month ->
    // next month does NOT copy it -> set different budget next month -> back restores original
    await tester.tap(find.byKey(const Key('finance_menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();

    expect(find.text('MONTHLY'), findsOneWidget);
    expect(find.text('WEEKLY'), findsOneWidget);
    expect(find.text('YEARLY'), findsOneWidget);
    expect(find.text('No Budgets Set for This Period'), findsOneWidget);
    expect(find.text('Total Income'), findsNothing);

    // Open Add Budget modal & verify category picker excludes unused default library
    await tester.tap(find.byKey(const Key('budgets_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('budget_category_picker')));
    await tester.pumpAndSettle();
    final pickerSheet = find.byType(BottomSheet);
    expect(
      find.descendant(
        of: pickerSheet,
        matching: find.text('Food & Groceries'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: pickerSheet,
        matching: find.text('Personal Care'),
      ),
      findsNothing,
    );
    await tester.tap(
      find.descendant(
        of: pickerSheet,
        matching: find.text('Food & Groceries'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('budget_amount_field')),
      '6500',
    );
    await tester.tap(find.byKey(const Key('budget_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('Food & Groceries'), findsOneWidget);
    expect(find.textContaining('6,500'), findsWidgets);

    // Navigate to next month -> current month's budget must NOT copy forward!
    await tester.tap(find.byKey(const Key('budgets_next_period')));
    await tester.pumpAndSettle();
    expect(find.text('No Budgets Set for This Period'), findsOneWidget);
    expect(find.text('Food & Groceries'), findsNothing);

    // Create a custom category + budget in next month
    await tester.tap(find.byKey(const Key('budgets_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('budget_category_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('budget_create_category_row')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('budget_new_category_input')),
      'Trip Fund',
    );
    await tester.tap(find.byKey(const Key('budget_new_category_add_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('budget_amount_field')),
      '1800',
    );
    await tester.tap(find.byKey(const Key('budget_save_button')));
    await tester.pumpAndSettle();
    expect(find.text('Trip Fund'), findsOneWidget);

    // Navigate back to previous month -> original Food & Groceries budget unchanged!
    await tester.tap(find.byKey(const Key('budgets_prev_period')));
    await tester.pumpAndSettle();
    expect(find.text('Food & Groceries'), findsOneWidget);
    expect(find.text('Trip Fund'), findsNothing);

    // Switch to WEEKLY & YEARLY -> both start empty and independent
    await tester.tap(find.text('WEEKLY'));
    await tester.pumpAndSettle();
    expect(find.text('No Budgets Set for This Period'), findsOneWidget);
    await tester.tap(find.text('YEARLY'));
    await tester.pumpAndSettle();
    expect(find.text('No Budgets Set for This Period'), findsOneWidget);

    await tester.tap(find.text('MONTHLY'));
    await tester.pumpAndSettle();

    // Navigate into Category Budget Details -> shows ONLY Food & Groceries transactions
    await tester.tap(find.text(foodCat.name));
    await tester.pumpAndSettle();
    expect(find.text('Food & Groceries Transactions'), findsOneWidget);
    expect(find.text('Coffee Beans'), findsOneWidget);
    expect(find.text('Metro Ticket'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
