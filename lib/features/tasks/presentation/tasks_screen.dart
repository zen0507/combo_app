import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'task_editor_sheet.dart';

/// Task Management screen for creating, prioritizing, categorizing,
/// tracking completion, managing subtasks, and viewing upcoming deadlines.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(taskFilterProvider);
    final statsAsync = ref.watch(taskStatsProvider);
    final categoriesAsync = ref.watch(taskCategoriesProvider);
    final upcomingAsync = ref.watch(taskUpcomingDeadlinesProvider);
    final tasksAsync = ref.watch(tasksListProvider);

    final stats = statsAsync.value ??
        const TaskStats(pendingCount: 0, completedCount: 0, overdueCount: 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Management'),
        actions: [
          IconButton(
            tooltip: 'Manage Categories',
            icon: const Icon(Icons.label_outline),
            onPressed: _showManageCategoriesDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
        children: [
          // Summary Banner
          Row(
            children: [
              Expanded(
                child: _TaskMetricCard(
                  label: 'Pending',
                  value: stats.pendingCount.toString(),
                  color: AppTheme.taskAccent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TaskMetricCard(
                  label: 'Completed',
                  value: stats.completedCount.toString(),
                  color: AppTheme.financeIncome,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TaskMetricCard(
                  label: 'Overdue',
                  value: stats.overdueCount.toString(),
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Upcoming Deadlines Strip
          upcomingAsync.when(
            data: (upcoming) {
              if (upcoming.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: 'Upcoming Deadlines'),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: upcoming.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final t = upcoming[index];
                        final isOverdue = t.dueDate != null &&
                            t.dueDate!.isBefore(DateTime.now());
                        return SizedBox(
                          width: 210,
                          child: AppCard(
                            padding: const EdgeInsets.all(12),
                            onTap: () => showTaskEditorSheet(context, existing: t),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  t.dueDate != null
                                      ? AppFormatters.shortDateTime(t.dueDate!)
                                      : '',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: isOverdue
                                            ? Theme.of(context).colorScheme.error
                                            : AppTheme.taskAccent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),

          // Status Filter Tabs: Pending / Completed / All
          SegmentedButton<TaskStatusFilter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: TaskStatusFilter.pending,
                label: Text('Pending'),
              ),
              ButtonSegment(
                value: TaskStatusFilter.completed,
                label: Text('Completed'),
              ),
              ButtonSegment(
                value: TaskStatusFilter.all,
                label: Text('All'),
              ),
            ],
            selected: {filter.status},
            onSelectionChanged: (set) =>
                ref.read(taskFilterProvider.notifier).setStatus(set.first),
          ),
          const SizedBox(height: 12),

          SearchInputBar(
            controller: _searchController,
            hintText: 'Search tasks...',
            onChanged: (q) =>
                ref.read(taskFilterProvider.notifier).setSearchQuery(q),
          ),
          const SizedBox(height: 10),

          // Priority & Category Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final priority in TaskPriority.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_priorityLabel(priority)),
                      selected: filter.priority == priority,
                      onSelected: (_) => ref
                          .read(taskFilterProvider.notifier)
                          .setPriority(
                            filter.priority == priority ? null : priority,
                          ),
                    ),
                  ),
                ...?categoriesAsync.value?.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat.name),
                      selected: filter.categoryId == cat.id,
                      onSelected: (_) => ref
                          .read(taskFilterProvider.notifier)
                          .setCategoryId(
                            filter.categoryId == cat.id ? null : cat.id,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          tasksAsync.when(
            data: (rows) {
              if (rows.isEmpty) {
                return AppCard(
                  child: EmptyStateView(
                    icon: Icons.task_alt_outlined,
                    title: filter.status == TaskStatusFilter.completed
                        ? 'No Completed Tasks Yet'
                        : 'No Tasks Found',
                    message:
                        'Create tasks with deadlines, priorities, subtasks, and local reminders.',
                    actionLabel: 'New Task',
                    onAction: () => showTaskEditorSheet(context),
                  ),
                );
              }
              return Column(
                children: [
                  for (final row in rows) ...[
                    _TaskCard(
                      row: row,
                      onToggleComplete: () => ref
                          .read(taskRepositoryProvider)
                          .toggleTaskCompletion(row.task),
                      onEdit: () =>
                          showTaskEditorSheet(context, existing: row.task),
                      onDelete: () => _confirmDeleteTask(row.task),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Text('Error loading tasks: $err'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTaskEditorSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('New Task'),
      ),
    );
  }

  Future<void> _confirmDeleteTask(Task task) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Task?',
      message: 'Delete "${task.title}" and its subtasks?',
    );
    if (confirmed) {
      await ref.read(taskRepositoryProvider).deleteTask(task);
    }
  }

  Future<void> _showManageCategoriesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _ManageTaskCategoriesDialog(),
    );
  }

  String _priorityLabel(TaskPriority p) {
    return switch (p) {
      TaskPriority.low => 'Low',
      TaskPriority.medium => 'Medium',
      TaskPriority.high => 'High',
      TaskPriority.urgent => 'Urgent',
    };
  }
}

class _TaskMetricCard extends StatelessWidget {
  const _TaskMetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends ConsumerStatefulWidget {
  const _TaskCard({
    required this.row,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
  });

  final TaskWithCategory row;
  final VoidCallback onToggleComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  ConsumerState<_TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends ConsumerState<_TaskCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final task = widget.row.task;
    final category = widget.row.category;
    final subtasks = ref.watch(taskSubtasksProvider(task.id)).value ?? [];
    final isOverdue = !task.isCompleted &&
        task.dueDate != null &&
        task.dueDate!.isBefore(DateTime.now());

    final priorityColor = switch (task.priority) {
      TaskPriority.low => Colors.teal,
      TaskPriority.medium => Colors.blue,
      TaskPriority.high => Colors.orange,
      TaskPriority.urgent => Theme.of(context).colorScheme.error,
    };

    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      onTap: widget.onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.isCompleted,
                onChanged: (_) => widget.onToggleComplete(),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              decoration: task.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                      ),
                      if (task.description != null &&
                          task.description!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          task.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _BadgeChip(
                            label: task.priority.name.toUpperCase(),
                            color: priorityColor,
                          ),
                          if (category != null)
                            _BadgeChip(
                              label: category.name,
                              color: Color(category.colorValue),
                            ),
                          if (task.dueDate != null)
                            _BadgeChip(
                              icon: Icons.event,
                              label: AppFormatters.relativeDay(task.dueDate!),
                              color: isOverdue
                                  ? Theme.of(context).colorScheme.error
                                  : Theme.of(context).colorScheme.primary,
                            ),
                          if (task.reminderAt != null)
                            _BadgeChip(
                              icon: Icons.notifications_active_outlined,
                              label: 'Reminder',
                              color: Colors.deepPurple,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: 'Delete task',
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: widget.onDelete,
                  ),
                  if (subtasks.isNotEmpty || _expanded)
                    IconButton(
                      tooltip: 'Subtasks',
                      icon: Icon(
                        _expanded
                            ? Icons.expand_less
                            : Icons.checklist_rtl_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _expanded = !_expanded),
                    ),
                ],
              ),
            ],
          ),
          if (_expanded && subtasks.isNotEmpty) ...[
            const Divider(height: 12),
            for (final sub in subtasks)
              CheckboxListTile(
                dense: true,
                value: sub.isCompleted,
                title: Text(
                  sub.title,
                  style: TextStyle(
                    decoration:
                        sub.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                onChanged: (checked) => ref
                    .read(taskRepositoryProvider)
                    .toggleSubtask(sub.id, checked ?? false),
              ),
          ],
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ManageTaskCategoriesDialog extends ConsumerStatefulWidget {
  const _ManageTaskCategoriesDialog();

  @override
  ConsumerState<_ManageTaskCategoriesDialog> createState() =>
      _ManageTaskCategoriesDialogState();
}

class _ManageTaskCategoriesDialogState
    extends ConsumerState<_ManageTaskCategoriesDialog> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(taskCategoriesProvider).value ?? [];
    return AlertDialog(
      title: const Text('Task Categories'),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'New Category',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final name = _nameController.text.trim();
                      if (name.isEmpty) return;
                      await ref
                          .read(taskRepositoryProvider)
                          .createCategory(name: name);
                      _nameController.clear();
                    },
                    child: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final cat in categories)
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 8,
                    backgroundColor: Color(cat.colorValue),
                  ),
                  title: Text(cat.name),
                  trailing: cat.isDefault
                      ? const Text('Default')
                      : IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => ref
                              .read(taskRepositoryProvider)
                              .deleteCategory(cat.id),
                        ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
