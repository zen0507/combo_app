import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/presentation/settings_screen.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'add_project_screen.dart';
import 'add_task_screen.dart';
import 'task_design_system.dart';

/// Main Tasks Dashboard styled cleanly with Charcoal + Champagne tokens.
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
    final t = context.tokens;
    final allTasks = ref.watch(allTasksStreamProvider).value ?? [];
    final projectSummaries = ref.watch(taskProjectSummariesProvider);

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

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
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        10,
        AppSpacing.lg,
        104,
      ),
      children: [
        // 1. Header with Greeting + Schedule + Notifications + Settings
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: t.selected,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: t.accent.withValues(alpha: 0.45)),
              ),
              child: Icon(
                Icons.task_alt_rounded,
                color: t.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Offline Workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: t.textSecondary,
                    ),
                  ),
                  Text(
                    "Today's Tasks",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Schedule & Date View',
              style: IconButton.styleFrom(
                backgroundColor: t.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  side: BorderSide(color: t.border),
                ),
              ),
              onPressed: onOpenSchedule,
              icon: Icon(
                Icons.calendar_month_rounded,
                color: t.textPrimary,
                size: 20,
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
                color: t.textPrimary,
                size: 21,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // 2. Balanced Charcoal + Champagne Progress Banner Card
        _TasksProgressBanner(
          totalCount: totalCount,
          completedCount: completedCount,
          remainingCount: remainingCount,
          progressFraction: progressFraction,
          onViewTasks: onOpenSchedule,
        ),

        if (overdueCount > 0) ...[
          const SizedBox(height: AppSpacing.md),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: onOpenOverdueTasks,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: t.expense.withValues(alpha: t.isDark ? 0.20 : 0.12),
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: t.expense.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: t.expense,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$overdueCount overdue ${overdueCount == 1 ? 'task needs' : 'tasks need'} attention',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: t.expense,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: t.expense),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),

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
        const SizedBox(height: AppSpacing.md),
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
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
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
        const SizedBox(height: AppSpacing.xl),

        // 4. Task Groups / Projects Section
        _DashboardSectionHeader(
          title: 'Task Groups',
          count: projectSummaries.length,
          trailingLabel: '+ Project',
          onTrailingTap: () => openAddProjectScreen(context),
        ),
        const SizedBox(height: AppSpacing.md),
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
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }
}

class _TasksProgressBanner extends StatelessWidget {
  const _TasksProgressBanner({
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
    final t = context.tokens;
    final headline = totalCount == 0
        ? 'Plan your day\nwith Abacus'
        : progressFraction >= 1.0
            ? 'All tasks done!\nGreat job today'
            : progressFraction >= 0.5
                ? "Your today's task\nalmost done!"
                : "Keep going with\ntoday's tasks!";

    // Charcoal hero banner in Light mode; elevated Charcoal surface with Champagne ring in Dark mode
    final bannerBg = t.isDark ? t.surface : t.primary;
    const bannerTitleColor = Color(0xFFF3F0E8);
    final bannerSubColor = bannerTitleColor.withValues(alpha: 0.78);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bannerBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: t.isDark ? t.border : t.primary,
        ),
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
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: bannerTitleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$completedCount of $totalCount done · $remainingCount left',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: bannerSubColor,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('tasks_view_schedule_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: t.isDark ? t.accent : t.surface,
                    foregroundColor: const Color(0xFF202522),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                  ),
                  onPressed: onViewTasks,
                  child: const Text(
                    'View Tasks',
                    style: TextStyle(
                      fontSize: 14,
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
            activeColor: t.accent,
            trackColor: bannerTitleColor.withValues(alpha: 0.18),
            labelColor: bannerTitleColor,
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
    final t = context.tokens;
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
                    color: t.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: t.selected,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  border: Border.all(color: t.border),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        TextButton(
          onPressed: onTrailingTap,
          style: TextButton.styleFrom(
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
    final t = context.tokens;
    final catColor = taskCategoryAccentColor(row.category, t);

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: onTap,
      child: Container(
        width: 214,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: t.border),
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
                      color: t.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                TaskGroupIconBadge(
                  color: catColor,
                  icon: taskGroupIconData(row.category?.iconName),
                  size: 30,
                  iconSize: 16,
                  borderRadius: AppRadius.small,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              row.task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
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
                  fontSize: 12,
                  color: t.textSecondary,
                ),
              ),
            ],
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: 0.55,
                minHeight: 5,
                backgroundColor: t.surfaceSecondary,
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
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: t.warning,
                  ),
                ),
                GestureDetector(
                  onTap: onCompleteTap,
                  child: Text(
                    'Mark done',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: t.accent,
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
    final t = context.tokens;
    final catColor = taskCategoryAccentColor(summary.category, t);

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              TaskGroupIconBadge(
                color: catColor,
                icon: taskGroupIconData(summary.category.iconName),
                size: 44,
                iconSize: 22,
                borderRadius: AppRadius.button,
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
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${summary.totalCount} ${summary.totalCount == 1 ? 'Task' : 'Tasks'} · ${summary.category.groupTag}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: t.textSecondary,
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
                  color: t.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              TaskCircularProgressRing(
                progress: summary.completionFraction,
                size: 46,
                strokeWidth: 4.5,
                activeColor: catColor,
                trackColor: t.surfaceSecondary,
                labelColor: t.textPrimary,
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
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          TaskGroupIconBadge(
            color: t.primary,
            icon: icon,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color: t.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TextButton(
            onPressed: onTap,
            child: Text(
              actionLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
