import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/presentation/settings_screen.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'add_task_screen.dart';
import 'task_design_system.dart';

/// Today's Tasks schedule screen styled cleanly with Charcoal + Champagne tokens.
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
    final t = context.tokens;
    final workspace = ref.watch(taskWorkspaceProvider);
    final notifier = ref.read(taskWorkspaceProvider.notifier);
    final allTasks = ref.watch(allTasksStreamProvider).value ?? [];
    final categories = ref.watch(taskCategoriesProvider).value ?? [];

    final now = DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);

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
                  color: t.textPrimary,
                ),
              ),
              Expanded(
                child: Text(
                  "Today's Tasks",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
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
                  color: t.textPrimary,
                ),
              ),
              TaskNotificationButton(
                hasAlerts: hasAlerts,
                onPressed: () => showTaskAlertsSheet(
                  context,
                  allTasks,
                  onSelectTask: (task) =>
                      openAddTaskScreen(context, existing: task),
                ),
              ),
              IconButton(
                tooltip: 'Tasks Settings',
                onPressed: () =>
                    openScopedSettings(context, SettingsScope.tasks),
                icon: Icon(
                  Icons.settings_outlined,
                  color: t.textPrimary,
                  size: 21,
                ),
              ),
            ],
          ),
        ),

        if (_showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              10,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: notifier.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search tasks by title or notes...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                isDense: true,
                filled: true,
                fillColor: t.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  borderSide: BorderSide(color: t.border),
                ),
              ),
            ),
          ),

        // Horizontal Date Selector
        SizedBox(
          height: 92,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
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

        // Status Filter Pills
        SizedBox(
          height: 38,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            scrollDirection: Axis.horizontal,
            children: [
              for (final tab in TaskScheduleTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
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
                  backgroundColor: t.selected,
                  onDeleted: () => notifier.setProjectFilter(null),
                ),
              if (workspace.overdueOnly)
                InputChip(
                  label: const Text('Overdue'),
                  backgroundColor: t.expense.withValues(alpha: 0.14),
                  labelStyle: TextStyle(
                    color: t.expense,
                    fontWeight: FontWeight.w600,
                  ),
                  onDeleted: () => notifier.setOverdueOnly(false),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Task List
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: t.selected,
                            borderRadius:
                                BorderRadius.circular(AppRadius.card),
                            border: Border.all(color: t.border),
                          ),
                          child: Icon(
                            Icons.task_alt_rounded,
                            size: 32,
                            color: t.primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No tasks for this view',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap + to create a new task or switch to "All Dates".',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: t.textSecondary,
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
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    4,
                    AppSpacing.lg,
                    104,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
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
    final t = context.tokens;
    return Material(
      color: selected ? t.selected : t.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Container(
          width: 62,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: selected ? t.accent : t.border,
              width: selected ? 1.4 : 1,
            ),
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
                  color: selected ? t.textPrimary : t.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dayLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                weekdayLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: selected ? t.textPrimary : t.textSecondary,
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
    final t = context.tokens;
    return Material(
      color: selected ? t.selected : t.surface,
      borderRadius: BorderRadius.circular(AppRadius.button),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(
              color: selected ? t.accent : t.border,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? t.textPrimary : t.textSecondary,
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
    final t = context.tokens;
    final task = row.task;
    final catColor = taskCategoryAccentColor(row.category, t);
    final now = DateTime.now();
    final isOverdue =
        !task.isCompleted && task.dueDate != null && task.dueDate!.isBefore(now);

    final effectiveStatus =
        task.isCompleted ? TaskStatus.completed : task.status;

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        onLongPress: onDelete,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: isOverdue ? t.expense.withValues(alpha: 0.45) : t.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        color: t.textSecondary,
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
                        color: taskPriorityColor(task.priority, t)
                            .withValues(alpha: t.isDark ? 0.22 : 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.small),
                      ),
                      child: Text(
                        taskPriorityLabel(task.priority),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: taskPriorityColor(task.priority, t),
                        ),
                      ),
                    ),
                  ],
                  TaskGroupIconBadge(
                    color: catColor,
                    icon: taskGroupIconData(row.category?.iconName),
                    size: 28,
                    iconSize: 15,
                    borderRadius: AppRadius.small,
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Checkbox(
                    value: task.isCompleted,
                    visualDensity: VisualDensity.compact,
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
                                ? t.textSecondary
                                : t.textPrimary,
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
                              color: t.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              Row(
                children: [
                  Icon(
                    Icons.access_time_filled_rounded,
                    size: 15,
                    color: isOverdue ? t.expense : t.accent,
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
                        fontSize: 12,
                        fontWeight:
                            isOverdue ? FontWeight.w700 : FontWeight.w500,
                        color: isOverdue ? t.expense : t.textSecondary,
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
