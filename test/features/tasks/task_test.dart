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
  test(
      'TaskRepository creates task with reminder, schedules, updates status, and cancels on complete',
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
      status: TaskStatus.inProgress,
      startDate: DateTime.now(),
      dueDate: futureReminder,
      reminderAt: futureReminder,
      subtasks: const ['Gather receipts', 'Export summary'],
    );

    expect(scheduler.scheduledIds.length, 1);

    final task = await db.taskDao.getTaskById(taskId);
    expect(task, isNotNull);
    expect(task!.status, TaskStatus.inProgress);

    await repo.toggleTaskCompletion(task);
    expect(scheduler.cancelledIds.length, 1);

    final completedList = await repo.watchTasks(isCompleted: true).first;
    expect(completedList.length, 1);
    expect(completedList.first.task.status, TaskStatus.completed);
  });

  testWidgets(
      'TasksScreen renders Dashboard, creates a Project & Task, updates status, and moves to Completed',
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

    // 1. Dashboard renders progress banner + default projects
    expect(find.text("Today's Tasks"), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Task Groups'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Task Groups'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Office Project'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Office Project'), findsOneWidget);

    // 2. Create a custom Project
    await tester.scrollUntilVisible(
      find.text('+ Project'),
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('+ Project'));
    await tester.pumpAndSettle();
    expect(find.text('Add Project'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Project Name'),
      'Flutter Redesign',
    );
    await tester.tap(find.text('Add Project').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Flutter Redesign'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Flutter Redesign'), findsOneWidget);

    // 3. Navigate back up to Progress Banner and open Today's Tasks schedule
    await tester.scrollUntilVisible(
      find.byKey(const Key('tasks_view_schedule_btn')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('tasks_view_schedule_btn')));
    await tester.pumpAndSettle();
    expect(find.text('All'), findsWidgets);
    expect(find.text('In Progress'), findsOneWidget);

    // 4. Create a new Task from the dedicated Add Task screen
    await tester.tap(find.byKey(const Key('tasks_full_editor_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Task Title'),
      'Buy groceries',
    );
    await tester.tap(find.text('Save Task'));
    await tester.pumpAndSettle();

    expect(find.text('Buy groceries'), findsOneWidget);
    expect(find.text('To-do'), findsOneWidget);

    // 5. Toggle Checkbox -> Completed
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsWidgets);

    // 6. Navigate back to Dashboard -> progress card reflects 100% completion
    await tester.tap(find.byTooltip('Back to Tasks Overview'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
