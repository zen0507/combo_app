import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/task_tables.dart';

part 'task_dao.g.dart';

/// Aggregated Task Management counts.
class TaskStats {
  const TaskStats({
    required this.pendingCount,
    required this.completedCount,
    required this.overdueCount,
  });

  final int pendingCount;
  final int completedCount;
  final int overdueCount;
}

/// Joined task row paired with its optional category metadata.
class TaskWithCategory {
  const TaskWithCategory({
    required this.task,
    this.category,
  });

  final Task task;
  final TaskCategory? category;
}

@DriftAccessor(tables: [TaskCategories, Tasks, Subtasks])
class TaskDao extends DatabaseAccessor<AppDatabase> with _$TaskDaoMixin {
  TaskDao(super.db);

  Stream<List<TaskCategory>> watchCategories() {
    return (select(taskCategories)
          ..orderBy([
            (t) => OrderingTerm.desc(t.isDefault),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Future<List<TaskCategory>> getAllCategories() {
    return (select(taskCategories)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<int> insertCategory(TaskCategoriesCompanion entry) {
    return into(taskCategories).insert(entry);
  }

  Future<int> updateCategory(int id, TaskCategoriesCompanion entry) {
    return (update(taskCategories)..where((t) => t.id.equals(id))).write(entry);
  }

  Future<int> deleteCategory(int id) {
    return (delete(taskCategories)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<TaskWithCategory>> watchTasks({
    bool? isCompleted,
    int? categoryId,
    TaskPriority? priority,
    String searchQuery = '',
  }) {
    final joined = select(tasks).join([
      leftOuterJoin(
        taskCategories,
        taskCategories.id.equalsExp(tasks.categoryId),
      ),
    ]);

    joined.where(_buildTaskFilter(
      isCompleted: isCompleted,
      categoryId: categoryId,
      priority: priority,
      searchQuery: searchQuery,
    ));

    joined.orderBy([
      OrderingTerm.asc(tasks.isCompleted),
      OrderingTerm.asc(tasks.dueDate),
      OrderingTerm.desc(tasks.createdAt),
    ]);

    return joined.watch().map((rows) {
      return rows
          .map(
            (row) => TaskWithCategory(
              task: row.readTable(tasks),
              category: row.readTableOrNull(taskCategories),
            ),
          )
          .toList();
    });
  }

  Expression<bool> _buildTaskFilter({
    bool? isCompleted,
    int? categoryId,
    TaskPriority? priority,
    String searchQuery = '',
  }) {
    Expression<bool> predicate = const Constant(true);
    if (isCompleted != null) {
      predicate = predicate & tasks.isCompleted.equals(isCompleted);
    }
    if (categoryId != null) {
      predicate = predicate & tasks.categoryId.equals(categoryId);
    }
    if (priority != null) {
      predicate = predicate & tasks.priority.equalsValue(priority);
    }
    final trimmed = searchQuery.trim();
    if (trimmed.isNotEmpty) {
      final pattern = '%$trimmed%';
      predicate = predicate &
          (tasks.title.like(pattern) | tasks.description.like(pattern));
    }
    return predicate;
  }

  Stream<List<Task>> watchUpcomingDeadlines({int limit = 5}) {
    final query = select(tasks)
      ..where((t) => t.isCompleted.equals(false) & t.dueDate.isNotNull())
      ..orderBy([(t) => OrderingTerm.asc(t.dueDate)])
      ..limit(limit);
    return query.watch();
  }

  Future<List<Task>> getAllTasks() {
    return (select(tasks)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Future<Task?> getTaskById(int id) {
    return (select(tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> insertTask(TasksCompanion entry) {
    return into(tasks).insert(entry);
  }

  Future<int> updateTask(int id, TasksCompanion entry) {
    return (update(tasks)..where((t) => t.id.equals(id))).write(
      entry.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  Future<int> toggleTaskCompletion(int id, bool isCompleted) {
    final now = DateTime.now();
    return (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isCompleted: Value(isCompleted),
        status: Value(isCompleted ? TaskStatus.completed : TaskStatus.todo),
        completedAt: Value(isCompleted ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<int> updateTaskStatus(int id, TaskStatus status) {
    final now = DateTime.now();
    final isDone = status == TaskStatus.completed;
    return (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        status: Value(status),
        isCompleted: Value(isDone),
        completedAt: Value(isDone ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<int> deleteTask(int id) {
    return (delete(tasks)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<Subtask>> watchSubtasks(int taskId) {
    return (select(subtasks)
          ..where((t) => t.taskId.equals(taskId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  Future<List<Subtask>> getAllSubtasks() {
    return (select(subtasks)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Future<int> insertSubtask(SubtasksCompanion entry) {
    return into(subtasks).insert(entry);
  }

  Future<int> toggleSubtaskCompletion(int id, bool isCompleted) {
    return (update(subtasks)..where((t) => t.id.equals(id))).write(
      SubtasksCompanion(isCompleted: Value(isCompleted)),
    );
  }

  Future<int> deleteSubtask(int id) {
    return (delete(subtasks)..where((t) => t.id.equals(id))).go();
  }

  Stream<TaskStats> watchTaskStats() {
    return select(tasks).watch().map((rows) {
      final now = DateTime.now();
      var pending = 0;
      var completed = 0;
      var overdue = 0;
      for (final task in rows) {
        if (task.isCompleted) {
          completed++;
        } else {
          pending++;
          if (task.dueDate != null && task.dueDate!.isBefore(now)) {
            overdue++;
          }
        }
      }
      return TaskStats(
        pendingCount: pending,
        completedCount: completed,
        overdueCount: overdue,
      );
    });
  }
}
