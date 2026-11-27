import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/vault_dao.dart';
import '../../../core/database/tables/vault_tables.dart';
import '../data/vault_repository.dart';

/// Filter state for browsing the Personal Vault.
class VaultFilterState {
  const VaultFilterState({
    this.folderId,
    this.itemType,
    this.category = 'All',
    this.favouritesOnly = false,
    this.searchQuery = '',
    this.isGridView = false,
  });

  final int? folderId;
  final VaultItemType? itemType;
  final String category;
  final bool favouritesOnly;
  final String searchQuery;
  final bool isGridView;

  VaultFilterState copyWith({
    int? Function()? folderId,
    VaultItemType? Function()? itemType,
    String? category,
    bool? favouritesOnly,
    String? searchQuery,
    bool? isGridView,
  }) {
    return VaultFilterState(
      folderId: folderId != null ? folderId() : this.folderId,
      itemType: itemType != null ? itemType() : this.itemType,
      category: category ?? this.category,
      favouritesOnly: favouritesOnly ?? this.favouritesOnly,
      searchQuery: searchQuery ?? this.searchQuery,
      isGridView: isGridView ?? this.isGridView,
    );
  }
}

class VaultFilterNotifier extends Notifier<VaultFilterState> {
  @override
  VaultFilterState build() => const VaultFilterState();

  void setFolder(int? folderId) =>
      state = state.copyWith(folderId: () => folderId);

  void setItemType(VaultItemType? itemType) =>
      state = state.copyWith(itemType: () => itemType);

  void setCategory(String category) =>
      state = state.copyWith(category: category);

  void toggleFavouritesOnly() =>
      state = state.copyWith(favouritesOnly: !state.favouritesOnly);

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void toggleGridView() =>
      state = state.copyWith(isGridView: !state.isGridView);

  void resetFilters() => state = const VaultFilterState();
}

final vaultFilterProvider =
    NotifierProvider<VaultFilterNotifier, VaultFilterState>(
  VaultFilterNotifier.new,
);

final vaultFoldersProvider = StreamProvider<List<VaultFolder>>((ref) {
  return ref.watch(vaultRepositoryProvider).watchFolders();
});

final vaultStatsProvider = StreamProvider<VaultStats>((ref) {
  return ref.watch(vaultRepositoryProvider).watchStats();
});

final vaultItemsProvider = StreamProvider<List<VaultItem>>((ref) {
  final filter = ref.watch(vaultFilterProvider);
  return ref.watch(vaultRepositoryProvider).watchItems(
        folderId: filter.folderId,
        itemType: filter.itemType,
        category: filter.category,
        favouritesOnly: filter.favouritesOnly,
        searchQuery: filter.searchQuery,
      );
});

/// Session unlock state for the Personal Vault (enforced when vault lock is enabled).
class VaultUnlockedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void unlock() => state = true;
  void lock() => state = false;
}

final vaultUnlockedProvider =
    NotifierProvider<VaultUnlockedNotifier, bool>(VaultUnlockedNotifier.new);
