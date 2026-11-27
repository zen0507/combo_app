import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/database/tables/task_tables.dart';
import 'package:combo_app/features/tasks/data/task_repository.dart';
import 'package:combo_app/features/tasks/presentation/tasks_screen.dart';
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

class _FakeReminderScheduler implements TaskReminderScheduler {
  final List<int> scheduledIds = [];
  final List<int> cancelledIds = [];

  @override
  Future<void> cancelReminder(int notificationId) async {
    cancelledIds.add(notificationId);
  }

  @override
  Future<void> scheduleTaskReminder({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    scheduledIds.add(notificationId);
  }
}

void main() {
  test('TaskRepository creates task with reminder, schedules, and cancels on complete',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final scheduler = _FakeReminderScheduler();
    final repo = TaskRepository(
      taskDao: db.taskDao,
      reminderScheduler: scheduler,
    );

    final futureReminder = DateTime.now().add(const Duration(hours: 3));
    final taskId = await repo.createTask(
      title: 'Submit tax report',
      priority: TaskPriority.urgent,
      dueDate: futureReminder,
      reminderAt: futureReminder,
      subtasks: const ['Gather receipts', 'Export summary'],
    );

    expect(scheduler.scheduledIds.length, 1);

    final task = await db.taskDao.getTaskById(taskId);
    expect(task, isNotNull);
    await repo.toggleTaskCompletion(task!);
    expect(scheduler.cancelledIds.length, 1);

    final completedList = await repo.watchTasks(isCompleted: true).first;
    expect(completedList.length, 1);
  });

  testWidgets('TasksScreen creates a task and toggles completion',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
        ],
        child: const MaterialApp(
          home: TasksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Task Title'),
      'Buy groceries',
    );
    await tester.ensureVisible(find.text('Save Task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Task'));
    await tester.pumpAndSettle();

    expect(find.text('Buy groceries'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    // Pending tab no longer shows completed task
    expect(find.text('Buy groceries'), findsNothing);

    await tester.tap(find.text('Completed').last);
    await tester.pumpAndSettle();
    expect(find.text('Buy groceries'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
