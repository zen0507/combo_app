import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/presentation/settings_screen.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'add_task_screen.dart';
import 'task_design_system.dart';

/// Today's Tasks schedule screen matching the purple Tasks List mockup:
/// - Back arrow to Dashboard + "Today's Tasks" + Search + Notification bell
/// - Horizontal Date Selector strip with purple active card
/// - Filter pills (All, To Do, In Progress, Completed)
/// - Task cards with category badge, due time, overdue tag, checkbox & status toggle
class TasksScheduleView extends ConsumerStatefulWidget {
  const TasksScheduleView({
    super.key,
    required this.onBackToDashboard,
  });

  final VoidCallback onBackToDashboard;

  @override
  ConsumerState<TasksScheduleView> createState() => _TasksScheduleViewState();
}

class _TasksScheduleViewState extends ConsumerState<TasksScheduleView> {
  bool _showSearch = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final workspace = ref.watch(taskWorkspaceProvider);
    final notifier = ref.read(taskWorkspaceProvider.notifier);
    final allTasks = ref.watch(allTasksStreamProvider).value ?? [];
    final categories = ref.watch(taskCategoriesProvider).value ?? [];

    final now = DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);

    // 14-day window centered around today (-2 days to +11 days)
    final dateStrip = List.generate(
      14,
      (i) => todayDay.add(Duration(days: i - 2)),
    );

    final q = workspace.searchQuery.trim().toLowerCase();
    final filtered = allTasks.where((row) {
      if (workspace.projectId != null &&
          row.task.categoryId != workspace.projectId) {
        return false;
      }
      if (workspace.overdueOnly) {
        final d = row.task.dueDate;
        if (row.task.isCompleted || d == null || !d.isBefore(now)) {
          return false;
        }
      } else if (workspace.selectedDate != null) {
        final target = workspace.selectedDate!;
        final due = row.task.dueDate;
        final isTodayTarget = target == todayDay;
        if (due == null) {
          // Keep unscheduled tasks visible on Today so quick tasks are never lost.
          if (!isTodayTarget) return false;
        } else {
          final dueDay = DateTime(due.year, due.month, due.day);
          if (dueDay != target) return false;
        }
      }

      switch (workspace.scheduleTab) {
        case TaskScheduleTab.all:
          break;
        case TaskScheduleTab.todo:
          if (row.task.isCompleted || row.task.status != TaskStatus.todo) {
            return false;
          }
        case TaskScheduleTab.inProgress:
          if (row.task.isCompleted ||
              row.task.status != TaskStatus.inProgress) {
            return false;
          }
        case TaskScheduleTab.completed:
          if (!row.task.isCompleted) return false;
      }

      if (q.isNotEmpty &&
          !row.task.title.toLowerCase().contains(q) &&
          !(row.task.description?.toLowerCase().contains(q) ?? false)) {
        return false;
      }
      return true;
    }).toList();

    final hasAlerts = allTasks.any(
      (r) =>
          !r.task.isCompleted &&
          (r.task.reminderAt != null ||
              (r.task.dueDate != null && r.task.dueDate!.isBefore(now))),
    );

    final activeProject = workspace.projectId == null
        ? null
        : categories.where((c) => c.id == workspace.projectId).firstOrNull;

    return Column(
      children: [
        // Header Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back to Tasks Overview',
                onPressed: widget.onBackToDashboard,
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: isDark ? Colors.white : TaskDesignColors.textPrimary,
                ),
              ),
              Expanded(
                child: Text(
                  "Today's Tasks",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : TaskDesignColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Search Tasks',
                onPressed: () {
                  setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) {
                      _searchController.clear();
                      notifier.setSearchQuery('');
                    }
                  });
                },
                icon: Icon(
                  _showSearch ? Icons.close_rounded : Icons.search_rounded,
                  color: isDark ? Colors.white : TaskDesignColors.textPrimary,
                ),
              ),
              TaskNotificationButton(
                hasAlerts: hasAlerts,
                onPressed: () => showTaskAlertsSheet(
                  context,
                  allTasks,
                  onSelectTask: (t) => openAddTaskScreen(context, existing: t),
                ),
              ),
              IconButton(
                tooltip: 'Tasks Settings',
                onPressed: () =>
                    openScopedSettings(context, SettingsScope.tasks),
                icon: Icon(
                  Icons.settings_outlined,
                  color: isDark ? Colors.white : TaskDesignColors.textPrimary,
                  size: 21,
                ),
              ),
            ],
          ),
        ),

        if (_showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: TextField(
              controller: _searchController,
              onChanged: notifier.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search tasks by title or notes...',
                prefixIcon: const Icon(Icons.search, size: 19),
                isDense: true,
                filled: true,
                fillColor: isDark ? const Color(0xFF1D192B) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

        // Horizontal Date Selector
        SizedBox(
          height: 86,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            scrollDirection: Axis.horizontal,
            itemCount: dateStrip.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              if (index == 0) {
                final isAllSelected =
                    workspace.selectedDate == null && !workspace.overdueOnly;
                return _DateSelectorTile(
                  monthLabel: 'View',
                  dayLabel: 'All',
                  weekdayLabel: 'Dates',
                  selected: isAllSelected,
                  onTap: () => notifier.setSelectedDate(null),
                );
              }
              final date = dateStrip[index - 1];
              final selected = !workspace.overdueOnly &&
                  workspace.selectedDate != null &&
                  workspace.selectedDate == date;
              return _DateSelectorTile(
                monthLabel: DateFormat('MMM').format(date),
                dayLabel: DateFormat('d').format(date),
                weekdayLabel: DateFormat('E').format(date),
                selected: selected,
                onTap: () => notifier.setSelectedDate(date),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Status Filter Tabs
        SizedBox(
          height: 38,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            scrollDirection: Axis.horizontal,
            children: [
              for (final tab in TaskScheduleTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _ScheduleFilterPill(
                    label: switch (tab) {
                      TaskScheduleTab.all => 'All',
                      TaskScheduleTab.todo => 'To Do',
                      TaskScheduleTab.inProgress => 'In Progress',
                      TaskScheduleTab.completed => 'Completed',
                    },
                    selected:
                        !workspace.overdueOnly && workspace.scheduleTab == tab,
                    onTap: () => notifier.setScheduleTab(tab),
                  ),
                ),
              if (activeProject != null)
                InputChip(
                  label: Text(activeProject.name),
                  backgroundColor: TaskDesignColors.primarySoft,
                  onDeleted: () => notifier.setProjectFilter(null),
                ),
              if (workspace.overdueOnly)
                InputChip(
                  label: const Text('Overdue'),
                  backgroundColor: TaskDesignColors.overdueBg,
                  labelStyle: const TextStyle(
                    color: TaskDesignColors.overdueText,
                    fontWeight: FontWeight.w600,
                  ),
                  onDeleted: () => notifier.setOverdueOnly(false),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Task List
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: TaskDesignColors.primarySoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.task_alt_rounded,
                            size: 32,
                            color: TaskDesignColors.primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No tasks for this view',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : TaskDesignColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap + to create a new task or switch to "All Dates".',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? Colors.white60
                                : TaskDesignColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton(
                              onPressed: () => notifier.setSelectedDate(null),
                              child: const Text('Show All Dates'),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: TaskDesignColors.primary,
                              ),
                              onPressed: () => openAddTaskScreen(
                                context,
                                initialCategoryId: workspace.projectId,
                                initialDueDate: workspace.selectedDate,
                              ),
                              child: const Text('Add Task'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 104),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final row = filtered[index];
                    return _ScheduleTaskCard(
                      row: row,
                      onTap: () =>
                          openAddTaskScreen(context, existing: row.task),
                      onToggleDone: () => ref
                          .read(taskRepositoryProvider)
                          .toggleTaskCompletion(row.task),
                      onCycleStatus: () {
                        final next = switch (row.task.status) {
                          TaskStatus.todo => TaskStatus.inProgress,
                          TaskStatus.inProgress => TaskStatus.completed,
                          TaskStatus.completed => TaskStatus.todo,
                        };
                        ref
                            .read(taskRepositoryProvider)
                            .setTaskStatus(row.task, next);
                      },
                      onDelete: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Delete Task?',
                          message:
                              'Delete "${row.task.title}" and its subtasks?',
                        );
                        if (ok) {
                          await ref
                              .read(taskRepositoryProvider)
                              .deleteTask(row.task);
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _DateSelectorTile extends StatelessWidget {
  const _DateSelectorTile({
    required this.monthLabel,
    required this.dayLabel,
    required this.weekdayLabel,
    required this.selected,
    required this.onTap,
  });

  final String monthLabel;
  final String dayLabel;
  final String weekdayLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? TaskDesignColors.primary
          : (isDark ? const Color(0xFF1D192B) : Colors.white),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 60,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: TaskDesignColors.primary.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : (isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ]),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                monthLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.85)
                      : (isDark
                          ? Colors.white60
                          : TaskDesignColors.textSecondary),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dayLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white : TaskDesignColors.textPrimary),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                weekdayLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.85)
                      : (isDark
                          ? Colors.white60
                          : TaskDesignColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleFilterPill extends StatelessWidget {
  const _ScheduleFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? TaskDesignColors.primary
          : (isDark ? const Color(0xFF231D35) : TaskDesignColors.primarySoft),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected
                    ? Colors.white
                    : (isDark ? Colors.white70 : TaskDesignColors.primary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleTaskCard extends StatelessWidget {
  const _ScheduleTaskCard({
    required this.row,
    required this.onTap,
    required this.onToggleDone,
    required this.onCycleStatus,
    required this.onDelete,
  });

  final TaskWithCategory row;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;
  final VoidCallback onCycleStatus;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final task = row.task;
    final catColor = row.category != null
        ? Color(row.category!.colorValue)
        : TaskDesignColors.primary;
    final now = DateTime.now();
    final isOverdue =
        !task.isCompleted && task.dueDate != null && task.dueDate!.isBefore(now);

    final effectiveStatus =
        task.isCompleted ? TaskStatus.completed : task.status;

    return Material(
      color: isDark ? const Color(0xFF1D192B) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onDelete,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF5F33E1).withValues(alpha: 0.05),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: Category name + Pastel Icon Badge
              Row(
                children: [
                  Expanded(
                    child: Text(
                      row.category?.name ?? 'General Task',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? Colors.white60
                            : TaskDesignColors.textSecondary,
                      ),
                    ),
                  ),
                  if (task.priority == TaskPriority.high ||
                      task.priority == TaskPriority.urgent) ...[
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: taskPriorityColor(task.priority)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        taskPriorityLabel(task.priority),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: taskPriorityColor(task.priority),
                        ),
                      ),
                    ),
                  ],
                  TaskGroupIconBadge(
                    color: catColor,
                    icon: taskGroupIconData(row.category?.iconName),
                    size: 28,
                    iconSize: 15,
                    borderRadius: 8,
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Middle: Checkbox + Task Title & Description
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Checkbox(
                    value: task.isCompleted,
                    activeColor: TaskDesignColors.primary,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                    onChanged: (_) => onToggleDone(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: task.isCompleted
                                ? (isDark
                                    ? Colors.white54
                                    : TaskDesignColors.textSecondary)
                                : (isDark
                                    ? Colors.white
                                    : TaskDesignColors.textPrimary),
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        if (task.description != null &&
                            task.description!.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            task.description!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.white60
                                  : TaskDesignColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Bottom row: Clock + Time/Due Date & Status Pill
              Row(
                children: [
                  Icon(
                    Icons.access_time_filled_rounded,
                    size: 15,
                    color: isOverdue
                        ? TaskDesignColors.overdueText
                        : TaskDesignColors.primaryLight,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      task.dueDate == null
                          ? 'Anytime'
                          : isOverdue
                              ? 'Overdue · ${AppFormatters.shortDateTime(task.dueDate!)}'
                              : DateFormat('hh:mm a · d MMM')
                                  .format(task.dueDate!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            isOverdue ? FontWeight.w700 : FontWeight.w500,
                        color: isOverdue
                            ? TaskDesignColors.overdueText
                            : TaskDesignColors.primary,
                      ),
                    ),
                  ),
                  TaskStatusPill(
                    status: effectiveStatus,
                    onTap: onCycleStatus,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
