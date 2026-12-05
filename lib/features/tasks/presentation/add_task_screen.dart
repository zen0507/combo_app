import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'add_project_screen.dart';
import 'task_design_system.dart';

/// Opens the dedicated Add / Edit Task screen.
Future<void> openAddTaskScreen(
  BuildContext context, {
  Task? existing,
  int? initialCategoryId,
  DateTime? initialDueDate,
  TaskStatus initialStatus = TaskStatus.todo,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => AddTaskScreen(
        existing: existing,
        initialCategoryId: initialCategoryId,
        initialDueDate: initialDueDate,
        initialStatus: initialStatus,
      ),
    ),
  );
}

/// Dedicated Add / Edit Task screen styled with Charcoal + Champagne tokens.
class AddTaskScreen extends ConsumerStatefulWidget {
  const AddTaskScreen({
    super.key,
    this.existing,
    this.initialCategoryId,
    this.initialDueDate,
    this.initialStatus = TaskStatus.todo,
  });

  final Task? existing;
  final int? initialCategoryId;
  final DateTime? initialDueDate;
  final TaskStatus initialStatus;

  @override
  ConsumerState<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends ConsumerState<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  final TextEditingController _subtaskInputController = TextEditingController();

  late TaskPriority _priority;
  late TaskStatus _status;
  int? _categoryId;
  DateTime? _startDate;
  DateTime? _dueDate;
  DateTime? _reminderAt;
  final List<String> _pendingSubtasks = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _descController = TextEditingController(text: e?.description ?? '');
    _priority =
        e?.priority ?? ref.read(appPreferencesProvider).taskDefaultPriority;
    _status = e?.status ?? widget.initialStatus;
    _categoryId = e?.categoryId ?? widget.initialCategoryId;
    _startDate = e?.startDate ?? (e == null ? DateTime.now() : null);
    _dueDate = e?.dueDate ??
        (e == null ? (widget.initialDueDate ?? DateTime.now()) : null);
    _reminderAt = e?.reminderAt;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _subtaskInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isEditing = widget.existing != null;
    final categories = ref.watch(taskCategoriesProvider).value ?? [];
    if (_categoryId != null && !categories.any((c) => c.id == _categoryId)) {
      _categoryId = null;
    }

    final selectedCat = _categoryId == null
        ? null
        : categories.where((c) => c.id == _categoryId).firstOrNull;
    final catColor = taskCategoryAccentColor(selectedCat, t);

    final allTasks = ref.watch(allTasksStreamProvider).value ?? [];
    final hasAlerts = allTasks.any(
      (r) =>
          !r.task.isCompleted &&
          (r.task.reminderAt != null ||
              (r.task.dueDate != null &&
                  r.task.dueDate!.isBefore(DateTime.now()))),
    );

    final subtasksAsync = widget.existing != null
        ? ref.watch(taskSubtasksProvider(widget.existing!.id))
        : null;

    return Scaffold(
      backgroundColor: t.background,
      body: TaskWorkspaceBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: t.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit Task' : 'Add Task',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    if (isEditing)
                      IconButton(
                        tooltip: 'Delete Task',
                        onPressed: _deleteTask,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: t.expense,
                        ),
                      )
                    else
                      TaskNotificationButton(
                        hasAlerts: hasAlerts,
                        onPressed: () => showTaskAlertsSheet(
                          context,
                          allTasks,
                          onSelectTask: (_) {},
                        ),
                      ),
                  ],
                ),
              ),

              // Form fields
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      10,
                      AppSpacing.lg,
                      20,
                    ),
                    children: [
                      _TaskFormCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int?>(
                                isExpanded: true,
                                initialValue: _categoryId,
                                decoration: const InputDecoration(
                                  labelText: 'Project / Task Group',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                items: [
                                  DropdownMenuItem<int?>(
                                    value: null,
                                    child: Row(
                                      children: [
                                        TaskGroupIconBadge(
                                          color: catColor,
                                          icon: Icons.layers_outlined,
                                          size: 26,
                                          iconSize: 15,
                                          borderRadius: 7,
                                        ),
                                        const SizedBox(width: 8),
                                        const Expanded(
                                          child: Text(
                                            'General',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  for (final cat in categories)
                                    DropdownMenuItem<int?>(
                                      value: cat.id,
                                      child: Row(
                                        children: [
                                          TaskGroupIconBadge(
                                            color: taskCategoryAccentColor(
                                              cat,
                                              t,
                                            ),
                                            icon: taskGroupIconData(
                                              cat.iconName,
                                            ),
                                            size: 26,
                                            iconSize: 15,
                                            borderRadius: 7,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              cat.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                                onChanged: (v) =>
                                    setState(() => _categoryId = v),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'New Project',
                              style: IconButton.styleFrom(
                                backgroundColor: t.selected,
                                foregroundColor: t.textPrimary,
                              ),
                              onPressed: () async {
                                final newProjectId =
                                    await openAddProjectScreen(context);
                                if (newProjectId != null && mounted) {
                                  setState(() => _categoryId = newProjectId);
                                }
                              },
                              icon: const Icon(Icons.add_rounded, size: 20),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      _TaskFormCard(
                        child: TextFormField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Task Title',
                            hintText: 'e.g. Create wireframe or Grocery run',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Enter a task title'
                              : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      _TaskFormCard(
                        child: TextFormField(
                          controller: _descController,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                            hintText: 'Add helpful notes or context...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      Row(
                        children: [
                          Expanded(
                            child: _CompactDateCard(
                              label: 'Start Date',
                              value: _startDate == null
                                  ? 'Not set'
                                  : AppFormatters.shortDate(_startDate!),
                              onTap: () => _pickDateTime(
                                initial: _startDate ?? DateTime.now(),
                                onPicked: (dt) =>
                                    setState(() => _startDate = dt),
                              ),
                              onClear: _startDate == null
                                  ? null
                                  : () => setState(() => _startDate = null),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CompactDateCard(
                              label: 'Deadline',
                              value: _dueDate == null
                                  ? 'No deadline'
                                  : AppFormatters.shortDateTime(_dueDate!),
                              onTap: () => _pickDateTime(
                                initial: _dueDate ?? DateTime.now(),
                                onPicked: (dt) => setState(() => _dueDate = dt),
                              ),
                              onClear: _dueDate == null
                                  ? null
                                  : () => setState(() => _dueDate = null),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      _TaskFormCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Task Status',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: t.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                for (final status in TaskStatus.values)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      child: _SelectablePill(
                                        label: taskStatusLabel(status),
                                        selected: _status == status,
                                        onTap: () =>
                                            setState(() => _status = status),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      _TaskFormCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Priority',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: t.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                for (final priority in TaskPriority.values)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      child: _SelectablePill(
                                        label: taskPriorityLabel(priority),
                                        selected: _priority == priority,
                                        activeColor:
                                            taskPriorityColor(priority, t),
                                        onTap: () => setState(
                                          () => _priority = priority,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      _TaskFormCard(
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: t.selected,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.small),
                              ),
                              child: Icon(
                                Icons.notifications_active_outlined,
                                color: t.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Local Reminder',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _reminderAt == null
                                        ? 'No reminder scheduled'
                                        : AppFormatters.shortDateTime(
                                            _reminderAt!,
                                          ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: t.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_reminderAt != null)
                              IconButton(
                                tooltip: 'Clear reminder',
                                onPressed: () =>
                                    setState(() => _reminderAt = null),
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: t.selected,
                                foregroundColor: t.textPrimary,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.small),
                                ),
                              ),
                              onPressed: () => _pickDateTime(
                                initial:
                                    _reminderAt ?? _dueDate ?? DateTime.now(),
                                onPicked: (dt) =>
                                    setState(() => _reminderAt = dt),
                              ),
                              child: Text(_reminderAt == null ? 'Set' : 'Edit'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      _TaskFormCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Subtasks',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: t.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _subtaskInputController,
                                    onSubmitted: (_) => _addSubtask(),
                                    decoration: const InputDecoration(
                                      hintText: 'Add a checklist step...',
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Add subtask',
                                  style: IconButton.styleFrom(
                                    backgroundColor: t.selected,
                                    foregroundColor: t.textPrimary,
                                  ),
                                  onPressed: _addSubtask,
                                  icon: const Icon(
                                    Icons.playlist_add_rounded,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            if (widget.existing == null &&
                                _pendingSubtasks.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (var i = 0;
                                      i < _pendingSubtasks.length;
                                      i++)
                                    InputChip(
                                      label: Text(_pendingSubtasks[i]),
                                      onDeleted: () => setState(
                                        () => _pendingSubtasks.removeAt(i),
                                      ),
                                    ),
                                ],
                              ),
                            ] else if (subtasksAsync != null &&
                                (subtasksAsync.value?.isNotEmpty ?? false)) ...[
                              const SizedBox(height: 6),
                              for (final sub in subtasksAsync.value!)
                                Row(
                                  children: [
                                    Checkbox(
                                      value: sub.isCompleted,
                                      visualDensity: VisualDensity.compact,
                                      onChanged: (v) => ref
                                          .read(taskRepositoryProvider)
                                          .toggleSubtask(sub.id, v ?? false),
                                    ),
                                    Expanded(
                                      child: Text(
                                        sub.title,
                                        style: TextStyle(
                                          decoration: sub.isCompleted
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                      ),
                                      onPressed: () => ref
                                          .read(taskRepositoryProvider)
                                          .deleteSubtask(sub.id),
                                    ),
                                  ],
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  8,
                  AppSpacing.lg,
                  18,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                      ),
                    ),
                    onPressed: _saving ? null : _saveTask,
                    child: Text(
                      isEditing ? 'Update Task' : 'Save Task',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addSubtask() async {
    final text = _subtaskInputController.text.trim();
    if (text.isEmpty) return;
    if (widget.existing == null) {
      setState(() {
        _pendingSubtasks.add(text);
        _subtaskInputController.clear();
      });
    } else {
      await ref
          .read(taskRepositoryProvider)
          .addSubtask(widget.existing!.id, text);
      _subtaskInputController.clear();
    }
  }

  Future<void> _pickDateTime({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    final selected = time == null
        ? DateTime(date.year, date.month, date.day, 9, 0)
        : DateTime(date.year, date.month, date.day, time.hour, time.minute);
    onPicked(selected);
  }

  Future<void> _saveTask() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(taskRepositoryProvider);
      if (widget.existing == null) {
        await repo.createTask(
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          categoryId: _categoryId,
          priority: _priority,
          status: _status,
          startDate: _startDate,
          dueDate: _dueDate,
          reminderAt: _reminderAt,
          subtasks: _pendingSubtasks,
        );
      } else {
        await repo.updateTask(
          existing: widget.existing!,
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          categoryId: _categoryId,
          priority: _priority,
          status: _status,
          startDate: _startDate,
          dueDate: _dueDate,
          reminderAt: _reminderAt,
        );
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteTask() async {
    final existing = widget.existing;
    if (existing == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Task?',
      message: 'Delete "${existing.title}" and its subtasks?',
    );
    if (!ok) return;
    await ref.read(taskRepositoryProvider).deleteTask(existing);
    if (mounted) Navigator.pop(context);
  }
}

class _TaskFormCard extends StatelessWidget {
  const _TaskFormCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: t.border),
      ),
      child: child,
    );
  }
}

class _CompactDateCard extends StatelessWidget {
  const _CompactDateCard({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: onTap,
      child: _TaskFormCard(
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              color: t.primary,
              size: 17,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: t.textSecondary,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(
                  Icons.close_rounded,
                  size: 15,
                  color: t.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectablePill extends StatelessWidget {
  const _SelectablePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.activeColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tint = activeColor ?? t.accent;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.small),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? tint.withValues(alpha: t.isDark ? 0.24 : 0.16)
              : t.surfaceSecondary,
          borderRadius: BorderRadius.circular(AppRadius.small),
          border: Border.all(
            color: selected ? tint : t.border,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? (activeColor ?? t.textPrimary) : t.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
