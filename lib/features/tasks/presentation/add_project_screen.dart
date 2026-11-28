import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/task_repository.dart';
import '../viewmodel/task_viewmodel.dart';
import 'task_design_system.dart';

/// Opens the dedicated Add / Edit Project screen.
Future<int?> openAddProjectScreen(
  BuildContext context, {
  TaskCategory? existing,
}) {
  return Navigator.of(context).push<int?>(
    MaterialPageRoute(
      builder: (_) => AddProjectScreen(existing: existing),
    ),
  );
}

/// Dedicated Add / Edit Project screen matching the purple reference design.
class AddProjectScreen extends ConsumerStatefulWidget {
  const AddProjectScreen({super.key, this.existing});

  final TaskCategory? existing;

  @override
  ConsumerState<AddProjectScreen> createState() => _AddProjectScreenState();
}

class _AddProjectScreenState extends ConsumerState<AddProjectScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descController;

  late String _groupTag;
  late String _iconName;
  late int _colorValue;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _descController = TextEditingController(text: e?.description ?? '');
    _groupTag = e != null && taskProjectGroupTags.contains(e.groupTag)
        ? e.groupTag
        : 'Work';
    _iconName = e?.iconName ?? 'work_outline';
    _colorValue = e?.colorValue ?? taskProjectColorOptions[1];
    _startDate = e?.startDate ?? DateTime.now();
    _endDate = e?.endDate ?? DateTime.now().add(const Duration(days: 30));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final accentColor = Color(_colorValue);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allTasks = ref.watch(allTasksStreamProvider).value ?? [];
    final hasAlerts = allTasks.any(
      (r) => !r.task.isCompleted &&
          (r.task.reminderAt != null ||
              (r.task.dueDate != null &&
                  r.task.dueDate!.isBefore(DateTime.now()))),
    );

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF13111C) : TaskDesignColors.surfaceBg,
      body: TaskLavenderBackdrop(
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
                        color: isDark
                            ? Colors.white
                            : TaskDesignColors.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit Project' : 'Add Project',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white
                              : TaskDesignColors.textPrimary,
                        ),
                      ),
                    ),
                    if (isEditing && !(widget.existing!.isDefault))
                      IconButton(
                        tooltip: 'Delete Project',
                        onPressed: _deleteProject,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: TaskDesignColors.overdueText,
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

              // Form body
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                    children: [
                      // Task Group Card
                      _FormCardContainer(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _groupTag,
                          decoration: const InputDecoration(
                            labelText: 'Task Group',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                          items: [
                            for (final tag in taskProjectGroupTags)
                              DropdownMenuItem(
                                value: tag,
                                child: Row(
                                  children: [
                                    TaskGroupIconBadge(
                                      color: accentColor,
                                      icon: taskGroupIconData(_iconName),
                                      size: 28,
                                      iconSize: 16,
                                      borderRadius: 8,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        tag,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _groupTag = v);
                          },
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Project Name Card
                      _FormCardContainer(
                        child: TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Project Name',
                            hintText: 'e.g. App Redesign or Exam Prep',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Enter a project name'
                              : null,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Description Card
                      _FormCardContainer(
                        child: TextFormField(
                          controller: _descController,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                            hintText: 'Describe the goals for this project...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Start Date Card
                      _DateCardField(
                        label: 'Start Date',
                        dateText: _startDate == null
                            ? 'Select start date'
                            : AppFormatters.shortDate(_startDate!),
                        onTap: () => _pickDate(
                          initial: _startDate ?? DateTime.now(),
                          onPicked: (d) => setState(() => _startDate = d),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // End Date Card
                      _DateCardField(
                        label: 'End Date',
                        dateText: _endDate == null
                            ? 'Select end date'
                            : AppFormatters.shortDate(_endDate!),
                        onTap: () => _pickDate(
                          initial: _endDate ?? _startDate ?? DateTime.now(),
                          onPicked: (d) => setState(() => _endDate = d),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Project Icon & Accent Preview Card
                      _FormCardContainer(
                        child: Row(
                          children: [
                            TaskGroupIconBadge(
                              color: accentColor,
                              icon: taskGroupIconData(_iconName),
                              size: 46,
                              iconSize: 24,
                              borderRadius: 14,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Project Icon & Accent',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tap Change to customize icon & color',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.white70
                                          : TaskDesignColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: TaskDesignColors.primarySoft,
                                foregroundColor: TaskDesignColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _pickIconAndColor,
                              child: const Text(
                                'Change Icon',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom CTA Button
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: TaskDesignColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _saving ? null : _saveProject,
                    child: Text(
                      isEditing ? 'Save Project' : 'Add Project',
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

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) onPicked(picked);
  }

  Future<void> _pickIconAndColor() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Choose Project Icon',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final item in taskProjectIconOptions)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() => _iconName = item.name);
                              setSheetState(() {});
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _iconName == item.name
                                    ? TaskDesignColors.primarySoft
                                    : Theme.of(ctx)
                                        .colorScheme
                                        .surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _iconName == item.name
                                      ? TaskDesignColors.primary
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    item.icon,
                                    size: 18,
                                    color: Color(_colorValue),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    item.label,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Choose Accent Color',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final hex in taskProjectColorOptions)
                          GestureDetector(
                            onTap: () {
                              setState(() => _colorValue = hex);
                              setSheetState(() {});
                            },
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color(hex),
                                shape: BoxShape.circle,
                                border: _colorValue == hex
                                    ? Border.all(
                                        color: TaskDesignColors.textPrimary,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: _colorValue == hex
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 18,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: TaskDesignColors.primary,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _saveProject() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(taskRepositoryProvider);
      if (widget.existing == null) {
        final newId = await repo.createCategory(
          name: _nameController.text.trim(),
          groupTag: _groupTag,
          description: _descController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          colorValue: _colorValue,
          iconName: _iconName,
        );
        if (mounted) Navigator.pop(context, newId);
      } else {
        await repo.updateCategory(
          id: widget.existing!.id,
          name: _nameController.text.trim(),
          groupTag: _groupTag,
          description: _descController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          colorValue: _colorValue,
          iconName: _iconName,
        );
        if (mounted) Navigator.pop(context, widget.existing!.id);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteProject() async {
    final existing = widget.existing;
    if (existing == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Project?',
      message:
          'Delete "${existing.name}"? Existing tasks will remain ungrouped.',
    );
    if (!ok) return;
    await ref.read(taskRepositoryProvider).deleteCategory(existing.id);
    if (mounted) Navigator.pop(context);
  }
}

class _FormCardContainer extends StatelessWidget {
  const _FormCardContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D192B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF5F33E1).withValues(alpha: 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );
  }
}

class _DateCardField extends StatelessWidget {
  const _DateCardField({
    required this.label,
    required this.dateText,
    required this.onTap,
  });

  final String label;
  final String dateText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: _FormCardContainer(
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: TaskDesignColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: TaskDesignColors.primary,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark
                          ? Colors.white60
                          : TaskDesignColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateText,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color:
                          isDark ? Colors.white : TaskDesignColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_drop_down_rounded,
              color: isDark ? Colors.white60 : TaskDesignColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
