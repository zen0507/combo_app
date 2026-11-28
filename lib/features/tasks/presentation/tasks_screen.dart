import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/combo_top_bar.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'task_editor_sheet.dart';

/// Task Management screen styled with the Terracotta Tasks theme and grouped
/// Today / Upcoming / Completed sections, priority/category chips, and subtasks.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final TextEditingController _quickAddController = TextEditingController();

  @override
  void dispose() {
    _quickAddController.dispose();
    super.dispose();
  }

  Future<void> _submitQuickTask() async {
    final title = _quickAddController.text.trim();
    if (title.isEmpty) return;
    await ref.read(taskRepositoryProvider).createTask(
          title: title,
          dueDate: DateTime.now(),
        );
    _quickAddController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = AppTheme.tasksPalette(brightness);
    final filter = ref.watch(taskFilterProvider);
    final categoriesAsync = ref.watch(taskCategoriesProvider);
    final allTasksAsync = ref.watch(taskDaoAllStreamProvider);

    final allRows = allTasksAsync.value ?? [];
    final q = filter.searchQuery.trim().toLowerCase();
    final filtered = allRows.where((row) {
      if (filter.categoryId != null && row.task.categoryId != filter.categoryId) {
        return false;
      }
      if (filter.priority != null && row.task.priority != filter.priority) {
        return false;
      }
      if (q.isNotEmpty &&
          !row.task.title.toLowerCase().contains(q) &&
          !(row.task.description?.toLowerCase().contains(q) ?? false)) {
        return false;
      }
      return true;
    }).toList();

    final hasActiveFilters = filter.categoryId != null ||
        filter.priority != null ||
        q.isNotEmpty;

    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final todayTasks = <TaskWithCategory>[];
    final upcomingTasks = <TaskWithCategory>[];
    final completedTasks = <TaskWithCategory>[];

    for (final row in filtered) {
      if (row.task.isCompleted) {
        completedTasks.add(row);
      } else if (row.task.dueDate == null ||
          !row.task.dueDate!.isAfter(todayEnd)) {
        todayTasks.add(row);
      } else {
        upcomingTasks.add(row);
      }
    }

    return Scaffold(
      backgroundColor: palette.surface,
      appBar: ComboTopBar(
        title: 'Tasks',
        palette: palette,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          // Quick Add Task Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quickAddController,
                    onSubmitted: (_) => _submitQuickTask(),
                    decoration: const InputDecoration(
                      hintText: 'Add a task or reminder...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                  ),
                  onPressed: _submitQuickTask,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Priority, Category & Manage Categories Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.label_outline, size: 16),
                  label: const Text('Categories'),
                  onPressed: _showManageCategoriesDialog,
                ),
                const SizedBox(width: 8),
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
          const SizedBox(height: 16),

          if (filtered.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: palette.outlineVariant),
              ),
              child: EmptyStateView(
                icon: Icons.task_alt_outlined,
                title: hasActiveFilters ? 'No Matching Tasks' : 'No Tasks Found',
                message: hasActiveFilters
                    ? 'No tasks match your active priority or category filter.'
                    : 'Add a quick task above or tap New Task to set deadlines, priorities, and local reminders.',
                actionLabel: hasActiveFilters ? 'Clear Filters' : 'New Task',
                onAction: () {
                  if (hasActiveFilters) {
                    ref.read(taskFilterProvider.notifier).setCategoryId(null);
                    ref.read(taskFilterProvider.notifier).setPriority(null);
                    ref.read(taskFilterProvider.notifier).setSearchQuery('');
                  } else {
                    showTaskEditorSheet(context);
                  }
                },
              ),
            )
          else ...[
            _TaskSectionHeader(
              title: 'Today',
              badgeText: '${todayTasks.length} left',
              palette: palette,
            ),
            const SizedBox(height: 8),
            if (todayTasks.isEmpty)
              _EmptyGroupCard(
                text: 'All caught up for today.',
                outlineColor: palette.outlineVariant,
              )
            else
              _GroupedTaskCard(
                rows: todayTasks,
                palette: palette,
                onToggle: (t) =>
                    ref.read(taskRepositoryProvider).toggleTaskCompletion(t),
                onEdit: (t) => showTaskEditorSheet(context, existing: t),
                onDelete: _confirmDeleteTask,
              ),
            const SizedBox(height: 20),

            _TaskSectionHeader(
              title: 'Upcoming',
              badgeText: upcomingTasks.isNotEmpty
                  ? '${upcomingTasks.length}'
                  : null,
              palette: palette,
            ),
            const SizedBox(height: 8),
            if (upcomingTasks.isEmpty)
              _EmptyGroupCard(
                text: 'No upcoming tasks scheduled.',
                outlineColor: palette.outlineVariant,
              )
            else
              _GroupedTaskCard(
                rows: upcomingTasks,
                palette: palette,
                onToggle: (t) =>
                    ref.read(taskRepositoryProvider).toggleTaskCompletion(t),
                onEdit: (t) => showTaskEditorSheet(context, existing: t),
                onDelete: _confirmDeleteTask,
              ),
            const SizedBox(height: 20),

            _TaskSectionHeader(
              title: 'Completed',
              badgeText: completedTasks.isNotEmpty
                  ? '${completedTasks.length}'
                  : null,
              palette: palette,
            ),
            const SizedBox(height: 8),
            if (completedTasks.isEmpty)
              _EmptyGroupCard(
                text: 'Completed tasks will appear here.',
                outlineColor: palette.outlineVariant,
              )
            else
              _GroupedTaskCard(
                rows: completedTasks,
                palette: palette,
                onToggle: (t) =>
                    ref.read(taskRepositoryProvider).toggleTaskCompletion(t),
                onEdit: (t) => showTaskEditorSheet(context, existing: t),
                onDelete: _confirmDeleteTask,
              ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'tasks_fab',
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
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

/// Unfiltered reactive stream so TasksScreen splits into Today, Upcoming, and Completed.
final taskDaoAllStreamProvider = StreamProvider<List<TaskWithCategory>>((ref) {
  return ref.watch(taskRepositoryProvider).watchTasks();
});

class _TaskSectionHeader extends StatelessWidget {
  const _TaskSectionHeader({
    required this.title,
    required this.palette,
    this.badgeText,
  });

  final String title;
  final ModulePalette palette;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        if (badgeText != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: palette.container,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badgeText!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.onContainer,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
      ],
    );
  }
}

class _EmptyGroupCard extends StatelessWidget {
  const _EmptyGroupCard({
    required this.text,
    required this.outlineColor,
  });

  final String text;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: outlineColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}

class _GroupedTaskCard extends StatelessWidget {
  const _GroupedTaskCard({
    required this.rows,
    required this.palette,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final List<TaskWithCategory> rows;
  final ModulePalette palette;
  final ValueChanged<Task> onToggle;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              _TaskRowTile(
                row: rows[i],
                palette: palette,
                onToggle: () => onToggle(rows[i].task),
                onEdit: () => onEdit(rows[i].task),
                onDelete: () => onDelete(rows[i].task),
              ),
              if (i < rows.length - 1)
                Divider(color: palette.outlineVariant, height: 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _TaskRowTile extends ConsumerStatefulWidget {
  const _TaskRowTile({
    required this.row,
    required this.palette,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final TaskWithCategory row;
  final ModulePalette palette;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  ConsumerState<_TaskRowTile> createState() => _TaskRowTileState();
}

class _TaskRowTileState extends ConsumerState<_TaskRowTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final task = widget.row.task;
    final category = widget.row.category;
    final subtasks = ref.watch(taskSubtasksProvider(task.id)).value ?? [];
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final priorityColor = switch (task.priority) {
      TaskPriority.low => Colors.teal,
      TaskPriority.medium => Colors.blue,
      TaskPriority.high => AppTheme.warning,
      TaskPriority.urgent => colorScheme.error,
    };

    return Column(
      children: [
        InkWell(
          onTap: widget.onEdit,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: task.isCompleted,
                  activeColor: widget.palette.primary,
                  visualDensity: VisualDensity.compact,
                  onChanged: (_) => widget.onToggle(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: task.isCompleted
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.onSurface,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _MiniBadge(
                              label: task.priority.name.toUpperCase(),
                              color: priorityColor,
                            ),
                            if (category != null)
                              _MiniBadge(
                                label: category.name,
                                color: Color(category.colorValue),
                              ),
                            if (task.reminderAt != null && !task.isCompleted)
                              _MiniBadge(
                                label:
                                    '🔔 ${AppFormatters.shortDate(task.reminderAt!)}',
                                color: widget.palette.primary,
                              ),
                            if (subtasks.isNotEmpty)
                              _MiniBadge(
                                label:
                                    '${subtasks.where((s) => s.isCompleted).length}/${subtasks.length} steps',
                                color: colorScheme.onSurfaceVariant,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      task.isCompleted
                          ? 'Done'
                          : task.dueDate != null
                              ? AppFormatters.relativeDay(task.dueDate!)
                              : '',
                      style: textTheme.labelSmall?.copyWith(
                        color: !task.isCompleted &&
                                task.dueDate != null &&
                                task.dueDate!.isBefore(DateTime.now())
                            ? AppTheme.warning
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (subtasks.isNotEmpty)
                          IconButton(
                            tooltip: 'Toggle subtasks',
                            constraints: const BoxConstraints.tightFor(
                              width: 30,
                              height: 30,
                            ),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              _expanded
                                  ? Icons.expand_less
                                  : Icons.checklist_rtl,
                              size: 17,
                            ),
                            onPressed: () =>
                                setState(() => _expanded = !_expanded),
                          ),
                        IconButton(
                          tooltip: 'Delete task',
                          constraints: const BoxConstraints.tightFor(
                            width: 30,
                            height: 30,
                          ),
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.delete_outline, size: 17),
                          onPressed: widget.onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_expanded && subtasks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 36, bottom: 6),
            child: Column(
              children: [
                for (final sub in subtasks)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    value: sub.isCompleted,
                    title: Text(
                      sub.title,
                      style: TextStyle(
                        fontSize: 13,
                        decoration:
                            sub.isCompleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    onChanged: (checked) => ref
                        .read(taskRepositoryProvider)
                        .toggleSubtask(sub.id, checked ?? false),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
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
