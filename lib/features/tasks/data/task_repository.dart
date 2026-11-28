import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/services/notification_service.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';

/// Abstraction for scheduling/cancelling local task reminder notifications.
abstract class TaskReminderScheduler {
  Future<void> scheduleTaskReminder({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAt,
  });

  Future<void> cancelReminder(int notificationId);
}

class NoOpTaskReminderScheduler implements TaskReminderScheduler {
  const NoOpTaskReminderScheduler();

  @override
  Future<void> cancelReminder(int notificationId) async {}

  @override
  Future<void> scheduleTaskReminder({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {}
}

final taskReminderSchedulerProvider = Provider<TaskReminderScheduler>((ref) {
  final enabled = ref.watch(appPreferencesProvider).notificationsEnabled;
  if (!enabled) {
    return const NoOpTaskReminderScheduler();
  }
  return ref.watch(notificationServiceProvider);
});

/// Repository for Task Management CRUD, categories, subtasks, deadlines, and reminders.
class TaskRepository {
  TaskRepository({
    required this.taskDao,
    required this.reminderScheduler,
  });

  final TaskDao taskDao;
  final TaskReminderScheduler reminderScheduler;

  Stream<List<TaskCategory>> watchCategories() => taskDao.watchCategories();

  Future<int> createCategory({
    required String name,
    String groupTag = 'General',
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    int colorValue = 0xFF5F33E1,
    String iconName = 'work_outline',
  }) {
    final trimmedDesc = description?.trim();
    return taskDao.insertCategory(
      TaskCategoriesCompanion.insert(
        name: name.trim(),
        groupTag: Value(groupTag.trim().isEmpty ? 'General' : groupTag.trim()),
        description: Value(
          trimmedDesc == null || trimmedDesc.isEmpty ? null : trimmedDesc,
        ),
        startDate: Value(startDate),
        endDate: Value(endDate),
        colorValue: Value(colorValue),
        iconName: Value(iconName),
        isDefault: const Value(false),
      ),
    );
  }

  Future<int> updateCategory({
    required int id,
    required String name,
    String groupTag = 'General',
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    required int colorValue,
    required String iconName,
  }) {
    final trimmedDesc = description?.trim();
    return taskDao.updateCategory(
      id,
      TaskCategoriesCompanion(
        name: Value(name.trim()),
        groupTag: Value(groupTag.trim().isEmpty ? 'General' : groupTag.trim()),
        description: Value(
          trimmedDesc == null || trimmedDesc.isEmpty ? null : trimmedDesc,
        ),
        startDate: Value(startDate),
        endDate: Value(endDate),
        colorValue: Value(colorValue),
        iconName: Value(iconName),
      ),
    );
  }

  Future<int> deleteCategory(int id) => taskDao.deleteCategory(id);

  Stream<List<TaskWithCategory>> watchTasks({
    bool? isCompleted,
    int? categoryId,
    TaskPriority? priority,
    String searchQuery = '',
  }) {
    return taskDao.watchTasks(
      isCompleted: isCompleted,
      categoryId: categoryId,
      priority: priority,
      searchQuery: searchQuery,
    );
  }

  Stream<List<Task>> watchUpcomingDeadlines({int limit = 5}) =>
      taskDao.watchUpcomingDeadlines(limit: limit);

  Stream<TaskStats> watchStats() => taskDao.watchTaskStats();

  Stream<List<Subtask>> watchSubtasks(int taskId) =>
      taskDao.watchSubtasks(taskId);

  Future<int> createTask({
    required String title,
    String? description,
    int? categoryId,
    TaskPriority priority = TaskPriority.medium,
    TaskStatus status = TaskStatus.todo,
    DateTime? startDate,
    DateTime? dueDate,
    DateTime? reminderAt,
    List<String> subtasks = const [],
  }) async {
    final cleanTitle = title.trim();
    final isDone = status == TaskStatus.completed;
    final now = DateTime.now();
    final taskId = await taskDao.insertTask(
      TasksCompanion.insert(
        title: cleanTitle,
        description: Value(
          description?.trim().isEmpty == true ? null : description?.trim(),
        ),
        categoryId: Value(categoryId),
        priority: Value(priority),
        status: Value(status),
        startDate: Value(startDate),
        dueDate: Value(dueDate),
        reminderAt: Value(reminderAt),
        isCompleted: Value(isDone),
        completedAt: Value(isDone ? now : null),
      ),
    );

    if (!isDone && reminderAt != null && reminderAt.isAfter(DateTime.now())) {
      final notifId = _notificationIdForTask(taskId);
      await taskDao.updateTask(
        taskId,
        TasksCompanion(notificationId: Value(notifId)),
      );
      await reminderScheduler.scheduleTaskReminder(
        notificationId: notifId,
        title: 'Task Reminder: $cleanTitle',
        body: description?.trim().isNotEmpty == true
            ? description!.trim()
            : 'Scheduled reminder from Combo App',
        scheduledAt: reminderAt,
      );
    }

    for (var i = 0; i < subtasks.length; i++) {
      final sub = subtasks[i].trim();
      if (sub.isNotEmpty) {
        await taskDao.insertSubtask(
          SubtasksCompanion.insert(
            taskId: taskId,
            title: sub,
            sortOrder: Value(i),
          ),
        );
      }
    }
    return taskId;
  }

  Future<void> updateTask({
    required Task existing,
    required String title,
    String? description,
    int? categoryId,
    TaskPriority priority = TaskPriority.medium,
    TaskStatus? status,
    DateTime? startDate,
    DateTime? dueDate,
    DateTime? reminderAt,
  }) async {
    final cleanTitle = title.trim();
    final nextStatus = status ?? existing.status;
    final nextCompleted = nextStatus == TaskStatus.completed;
    if (existing.notificationId != null) {
      await reminderScheduler.cancelReminder(existing.notificationId!);
    }

    int? nextNotifId;
    if (!nextCompleted &&
        reminderAt != null &&
        reminderAt.isAfter(DateTime.now())) {
      nextNotifId =
          existing.notificationId ?? _notificationIdForTask(existing.id);
      await reminderScheduler.scheduleTaskReminder(
        notificationId: nextNotifId,
        title: 'Task Reminder: $cleanTitle',
        body: description?.trim().isNotEmpty == true
            ? description!.trim()
            : 'Scheduled reminder from Combo App',
        scheduledAt: reminderAt,
      );
    }

    await taskDao.updateTask(
      existing.id,
      TasksCompanion(
        title: Value(cleanTitle),
        description: Value(
          description?.trim().isEmpty == true ? null : description?.trim(),
        ),
        categoryId: Value(categoryId),
        priority: Value(priority),
        status: Value(nextStatus),
        isCompleted: Value(nextCompleted),
        completedAt: Value(
          nextCompleted ? (existing.completedAt ?? DateTime.now()) : null,
        ),
        startDate: Value(startDate),
        dueDate: Value(dueDate),
        reminderAt: Value(reminderAt),
        notificationId: Value(nextNotifId),
      ),
    );
  }

  Future<void> setTaskStatus(Task task, TaskStatus nextStatus) async {
    await taskDao.updateTaskStatus(task.id, nextStatus);
    final isDone = nextStatus == TaskStatus.completed;
    if (isDone && task.notificationId != null) {
      await reminderScheduler.cancelReminder(task.notificationId!);
    } else if (!isDone &&
        task.reminderAt != null &&
        task.reminderAt!.isAfter(DateTime.now())) {
      final notifId = task.notificationId ?? _notificationIdForTask(task.id);
      await taskDao.updateTask(
        task.id,
        TasksCompanion(notificationId: Value(notifId)),
      );
      await reminderScheduler.scheduleTaskReminder(
        notificationId: notifId,
        title: 'Task Reminder: ${task.title}',
        body: task.description ?? 'Scheduled reminder from Combo App',
        scheduledAt: task.reminderAt!,
      );
    }
  }

  Future<void> toggleTaskCompletion(Task task) async {
    final nextCompleted = !task.isCompleted;
    await taskDao.toggleTaskCompletion(task.id, nextCompleted);
    if (nextCompleted && task.notificationId != null) {
      await reminderScheduler.cancelReminder(task.notificationId!);
    } else if (!nextCompleted &&
        task.reminderAt != null &&
        task.reminderAt!.isAfter(DateTime.now())) {
      final notifId = task.notificationId ?? _notificationIdForTask(task.id);
      await taskDao.updateTask(
        task.id,
        TasksCompanion(notificationId: Value(notifId)),
      );
      await reminderScheduler.scheduleTaskReminder(
        notificationId: notifId,
        title: 'Task Reminder: ${task.title}',
        body: task.description ?? 'Scheduled reminder from Combo App',
        scheduledAt: task.reminderAt!,
      );
    }
  }

  Future<void> deleteTask(Task task) async {
    if (task.notificationId != null) {
      await reminderScheduler.cancelReminder(task.notificationId!);
    }
    await taskDao.deleteTask(task.id);
  }

  Future<int> addSubtask(int taskId, String title) => taskDao.insertSubtask(
        SubtasksCompanion.insert(
          taskId: taskId,
          title: title.trim(),
        ),
      );

  Future<int> toggleSubtask(int subtaskId, bool isCompleted) =>
      taskDao.toggleSubtaskCompletion(subtaskId, isCompleted);

  Future<int> deleteSubtask(int subtaskId) => taskDao.deleteSubtask(subtaskId);

  int _notificationIdForTask(int taskId) => 100000 + (taskId % 1000000);
}

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(
    taskDao: ref.watch(taskDaoProvider),
    reminderScheduler: ref.watch(taskReminderSchedulerProvider),
  );
});
