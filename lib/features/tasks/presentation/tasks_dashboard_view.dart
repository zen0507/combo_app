import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../settings/presentation/settings_screen.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'add_project_screen.dart';
import 'add_task_screen.dart';
import 'task_design_system.dart';

/// Main Tasks Dashboard matching the purple Tasks Overview reference mockup:
/// - Header greeting + Notification bell
/// - Purple Progress Banner Card with "View Tasks" CTA & Circular % Ring
/// - In Progress horizontal pastel cards
/// - Task Groups (Projects) cards with completion percentages + Add/Edit/Delete
class TasksDashboardView extends ConsumerWidget {
  const TasksDashboardView({
    super.key,
    required this.onOpenSchedule,
    required this.onOpenProjectTasks,
    required this.onOpenOverdueTasks,
  });

  final VoidCallback onOpenSchedule;
  final ValueChanged<int> onOpenProjectTasks;
  final VoidCallback onOpenOverdueTasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allTasks = ref.watch(allTasksStreamProvider).value ?? [];
    final projectSummaries = ref.watch(taskProjectSummariesProvider);

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

    // Today's summary stats (tasks due today or active unscheduled)
    final todayTasks = allTasks.where((row) {
      final d = row.task.dueDate;
      if (d == null) return true;
      return !d.isBefore(todayStart) && !d.isAfter(todayEnd);
    }).toList();

    final summarySet = todayTasks.isNotEmpty ? todayTasks : allTasks;
    final totalCount = summarySet.length;
    final completedCount =
        summarySet.where((r) => r.task.isCompleted).length;
    final remainingCount = totalCount - completedCount;
    final overdueCount = allTasks
        .where(
          (r) =>
              !r.task.isCompleted &&
              r.task.dueDate != null &&
              r.task.dueDate!.isBefore(now),
        )
        .length;

    final progressFraction =
        totalCount == 0 ? 0.0 : completedCount / totalCount;

    final inProgressTasks = allTasks
        .where(
          (r) => !r.task.isCompleted && r.task.status == TaskStatus.inProgress,
        )
        .toList();

    final hasAlerts = overdueCount > 0 ||
        allTasks.any((r) => !r.task.isCompleted && r.task.reminderAt != null);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 104),
      children: [
        // 1. Header with Greeting + View Schedule + Notifications
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: TaskDesignColors.primarySoft,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: TaskDesignColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: const Icon(
                Icons.task_alt_rounded,
                color: TaskDesignColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello · Offline Workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark
                          ? Colors.white70
                          : TaskDesignColors.textSecondary,
                    ),
                  ),
                  Text(
                    "Today's Tasks",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color:
                          isDark ? Colors.white : TaskDesignColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Schedule & Date View',
              style: IconButton.styleFrom(
                backgroundColor:
                    isDark ? const Color(0xFF1D192B) : Colors.white,
              ),
              onPressed: onOpenSchedule,
              icon: const Icon(
                Icons.calendar_month_rounded,
                color: TaskDesignColors.primary,
                size: 21,
              ),
            ),
            TaskNotificationButton(
              hasAlerts: hasAlerts,
              onPressed: () => showTaskAlertsSheet(
                context,
                allTasks,
                onSelectTask: (task) => openAddTaskScreen(
                  context,
                  existing: task,
                ),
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
        const SizedBox(height: 18),

        // 2. Purple Progress Banner Card
        _PurpleProgressCard(
          totalCount: totalCount,
          completedCount: completedCount,
          remainingCount: remainingCount,
          progressFraction: progressFraction,
          onViewTasks: onOpenSchedule,
        ),

        if (overdueCount > 0) ...[
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onOpenOverdueTasks,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: TaskDesignColors.overdueBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: TaskDesignColors.overdueText,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$overdueCount overdue ${overdueCount == 1 ? 'task needs' : 'tasks need'} attention',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: TaskDesignColors.overdueText,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: TaskDesignColors.overdueText,
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),

        // 3. In Progress Section
        _DashboardSectionHeader(
          title: 'In Progress',
          count: inProgressTasks.length,
          trailingLabel: inProgressTasks.isEmpty ? 'Add One' : 'See All',
          onTrailingTap: inProgressTasks.isEmpty
              ? () => openAddTaskScreen(
                    context,
                    initialStatus: TaskStatus.inProgress,
                  )
              : () => ref.read(taskWorkspaceProvider.notifier).openSchedule(
                    date: null,
                    tab: TaskScheduleTab.inProgress,
                    projectId: () => null,
                  ),
        ),
        const SizedBox(height: 12),
        if (inProgressTasks.isEmpty)
          _EmptyDashedBanner(
            icon: Icons.bolt_rounded,
            message:
                'No tasks currently in progress. Mark any task "In Progress" to track active work here.',
            actionLabel: 'Start a Task',
            onTap: () => openAddTaskScreen(
              context,
              initialStatus: TaskStatus.inProgress,
            ),
          )
        else
          SizedBox(
            height: 152,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: inProgressTasks.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final row = inProgressTasks[index];
                return _InProgressTaskCard(
                  row: row,
                  onTap: () => openAddTaskScreen(
                    context,
                    existing: row.task,
                  ),
                  onCompleteTap: () => ref
                      .read(taskRepositoryProvider)
                      .setTaskStatus(row.task, TaskStatus.completed),
                );
              },
            ),
          ),
        const SizedBox(height: 24),

        // 4. Task Groups / Projects Section
        _DashboardSectionHeader(
          title: 'Task Groups',
          count: projectSummaries.length,
          trailingLabel: '+ Project',
          onTrailingTap: () => openAddProjectScreen(context),
        ),
        const SizedBox(height: 12),
        if (projectSummaries.isEmpty)
          _EmptyDashedBanner(
            icon: Icons.folder_copy_outlined,
            message: 'Create a project group to organize related tasks.',
            actionLabel: 'Add Project',
            onTap: () => openAddProjectScreen(context),
          )
        else
          for (final summary in projectSummaries) ...[
            _ProjectGroupCard(
              summary: summary,
              onTap: () => onOpenProjectTasks(summary.category.id),
              onEditTap: () => openAddProjectScreen(
                context,
                existing: summary.category,
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _PurpleProgressCard extends StatelessWidget {
  const _PurpleProgressCard({
    required this.totalCount,
    required this.completedCount,
    required this.remainingCount,
    required this.progressFraction,
    required this.onViewTasks,
  });

  final int totalCount;
  final int completedCount;
  final int remainingCount;
  final double progressFraction;
  final VoidCallback onViewTasks;

  @override
  Widget build(BuildContext context) {
    final headline = totalCount == 0
        ? 'Plan your day\nwith Abacus'
        : progressFraction >= 1.0
            ? 'All tasks done!\nGreat job today'
            : progressFraction >= 0.5
                ? "Your today's task\nalmost done!"
                : "Keep going with\ntoday's tasks!";

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF5F33E1),
            Color(0xFF774FF0),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: TaskDesignColors.primary.withValues(alpha: 0.30),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$completedCount of $totalCount done · $remainingCount left',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('tasks_view_schedule_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: TaskDesignColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onViewTasks,
                  child: const Text(
                    'View Tasks',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          TaskCircularProgressRing(
            progress: progressFraction,
            size: 82,
            strokeWidth: 7.5,
            activeColor: Colors.white,
            trackColor: Colors.white.withValues(alpha: 0.24),
            labelColor: Colors.white,
            fontSize: 16,
          ),
        ],
      ),
    );
  }
}

class _DashboardSectionHeader extends StatelessWidget {
  const _DashboardSectionHeader({
    required this.title,
    required this.count,
    required this.trailingLabel,
    required this.onTrailingTap,
  });

  final String title;
  final int count;
  final String trailingLabel;
  final VoidCallback onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : TaskDesignColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: TaskDesignColors.primarySoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TaskDesignColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: onTrailingTap,
          style: TextButton.styleFrom(
            foregroundColor: TaskDesignColors.primary,
            visualDensity: VisualDensity.compact,
          ),
          child: Text(
            trailingLabel,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _InProgressTaskCard extends StatelessWidget {
  const _InProgressTaskCard({
    required this.row,
    required this.onTap,
    required this.onCompleteTap,
  });

  final TaskWithCategory row;
  final VoidCallback onTap;
  final VoidCallback onCompleteTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catColor = row.category != null
        ? Color(row.category!.colorValue)
        : TaskDesignColors.primary;
    final bgColor = isDark
        ? Color.alphaBlend(
            catColor.withValues(alpha: 0.18),
            const Color(0xFF1D192B),
          )
        : Color.alphaBlend(
            catColor.withValues(alpha: 0.09),
            Colors.white,
          );

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        width: 214,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: catColor.withValues(alpha: 0.16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    row.category?.name ?? 'General',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? Colors.white70
                          : TaskDesignColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TaskGroupIconBadge(
                  color: catColor,
                  icon: taskGroupIconData(row.category?.iconName),
                  size: 30,
                  iconSize: 16,
                  borderRadius: 9,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              row.task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : TaskDesignColors.textPrimary,
              ),
            ),
            if (row.task.description != null &&
                row.task.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                row.task.description!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color:
                      isDark ? Colors.white60 : TaskDesignColors.textSecondary,
                ),
              ),
            ],
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: 0.55,
                minHeight: 6,
                backgroundColor: catColor.withValues(alpha: 0.16),
                valueColor: AlwaysStoppedAnimation<Color>(catColor),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'In Progress',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: catColor,
                  ),
                ),
                GestureDetector(
                  onTap: onCompleteTap,
                  child: Text(
                    'Mark done',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : TaskDesignColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectGroupCard extends StatelessWidget {
  const _ProjectGroupCard({
    required this.summary,
    required this.onTap,
    required this.onEditTap,
  });

  final ProjectSummary summary;
  final VoidCallback onTap;
  final VoidCallback onEditTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catColor = Color(summary.category.colorValue);

    return Material(
      color: isDark ? const Color(0xFF1D192B) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
          child: Row(
            children: [
              TaskGroupIconBadge(
                color: catColor,
                icon: taskGroupIconData(summary.category.iconName),
                size: 44,
                iconSize: 22,
                borderRadius: 13,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? Colors.white
                            : TaskDesignColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${summary.totalCount} ${summary.totalCount == 1 ? 'Task' : 'Tasks'} · ${summary.category.groupTag}',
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
                ),
              ),
              IconButton(
                tooltip: 'Edit Project',
                onPressed: onEditTap,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color:
                      isDark ? Colors.white60 : TaskDesignColors.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              TaskCircularProgressRing(
                progress: summary.completionFraction,
                size: 46,
                strokeWidth: 4.5,
                activeColor: catColor,
                trackColor: catColor.withValues(alpha: 0.16),
                labelColor:
                    isDark ? Colors.white : TaskDesignColors.textPrimary,
                fontSize: 11,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDashedBanner extends StatelessWidget {
  const _EmptyDashedBanner({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D192B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: TaskDesignColors.borderLight.withValues(alpha: isDark ? 0.2 : 1),
        ),
      ),
      child: Row(
        children: [
          TaskGroupIconBadge(
            color: TaskDesignColors.primary,
            icon: icon,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color:
                    isDark ? Colors.white70 : TaskDesignColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onTap,
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: TaskDesignColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
