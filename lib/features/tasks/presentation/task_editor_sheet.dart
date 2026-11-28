import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import 'add_task_screen.dart';

/// Opens the dedicated Add / Edit Task screen.
Future<void> showTaskEditorSheet(
  BuildContext context, {
  Task? existing,
  int? initialCategoryId,
  DateTime? initialDueDate,
}) {
  return openAddTaskScreen(
    context,
    existing: existing,
    initialCategoryId: initialCategoryId,
    initialDueDate: initialDueDate,
  );
}
