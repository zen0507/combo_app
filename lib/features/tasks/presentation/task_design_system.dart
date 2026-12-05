import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';

/// Curated icon choices for Projects / Task Groups.
const List<({String name, String label, IconData icon})> taskProjectIconOptions = [
  (name: 'work_outline', label: 'Work', icon: Icons.work_outline_rounded),
  (name: 'person', label: 'Personal', icon: Icons.person_outline_rounded),
  (name: 'menu_book', label: 'Study', icon: Icons.menu_book_rounded),
  (
    name: 'account_balance_wallet',
    label: 'Finance',
    icon: Icons.account_balance_wallet_outlined,
  ),
  (name: 'code', label: 'Dev', icon: Icons.code_rounded),
  (name: 'shopping_cart', label: 'Shopping', icon: Icons.shopping_bag_outlined),
  (name: 'fitness_center', label: 'Health', icon: Icons.fitness_center_rounded),
  (name: 'rocket_launch', label: 'Launch', icon: Icons.rocket_launch_outlined),
];

/// Subtle category accent color options aligned with the Charcoal + Champagne palette.
const List<int> taskProjectColorOptions = [
  0xFFB98565, // Terracotta (Food / Warm)
  0xFF71889B, // Slate Blue (Transport / Work)
  0xFF8D80A7, // Muted Lavender (Education / Study)
  0xFF779B85, // Sage Green (Health)
  0xFFB58C72, // Clay (Shopping)
  0xFF9B8A70, // Warm Stone (Housing)
  0xFF9B83A3, // Plum (Personal / Entertainment)
  0xFF6F967D, // Eucalyptus (Finance / Savings)
];

const List<String> taskProjectGroupTags = [
  'Work',
  'Personal',
  'Study',
  'Finance',
  'Health',
  'General',
];

IconData taskGroupIconData(String? iconName) {
  for (final item in taskProjectIconOptions) {
    if (item.name == iconName) return item.icon;
  }
  return Icons.folder_copy_outlined;
}

/// Resolves a task project's subtle Charcoal + Champagne accent color, remapping
/// old seeded vivid neon defaults while preserving custom user color choices.
Color taskCategoryAccentColor(TaskCategory? category, AppDesignTokens tokens) {
  if (category == null) return tokens.primary;
  final raw = category.colorValue;
  const legacySeedColors = {
    0xFFF43F5E,
    0xFF7C3AED,
    0xFFF97316,
    0xFF0EA5E9,
    0xFF5F33E1,
  };
  if (category.isDefault || legacySeedColors.contains(raw)) {
    return switch (category.groupTag.toLowerCase()) {
      'work' => AppCategoryColors.housing,
      'personal' => AppCategoryColors.entertainment,
      'study' => AppCategoryColors.education,
      'finance' => AppCategoryColors.savings,
      'health' => AppCategoryColors.health,
      _ => AppCategoryColors.transport,
    };
  }
  return Color(raw);
}

Color taskPastelTint(Color accent, AppDesignTokens tokens) {
  return AppCategoryColors.iconBadgeBackground(accent, tokens.brightness);
}

String taskStatusLabel(TaskStatus status) {
  return switch (status) {
    TaskStatus.todo => 'To-do',
    TaskStatus.inProgress => 'In Progress',
    TaskStatus.completed => 'Completed',
  };
}

String taskPriorityLabel(TaskPriority priority) {
  return switch (priority) {
    TaskPriority.low => 'Low',
    TaskPriority.medium => 'Medium',
    TaskPriority.high => 'High',
    TaskPriority.urgent => 'Urgent',
  };
}

Color taskPriorityColor(TaskPriority priority, AppDesignTokens tokens) {
  return switch (priority) {
    TaskPriority.low => tokens.textSecondary,
    TaskPriority.medium => tokens.information,
    TaskPriority.high => tokens.warning,
    TaskPriority.urgent => tokens.expense,
  };
}

/// Clean neutral canvas backdrop using the centralized [AppDesignTokens].
class TaskWorkspaceBackdrop extends StatelessWidget {
  const TaskWorkspaceBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.tokens.background,
      child: child,
    );
  }
}

/// Circular completion ring widget used in the Tasks banner and Project cards.
class TaskCircularProgressRing extends StatelessWidget {
  const TaskCircularProgressRing({
    super.key,
    required this.progress,
    required this.size,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
    required this.labelColor,
    this.fontSize = 13,
  });

  final double progress;
  final double size;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;
  final Color labelColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final percent = (clamped * 100).round();

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: clamped,
          strokeWidth: strokeWidth,
          activeColor: activeColor,
          trackColor: trackColor,
        ),
        child: Center(
          child: Text(
            '$percent%',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: labelColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Interactive status badge pill (`To-do`, `In Progress`, `Completed`).
class TaskStatusPill extends StatelessWidget {
  const TaskStatusPill({
    super.key,
    required this.status,
    this.onTap,
  });

  final TaskStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg) = switch (status) {
      TaskStatus.todo => (t.surfaceSecondary, t.textPrimary),
      TaskStatus.inProgress => (
          t.warning.withValues(alpha: t.isDark ? 0.22 : 0.14),
          t.warning,
        ),
      TaskStatus.completed => (
          t.income.withValues(alpha: t.isDark ? 0.22 : 0.14),
          t.income,
        ),
    };

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.small),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            taskStatusLabel(status),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Square icon container used on task cards and project groups.
class TaskGroupIconBadge extends StatelessWidget {
  const TaskGroupIconBadge({
    super.key,
    required this.color,
    required this.icon,
    this.size = 38,
    this.iconSize = 20,
    this.borderRadius = 8,
  });

  final Color color;
  final IconData icon;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: taskPastelTint(color, t),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}

/// Notification bell button with active indicator dot when reminders or overdue items exist.
class TaskNotificationButton extends StatelessWidget {
  const TaskNotificationButton({
    super.key,
    required this.hasAlerts,
    required this.onPressed,
  });

  final bool hasAlerts;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IconButton(
      tooltip: 'Reminders & Overdue Alerts',
      onPressed: onPressed,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            Icons.notifications_outlined,
            color: t.textPrimary,
            size: 24,
          ),
          if (hasAlerts)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: t.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.background, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows upcoming task reminders and overdue items in a clean bottom sheet.
Future<void> showTaskAlertsSheet(
  BuildContext context,
  List<TaskWithCategory> allTasks, {
  required ValueChanged<Task> onSelectTask,
}) {
  final now = DateTime.now();
  final alerts = allTasks.where((row) {
    if (row.task.isCompleted) return false;
    final hasReminder = row.task.reminderAt != null;
    final isOverdue =
        row.task.dueDate != null && row.task.dueDate!.isBefore(now);
    return hasReminder || isOverdue;
  }).toList();

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final t = ctx.tokens;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reminders & Overdue Alerts',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (alerts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No overdue tasks or scheduled reminders right now.',
                    style: TextStyle(color: t.textSecondary),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: alerts.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: t.border),
                    itemBuilder: (_, index) {
                      final row = alerts[index];
                      final isOverdue = row.task.dueDate != null &&
                          row.task.dueDate!.isBefore(now);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: TaskGroupIconBadge(
                          color: isOverdue ? t.expense : t.accent,
                          icon: isOverdue
                              ? Icons.warning_amber_rounded
                              : Icons.notifications_active_outlined,
                        ),
                        title: Text(
                          row.task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          isOverdue
                              ? 'Overdue · Due ${AppFormatters.shortDateTime(row.task.dueDate!)}'
                              : 'Reminder · ${AppFormatters.shortDateTime(row.task.reminderAt!)}',
                          style: TextStyle(
                            color: isOverdue ? t.expense : t.textSecondary,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          onSelectTask(row.task);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
