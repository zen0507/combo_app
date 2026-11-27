import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/vault_tables.dart';

part 'vault_dao.g.dart';

/// Aggregated Personal Vault metrics.
class VaultStats {
  const VaultStats({
    required this.totalItems,
    required this.totalBytes,
    required this.favouriteCount,
  });

  final int totalItems;
  final int totalBytes;
  final int favouriteCount;
}

@DriftAccessor(tables: [VaultFolders, VaultItems])
class VaultDao extends DatabaseAccessor<AppDatabase> with _$VaultDaoMixin {
  VaultDao(super.db);

  Stream<List<VaultFolder>> watchAllFolders() {
    return (select(vaultFolders)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<VaultFolder>> getAllFolders() {
    return (select(vaultFolders)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<int> createFolder(VaultFoldersCompanion entry) {
    return into(vaultFolders).insert(entry);
  }

  Future<int> renameFolder(int id, String newName) {
    return (update(vaultFolders)..where((t) => t.id.equals(id))).write(
      VaultFoldersCompanion(name: Value(newName)),
    );
  }

  Future<int> deleteFolder(int id) {
    return (delete(vaultFolders)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<VaultItem>> watchItems({
    int? folderId,
    VaultItemType? itemType,
    String? category,
    bool favouritesOnly = false,
    String searchQuery = '',
  }) {
    final query = select(vaultItems);

    query.where((t) {
      Expression<bool> predicate = const Constant(true);

      if (folderId != null) {
        predicate = predicate & t.folderId.equals(folderId);
      }
      if (itemType != null) {
        predicate = predicate & t.itemType.equalsValue(itemType);
      }
      if (category != null && category.isNotEmpty && category != 'All') {
        predicate = predicate & t.category.equals(category);
      }
      if (favouritesOnly) {
        predicate = predicate & t.isFavourite.equals(true);
      }
      final trimmed = searchQuery.trim();
      if (trimmed.isNotEmpty) {
        final pattern = '%$trimmed%';
        predicate = predicate &
            (t.title.like(pattern) |
                t.originalFileName.like(pattern) |
                t.category.like(pattern));
      }
      return predicate;
    });

    query.orderBy([
      (t) => OrderingTerm.desc(t.isFavourite),
      (t) => OrderingTerm.desc(t.updatedAt),
    ]);

    return query.watch();
  }

  Future<List<VaultItem>> getAllItems() {
    return (select(vaultItems)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  Future<VaultItem?> getItemById(int id) {
    return (select(vaultItems)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<int> insertItem(VaultItemsCompanion entry) {
    return into(vaultItems).insert(entry);
  }

  Future<int> renameItem(int id, String newTitle) {
    return (update(vaultItems)..where((t) => t.id.equals(id))).write(
      VaultItemsCompanion(
        title: Value(newTitle),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> updateItem(int id, VaultItemsCompanion entry) {
    return (update(vaultItems)..where((t) => t.id.equals(id))).write(
      entry.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  Future<int> toggleFavourite(int id, bool isFavourite) {
    return (update(vaultItems)..where((t) => t.id.equals(id))).write(
      VaultItemsCompanion(
        isFavourite: Value(isFavourite),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> moveItemToFolder(int id, int? folderId) {
    return (update(vaultItems)..where((t) => t.id.equals(id))).write(
      VaultItemsCompanion(
        folderId: Value(folderId),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> deleteItem(int id) {
    return (delete(vaultItems)..where((t) => t.id.equals(id))).go();
  }

  Stream<VaultStats> watchVaultStats() {
    return select(vaultItems).watch().map((items) {
      var bytes = 0;
      var favs = 0;
      for (final item in items) {
        bytes += item.sizeBytes;
        if (item.isFavourite) favs++;
      }
      return VaultStats(
        totalItems: items.length,
        totalBytes: bytes,
        favouriteCount: favs,
      );
    });
  }
}
