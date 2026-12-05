import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/daos/task_dao.dart';
import '../../../core/theme/app_theme.dart';
import '../viewmodel/task_viewmodel.dart';
import 'add_task_screen.dart';
import 'task_design_system.dart';
import 'tasks_dashboard_view.dart';
import 'tasks_schedule_view.dart';

/// Backward-compatible alias for all tasks stream.
final taskDaoAllStreamProvider =
    StreamProvider<List<TaskWithCategory>>((ref) {
  return ref.watch(allTasksStreamProvider.future).asStream();
});

/// Task Management & Project workspace styled with Charcoal + Champagne tokens.
class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final workspace = ref.watch(taskWorkspaceProvider);
    final notifier = ref.read(taskWorkspaceProvider.notifier);

    return Scaffold(
      backgroundColor: t.background,
      floatingActionButton: FloatingActionButton(
        key: const Key('tasks_full_editor_btn'),
        heroTag: 'tasks_fab',
        tooltip: 'Add Task',
        backgroundColor: t.primary,
        foregroundColor: t.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        elevation: 2,
        onPressed: () => openAddTaskScreen(
          context,
          initialCategoryId: workspace.projectId,
          initialDueDate: workspace.selectedDate ?? DateTime.now(),
        ),
        child: const Icon(Icons.add_rounded, size: 26),
      ),
      body: TaskWorkspaceBackdrop(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: workspace.activeTab == TaskWorkspaceTab.dashboard
                ? TasksDashboardView(
                    key: const ValueKey('tasks_dashboard'),
                    onOpenSchedule: () => notifier.openSchedule(
                      date: DateTime.now(),
                      tab: TaskScheduleTab.all,
                      projectId: () => null,
                    ),
                    onOpenProjectTasks: (projectId) => notifier.openSchedule(
                      date: null,
                      tab: TaskScheduleTab.all,
                      projectId: () => projectId,
                    ),
                    onOpenOverdueTasks: () => notifier.openSchedule(
                      date: null,
                      tab: TaskScheduleTab.all,
                      projectId: () => null,
                      overdueOnly: true,
                    ),
                  )
                : TasksScheduleView(
                    key: const ValueKey('tasks_schedule'),
                    onBackToDashboard: notifier.openDashboard,
                  ),
          ),
        ),
      ),
    );
  }
}
