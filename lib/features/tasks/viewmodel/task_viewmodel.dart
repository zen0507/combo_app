import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../data/task_repository.dart';

/// Filter status for tasks list.
enum TaskStatusFilter {
  pending,
  completed,
  all,
}

class TaskFilterState {
  const TaskFilterState({
    this.status = TaskStatusFilter.pending,
    this.categoryId,
    this.priority,
    this.searchQuery = '',
  });

  final TaskStatusFilter status;
  final int? categoryId;
  final TaskPriority? priority;
  final String searchQuery;

  bool? get isCompletedParam => switch (status) {
        TaskStatusFilter.pending => false,
        TaskStatusFilter.completed => true,
        TaskStatusFilter.all => null,
      };

  TaskFilterState copyWith({
    TaskStatusFilter? status,
    int? Function()? categoryId,
    TaskPriority? Function()? priority,
    String? searchQuery,
  }) {
    return TaskFilterState(
      status: status ?? this.status,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      priority: priority != null ? priority() : this.priority,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class TaskFilterNotifier extends Notifier<TaskFilterState> {
  @override
  TaskFilterState build() => const TaskFilterState();

  void setStatus(TaskStatusFilter status) =>
      state = state.copyWith(status: status);

  void setCategoryId(int? id) =>
      state = state.copyWith(categoryId: () => id);

  void setPriority(TaskPriority? priority) =>
      state = state.copyWith(priority: () => priority);

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);
}

final taskFilterProvider =
    NotifierProvider<TaskFilterNotifier, TaskFilterState>(
  TaskFilterNotifier.new,
);

final taskCategoriesProvider = StreamProvider<List<TaskCategory>>((ref) {
  return ref.watch(taskRepositoryProvider).watchCategories();
});

final taskStatsProvider = StreamProvider<TaskStats>((ref) {
  return ref.watch(taskRepositoryProvider).watchStats();
});

final taskUpcomingDeadlinesProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(taskRepositoryProvider).watchUpcomingDeadlines(limit: 5);
});

final tasksListProvider = StreamProvider<List<TaskWithCategory>>((ref) {
  final filter = ref.watch(taskFilterProvider);
  return ref.watch(taskRepositoryProvider).watchTasks(
        isCompleted: filter.isCompletedParam,
        categoryId: filter.categoryId,
        priority: filter.priority,
        searchQuery: filter.searchQuery,
      );
});

final taskSubtasksProvider = StreamProvider.family<List<Subtask>, int>((ref, taskId) {
  return ref.watch(taskRepositoryProvider).watchSubtasks(taskId);
});
