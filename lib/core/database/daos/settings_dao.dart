import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/settings_tables.dart';

part 'settings_dao.g.dart';

@DriftAccessor(tables: [AppSettings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Stream<String?> watchSetting(String key) {
    return (select(appSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(
        key: key,
        value: value,
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<Map<String, String>> getAllSettings() async {
    final rows = await select(appSettings).get();
    return {for (final row in rows) row.key: row.value};
  }

  Stream<Map<String, String>> watchAllSettings() {
    return select(appSettings).watch().map(
          (rows) => {for (final row in rows) row.key: row.value},
        );
  }

  Future<void> restoreSettings(Map<String, String> values) async {
    await transaction(() async {
      for (final entry in values.entries) {
        await setSetting(entry.key, entry.value);
      }
    });
  }
}
