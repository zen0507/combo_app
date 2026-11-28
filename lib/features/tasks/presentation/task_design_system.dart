import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/utils/formatters.dart';

/// Design tokens matching the purple Task Management reference UI.
class TaskDesignColors {
  TaskDesignColors._();

  static const Color primary = Color(0xFF5F33E1);
  static const Color primaryLight = Color(0xFF8764FF);
  static const Color primarySoft = Color(0xFFEDE8FF);
  static const Color surfaceBg = Color(0xFFF8F6FF);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF24252C);
  static const Color textSecondary = Color(0xFF6E6A7C);
  static const Color borderLight = Color(0xFFE9E4F8);

  static const Color inProgressBg = Color(0xFFFFE9E1);
  static const Color inProgressText = Color(0xFFFF7D53);

  static const Color todoBg = Color(0xFFEDE8FF);
  static const Color todoText = Color(0xFF5F33E1);

  static const Color doneBg = Color(0xFFE6F6EE);
  static const Color doneText = Color(0xFF1F9D61);

  static const Color overdueBg = Color(0xFFFFE5E9);
  static const Color overdueText = Color(0xFFE11D48);
}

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

/// Curated color options for Projects / Task Groups.
const List<int> taskProjectColorOptions = [
  0xFFF43F5E, // Rose Pink
  0xFF5F33E1, // Royal Purple
  0xFFF97316, // Warm Orange
  0xFF0EA5E9, // Sky Blue
  0xFF10B981, // Emerald
  0xFF8B5CF6, // Soft Violet
  0xFFEAB308, // Amber
  0xFFEC4899, // Magenta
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

Color taskPastelTint(Color accent) {
  return Color.alphaBlend(
    accent.withValues(alpha: 0.14),
    Colors.white,
  );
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

Color taskPriorityColor(TaskPriority priority) {
  return switch (priority) {
    TaskPriority.low => const Color(0xFF64748B),
    TaskPriority.medium => TaskDesignColors.primary,
    TaskPriority.high => const Color(0xFFF97316),
    TaskPriority.urgent => const Color(0xFFE11D48),
  };
}

/// Soft pastel aura backdrop matching the reference lavender UI.
class TaskLavenderBackdrop extends StatelessWidget {
  const TaskLavenderBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return Container(
        color: const Color(0xFF13111C),
        child: child,
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: TaskDesignColors.surfaceBg,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF9F7FF),
            Color(0xFFF4F7FE),
            Color(0xFFFFFBF4),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Circular completion ring widget used in both the Progress Banner and Project cards.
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
    final (bg, fg) = switch (status) {
      TaskStatus.todo => (TaskDesignColors.todoBg, TaskDesignColors.todoText),
      TaskStatus.inProgress => (
          TaskDesignColors.inProgressBg,
          TaskDesignColors.inProgressText,
        ),
      TaskStatus.completed => (
          TaskDesignColors.doneBg,
          TaskDesignColors.doneText,
        ),
    };

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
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

/// Square pastel icon container used on task cards and project groups.
class TaskGroupIconBadge extends StatelessWidget {
  const TaskGroupIconBadge({
    super.key,
    required this.color,
    required this.icon,
    this.size = 38,
    this.iconSize = 20,
    this.borderRadius = 11,
  });

  final Color color;
  final IconData icon;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: taskPastelTint(color),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: 'Reminders & Overdue Alerts',
      onPressed: onPressed,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            Icons.notifications_rounded,
            color: isDark ? Colors.white : TaskDesignColors.textPrimary,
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
                  color: TaskDesignColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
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
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reminders & Overdue Alerts',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (alerts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No overdue tasks or scheduled reminders right now.',
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: alerts.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final row = alerts[index];
                      final isOverdue = row.task.dueDate != null &&
                          row.task.dueDate!.isBefore(now);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: TaskGroupIconBadge(
                          color: isOverdue
                              ? TaskDesignColors.overdueText
                              : TaskDesignColors.primary,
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
                            color: isOverdue
                                ? TaskDesignColors.overdueText
                                : TaskDesignColors.textSecondary,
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
