import 'package:drift/drift.dart';

/// Supported item types stored in the Personal Vault.
enum VaultItemType {
  pdf,
  image,
  video,
  document,
  note,
  other,
}

/// Custom folders for organizing Personal Vault items.
class VaultFolders extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get iconName => text().withDefault(const Constant('folder'))();
  IntColumn get colorValue => integer().withDefault(const Constant(0xFF5C6BC0))();
  IntColumn get parentId => integer().nullable().references(
        VaultFolders,
        #id,
        onDelete: KeyAction.setNull,
      )();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Metadata for files and personal notes in the Personal Vault.
/// Actual file bytes live in Android app-private storage, never in SQLite blobs.
class VaultItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 160)();
  TextColumn get originalFileName => text().withLength(min: 1, max: 255)();
  TextColumn get relativePath => text()();
  TextColumn get itemType => textEnum<VaultItemType>()();
  TextColumn get mimeType => text().withDefault(const Constant('application/octet-stream'))();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  IntColumn get folderId => integer().nullable().references(
        VaultFolders,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get category => text().withDefault(const Constant('General'))();
  BoolColumn get isFavourite => boolean().withDefault(const Constant(false))();
  BoolColumn get isEncrypted => boolean().withDefault(const Constant(true))();
  TextColumn get noteContent => text().nullable()();
  TextColumn get checksum => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
