import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/tables/finance_tables.dart';
import 'package:combo_app/core/database/tables/task_tables.dart';
import 'package:combo_app/core/database/tables/vault_tables.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds default folders, finance categories, task categories, and settings',
      () async {
    final folders = await db.vaultDao.getAllFolders();
    final financeCategories = await db.financeDao.getAllCategories();
    final taskCategories = await db.taskDao.getAllCategories();
    final settings = await db.settingsDao.getAllSettings();

    expect(folders.length, 3);
    expect(financeCategories.length, 16);
    expect(taskCategories.length, 4);
    expect(settings['theme_mode'], 'system');
  });

  test('VaultDao CRUD, favourites, rename, and search work', () async {
    final folders = await db.vaultDao.getAllFolders();
    final folderId = folders.first.id;

    final itemId = await db.vaultDao.insertItem(
      VaultItemsCompanion.insert(
        title: 'Passport Scan',
        originalFileName: 'passport.pdf',
        relativePath: 'files/passport.enc',
        itemType: VaultItemType.pdf,
        mimeType: const Value('application/pdf'),
        sizeBytes: const Value(2048),
        folderId: Value(folderId),
        category: const Value('Receipts & IDs'),
      ),
    );

    await db.vaultDao.toggleFavourite(itemId, true);
    await db.vaultDao.renameItem(itemId, 'Passport 2026');

    final item = await db.vaultDao.getItemById(itemId);
    expect(item, isNotNull);
    expect(item!.title, 'Passport 2026');
    expect(item.isFavourite, isTrue);

    final searched =
        await db.vaultDao.watchItems(searchQuery: '2026').first;
    expect(searched.length, 1);

    await db.vaultDao.deleteItem(itemId);
    expect(await db.vaultDao.getItemById(itemId), isNull);
  });

  test('FinanceDao calculates income, expenses, balance, and filters', () async {
    final categories = await db.financeDao.getAllCategories();
    final salaryCat = categories.firstWhere((c) => c.name == 'Salary');
    final foodCat = categories.firstWhere((c) => c.name == 'Food & Groceries');

    final now = DateTime(2026, 11, 20, 10, 0);
    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'November Salary',
        amount: 3500.0,
        type: TransactionType.income,
        categoryId: Value(salaryCat.id),
        transactionDate: now,
      ),
    );
    await db.financeDao.insertTransaction(
      FinanceTransactionsCompanion.insert(
        title: 'Groceries',
        amount: 125.5,
        type: TransactionType.expense,
        categoryId: Value(foodCat.id),
        transactionDate: now,
      ),
    );

    final summary = await db.financeDao.watchSummary().first;
    expect(summary.totalIncome, 3500.0);
    expect(summary.totalExpense, 125.5);
    expect(summary.balance, closeTo(3374.5, 0.001));
    expect(summary.transactionCount, 2);

    final expensesOnly = await db.financeDao
        .watchTransactions(type: TransactionType.expense)
        .first;
    expect(expensesOnly.length, 1);
    expect(expensesOnly.first.category?.name, 'Food & Groceries');
  });

  test('TaskDao handles tasks, subtasks cascade delete, and completion',
      () async {
    final due = DateTime.now().add(const Duration(days: 2));
    final taskId = await db.taskDao.insertTask(
      TasksCompanion.insert(
        title: 'Prepare monthly budget',
        priority: const Value(TaskPriority.high),
        dueDate: Value(due),
      ),
    );

    final subtaskId = await db.taskDao.insertSubtask(
      SubtasksCompanion.insert(
        taskId: taskId,
        title: 'Export bank CSV',
      ),
    );

    await db.taskDao.toggleSubtaskCompletion(subtaskId, true);
    var subtasks = await db.taskDao.watchSubtasks(taskId).first;
    expect(subtasks.single.isCompleted, isTrue);

    await db.taskDao.toggleTaskCompletion(taskId, true);
    final task = await db.taskDao.getTaskById(taskId);
    expect(task?.isCompleted, isTrue);
    expect(task?.completedAt, isNotNull);

    await db.taskDao.deleteTask(taskId);
    subtasks = await db.taskDao.watchSubtasks(taskId).first;
    expect(subtasks, isEmpty);
  });
}
