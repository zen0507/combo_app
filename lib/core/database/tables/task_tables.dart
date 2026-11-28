import 'package:drift/drift.dart';

/// Priority levels for tasks.
enum TaskPriority {
  low,
  medium,
  high,
  urgent,
}

/// Workflow status for tasks.
enum TaskStatus {
  todo,
  inProgress,
  completed,
}

/// Categories / Projects for organizing tasks.
class TaskCategories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get groupTag => text().withDefault(const Constant('General'))();
  TextColumn get description => text().nullable()();
  DateTimeColumn get startDate => dateTime().nullable()();
  DateTimeColumn get endDate => dateTime().nullable()();
  TextColumn get iconName => text().withDefault(const Constant('check_circle'))();
  IntColumn get colorValue => integer().withDefault(const Constant(0xFF5F33E1))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Main task entries with deadlines, priorities, reminders, status, and completion tracking.
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 160)();
  TextColumn get description => text().nullable()();
  IntColumn get categoryId => integer().nullable().references(
        TaskCategories,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get priority =>
      textEnum<TaskPriority>().withDefault(const Constant('medium'))();
  TextColumn get status =>
      textEnum<TaskStatus>().withDefault(const Constant('todo'))();
  DateTimeColumn get startDate => dateTime().nullable()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  DateTimeColumn get reminderAt => dateTime().nullable()();
  IntColumn get notificationId => integer().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Optional checklist subtasks belonging to a parent task.
class Subtasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get taskId => integer().references(
        Tasks,
        #id,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get title => text().withLength(min: 1, max: 160)();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}
