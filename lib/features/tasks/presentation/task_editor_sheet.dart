import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/task_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';

/// Opens modal bottom sheet to create or edit a task with deadline, priority,
/// category, local reminder, and subtasks.
Future<void> showTaskEditorSheet(
  BuildContext context, {
  Task? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _TaskEditorSheet(existing: existing),
  );
}

class _TaskEditorSheet extends ConsumerStatefulWidget {
  const _TaskEditorSheet({this.existing});

  final Task? existing;

  @override
  ConsumerState<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends ConsumerState<_TaskEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  final TextEditingController _subtaskInputController = TextEditingController();

  late TaskPriority _priority;
  int? _categoryId;
  DateTime? _dueDate;
  DateTime? _reminderAt;
  final List<String> _pendingSubtasks = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.existing?.title ?? '');
    _descController =
        TextEditingController(text: widget.existing?.description ?? '');
    _priority = widget.existing?.priority ?? TaskPriority.medium;
    _categoryId = widget.existing?.categoryId;
    _dueDate = widget.existing?.dueDate;
    _reminderAt = widget.existing?.reminderAt;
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
    final categories = ref.watch(taskCategoriesProvider).value ?? [];
    if (_categoryId != null && !categories.any((c) => c.id == _categoryId)) {
      _categoryId = null;
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.existing == null ? 'New Task' : 'Edit Task',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (widget.existing != null)
                  IconButton(
                    tooltip: 'Delete Task',
                    icon: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Delete Task?',
                        message:
                            'Delete "${widget.existing!.title}" and its subtasks?',
                      );
                      if (ok && context.mounted) {
                        await ref
                            .read(taskRepositoryProvider)
                            .deleteTask(widget.existing!);
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Task Title',
                        hintText: 'e.g. Renew passport or pay utility bill',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter a task title'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Priority selector
                    Text(
                      'Priority',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    SegmentedButton<TaskPriority>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                            value: TaskPriority.low, label: Text('Low')),
                        ButtonSegment(
                            value: TaskPriority.medium, label: Text('Medium')),
                        ButtonSegment(
                            value: TaskPriority.high, label: Text('High')),
                        ButtonSegment(
                            value: TaskPriority.urgent, label: Text('Urgent')),
                      ],
                      selected: {_priority},
                      onSelectionChanged: (set) =>
                          setState(() => _priority = set.first),
                    ),
                    const SizedBox(height: 12),

                    // Category selector + quick add
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int?>(
                            initialValue: _categoryId,
                            decoration:
                                const InputDecoration(labelText: 'Category'),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text('General'),
                              ),
                              for (final cat in categories)
                                DropdownMenuItem<int?>(
                                  value: cat.id,
                                  child: Text(cat.name),
                                ),
                            ],
                            onChanged: (v) => setState(() => _categoryId = v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Add Category',
                          onPressed: _addQuickCategory,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Deadline picker
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.event_outlined),
                      title: const Text('Deadline'),
                      subtitle: Text(
                        _dueDate == null
                            ? 'No deadline'
                            : AppFormatters.shortDateTime(_dueDate!),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_dueDate != null)
                            IconButton(
                              tooltip: 'Clear deadline',
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() => _dueDate = null),
                            ),
                          TextButton(
                            onPressed: () => _pickDateTime(
                              initial: _dueDate,
                              onPicked: (dt) => setState(() => _dueDate = dt),
                            ),
                            child: const Text('Set'),
                          ),
                        ],
                      ),
                    ),

                    // Local Reminder picker
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading:
                          const Icon(Icons.notifications_active_outlined),
                      title: const Text('Local Reminder'),
                      subtitle: Text(
                        _reminderAt == null
                            ? 'No reminder'
                            : AppFormatters.shortDateTime(_reminderAt!),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_reminderAt != null)
                            IconButton(
                              tooltip: 'Clear reminder',
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  setState(() => _reminderAt = null),
                            ),
                          TextButton(
                            onPressed: () => _pickDateTime(
                              initial: _reminderAt ?? _dueDate,
                              onPicked: (dt) =>
                                  setState(() => _reminderAt = dt),
                            ),
                            child: const Text('Set'),
                          ),
                        ],
                      ),
                    ),

                    if (widget.existing == null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _subtaskInputController,
                              decoration: const InputDecoration(
                                labelText: 'Add Subtask (optional)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'Add subtask',
                            onPressed: () {
                              final text = _subtaskInputController.text.trim();
                              if (text.isEmpty) return;
                              setState(() {
                                _pendingSubtasks.add(text);
                                _subtaskInputController.clear();
                              });
                            },
                            icon: const Icon(Icons.playlist_add),
                          ),
                        ],
                      ),
                      if (_pendingSubtasks.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (var i = 0; i < _pendingSubtasks.length; i++)
                              InputChip(
                                label: Text(_pendingSubtasks[i]),
                                onDeleted: () => setState(
                                    () => _pendingSubtasks.removeAt(i)),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                widget.existing == null ? 'Save Task' : 'Update Task',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateTime({
    DateTime? initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final base = initial ?? DateTime.now().add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (!mounted) return;

    final selectedTime = time ?? const TimeOfDay(hour: 9, minute: 0);
    onPicked(
      DateTime(
        date.year,
        date.month,
        date.day,
        selectedTime.hour,
        selectedTime.minute,
      ),
    );
  }

  Future<void> _addQuickCategory() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NewTaskCategoryDialog(),
    );
    if (name != null && name.isNotEmpty) {
      final id =
          await ref.read(taskRepositoryProvider).createCategory(name: name);
      if (mounted) setState(() => _categoryId = id);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final repo = ref.read(taskRepositoryProvider);
    final existing = widget.existing;
    if (existing == null) {
      await repo.createTask(
        title: _titleController.text.trim(),
        description: _descController.text,
        categoryId: _categoryId,
        priority: _priority,
        dueDate: _dueDate,
        reminderAt: _reminderAt,
        subtasks: _pendingSubtasks,
      );
    } else {
      await repo.updateTask(
        existing: existing,
        title: _titleController.text.trim(),
        description: _descController.text,
        categoryId: _categoryId,
        priority: _priority,
        dueDate: _dueDate,
        reminderAt: _reminderAt,
      );
    }

    if (mounted) Navigator.pop(context);
  }
}

class _NewTaskCategoryDialog extends StatefulWidget {
  const _NewTaskCategoryDialog();

  @override
  State<_NewTaskCategoryDialog> createState() => _NewTaskCategoryDialogState();
}

class _NewTaskCategoryDialogState extends State<_NewTaskCategoryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Task Category'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Category Name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Create'),
        ),
      ],
    );
  }
}
