import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/task_repository.dart';

/// Filter status for legacy/compact tasks list queries.
enum TaskStatusFilter {
  pending,
  completed,
  all,
}

/// Filter tabs shown on the Today's Tasks schedule screen.
enum TaskScheduleTab {
  all,
  todo,
  inProgress,
  completed,
}

/// Active view inside the Tasks workspace.
enum TaskWorkspaceTab {
  dashboard,
  schedule,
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

/// Workspace UI state for Tasks Dashboard & Today's Tasks schedule view.
class TaskWorkspaceState {
  const TaskWorkspaceState({
    this.activeTab = TaskWorkspaceTab.dashboard,
    this.scheduleTab = TaskScheduleTab.all,
    this.selectedDate,
    this.projectId,
    this.overdueOnly = false,
    this.searchQuery = '',
  });

  final TaskWorkspaceTab activeTab;
  final TaskScheduleTab scheduleTab;
  final DateTime? selectedDate;
  final int? projectId;
  final bool overdueOnly;
  final String searchQuery;

  TaskWorkspaceState copyWith({
    TaskWorkspaceTab? activeTab,
    TaskScheduleTab? scheduleTab,
    DateTime? Function()? selectedDate,
    int? Function()? projectId,
    bool? overdueOnly,
    String? searchQuery,
  }) {
    return TaskWorkspaceState(
      activeTab: activeTab ?? this.activeTab,
      scheduleTab: scheduleTab ?? this.scheduleTab,
      selectedDate: selectedDate != null ? selectedDate() : this.selectedDate,
      projectId: projectId != null ? projectId() : this.projectId,
      overdueOnly: overdueOnly ?? this.overdueOnly,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class TaskWorkspaceNotifier extends Notifier<TaskWorkspaceState> {
  @override
  TaskWorkspaceState build() {
    final now = DateTime.now();
    final startInSchedule = ref.watch(
      appPreferencesProvider.select((p) => p.taskStartInSchedule),
    );
    return TaskWorkspaceState(
      activeTab: startInSchedule
          ? TaskWorkspaceTab.schedule
          : TaskWorkspaceTab.dashboard,
      selectedDate: DateTime(now.year, now.month, now.day),
    );
  }

  void openDashboard() =>
      state = state.copyWith(activeTab: TaskWorkspaceTab.dashboard);

  void openSchedule({
    DateTime? date,
    TaskScheduleTab? tab,
    int? Function()? projectId,
    bool overdueOnly = false,
  }) {
    state = state.copyWith(
      activeTab: TaskWorkspaceTab.schedule,
      selectedDate: date != null ? () => DateTime(date.year, date.month, date.day) : null,
      scheduleTab: tab ?? state.scheduleTab,
      projectId: projectId,
      overdueOnly: overdueOnly,
    );
  }

  void setScheduleTab(TaskScheduleTab tab) =>
      state = state.copyWith(scheduleTab: tab, overdueOnly: false);

  void setSelectedDate(DateTime? date) => state = state.copyWith(
        selectedDate: () =>
            date == null ? null : DateTime(date.year, date.month, date.day),
        overdueOnly: false,
      );

  void setProjectFilter(int? projectId) =>
      state = state.copyWith(projectId: () => projectId);

  void setOverdueOnly(bool overdueOnly) =>
      state = state.copyWith(overdueOnly: overdueOnly);

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void clearScheduleFilters() {
    final now = DateTime.now();
    state = TaskWorkspaceState(
      activeTab: TaskWorkspaceTab.schedule,
      selectedDate: DateTime(now.year, now.month, now.day),
    );
  }
}

final taskWorkspaceProvider =
    NotifierProvider<TaskWorkspaceNotifier, TaskWorkspaceState>(
  TaskWorkspaceNotifier.new,
);

/// Computed progress statistics for a project / task group.
class ProjectSummary {
  const ProjectSummary({
    required this.category,
    required this.totalCount,
    required this.todoCount,
    required this.inProgressCount,
    required this.completedCount,
  });

  final TaskCategory category;
  final int totalCount;
  final int todoCount;
  final int inProgressCount;
  final int completedCount;

  double get completionFraction =>
      totalCount == 0 ? 0.0 : completedCount / totalCount;

  int get completionPercent => (completionFraction * 100).round();
}

final taskCategoriesProvider = StreamProvider<List<TaskCategory>>((ref) {
  return ref.watch(taskRepositoryProvider).watchCategories();
});

final taskStatsProvider = StreamProvider<TaskStats>((ref) {
  return ref.watch(taskRepositoryProvider).watchStats();
});

final taskUpcomingDeadlinesProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(taskRepositoryProvider).watchUpcomingDeadlines(limit: 5);
});

final allTasksStreamProvider = StreamProvider<List<TaskWithCategory>>((ref) {
  return ref.watch(taskRepositoryProvider).watchTasks();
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

final taskProjectSummariesProvider = Provider<List<ProjectSummary>>((ref) {
  final categories = ref.watch(taskCategoriesProvider).value ?? [];
  final allTasks = ref.watch(allTasksStreamProvider).value ?? [];

  return categories.map((category) {
    final matching = allTasks
        .where((row) => row.task.categoryId == category.id)
        .toList();
    var todo = 0;
    var inProgress = 0;
    var completed = 0;
    for (final row in matching) {
      switch (row.task.status) {
        case TaskStatus.todo:
          if (row.task.isCompleted) {
            completed++;
          } else {
            todo++;
          }
        case TaskStatus.inProgress:
          if (row.task.isCompleted) {
            completed++;
          } else {
            inProgress++;
          }
        case TaskStatus.completed:
          completed++;
      }
    }
    return ProjectSummary(
      category: category,
      totalCount: matching.length,
      todoCount: todo,
      inProgressCount: inProgress,
      completedCount: completed,
    );
  }).toList();
});
