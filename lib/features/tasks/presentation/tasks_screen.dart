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

/// Task Management screen matching Screenshot 2:
/// - Light Terracotta/Rose surface (#FFF8F6) & borders (#E7C8C3)
/// - Quick add pill bar (`Add a task or reminder...` + `+ Add`)
/// - Clean grouped sections: `Today` (`N left`), `Upcoming`, `Completed`
/// - Completed items rendered with strikethrough and #A83328 filled checkboxes
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final TextEditingController _quickAddController = TextEditingController();
  bool _showFilters = false;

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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Quick Add Task Pill Bar (matching Screenshot 2)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: palette.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('tasks_quick_input'),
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
                IconButton(
                  key: const Key('tasks_full_editor_btn'),
                  tooltip: 'Add with deadline, priority & reminder',
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.event_outlined,
                    size: 19,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () => showTaskEditorSheet(context),
                ),
                const SizedBox(width: 4),
                FilledButton.icon(
                  key: const Key('tasks_quick_add_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onPressed: _submitQuickTask,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Subtle Filters toggle bar
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: palette.primary,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => setState(() => _showFilters = !_showFilters),
              icon: Icon(
                _showFilters ? Icons.expand_less : Icons.tune,
                size: 16,
              ),
              label: Text(
                _showFilters
                    ? 'Hide filters'
                    : hasActiveFilters
                        ? 'Filters active'
                        : 'Filters & categories',
              ),
            ),
          ),

          if (_showFilters) ...[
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
            const SizedBox(height: 12),
          ],

          if (filtered.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: palette.outlineVariant),
              ),
              child: EmptyStateView(
                icon: Icons.task_alt_outlined,
                title: hasActiveFilters ? 'No Matching Tasks' : 'No Tasks Yet',
                message: hasActiveFilters
                    ? 'No tasks match your active priority or category filter.'
                    : 'Type a task above or tap the calendar icon to set deadlines, priorities, and local reminders.',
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
            // Today Section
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

            // Upcoming Section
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

            // Completed Section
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
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              InkWell(
                onTap: () => onEdit(rows[i].task),
                onLongPress: () => onDelete(rows[i].task),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Checkbox(
                        value: rows[i].task.isCompleted,
                        activeColor: palette.primary,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        onChanged: (_) => onToggle(rows[i].task),
                      ),
                      Expanded(
                        child: Text(
                          rows[i].task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: rows[i].task.isCompleted
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.onSurface,
                            decoration: rows[i].task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        rows[i].task.isCompleted
                            ? 'Done'
                            : rows[i].task.dueDate != null
                                ? AppFormatters.relativeDay(
                                    rows[i].task.dueDate!,
                                  )
                                : (rows[i].category?.name ?? ''),
                        style: textTheme.labelSmall?.copyWith(
                          color: !rows[i].task.isCompleted &&
                                  rows[i].task.dueDate != null &&
                                  rows[i]
                                      .task
                                      .dueDate!
                                      .isBefore(DateTime.now())
                              ? AppTheme.warning
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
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
