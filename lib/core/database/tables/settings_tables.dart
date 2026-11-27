import 'package:drift/drift.dart';

/// Non-secret user preferences and application settings stored locally in SQLite.
/// Sensitive secrets (PIN hash, encryption keys) live in FlutterSecureStorage.
class AppSettings extends Table {
  TextColumn get key => text().withLength(min: 1, max: 100)();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {key};
}
