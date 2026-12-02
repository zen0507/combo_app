import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/vault_dao.dart';
import '../../../core/database/tables/vault_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/combo_top_bar.dart';
import '../../settings/presentation/pin_lock_screen.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/vault_repository.dart';
import '../viewmodel/vault_viewmodel.dart';
import 'vault_preview_screen.dart';

enum _VaultTabFilter { all, images, notes, docs }

/// Personal Vault screen matching the reference design:
/// - Local storage summary card (`X used` + `N items` pill)
/// - Category pills (`All`, `Images`, `Notes`, `Docs`)
/// - Marked cards feed for images, notes, and attached docs
/// - Pinned bottom quick-note & attachment capture bar
class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  final TextEditingController _noteController = TextEditingController();
  _VaultTabFilter? _selectedTabOverride;
  ({String name, File file, int size})? _pendingFile;

  _VaultTabFilter _tabFromPref(String raw) => switch (raw) {
        'images' => _VaultTabFilter.images,
        'notes' => _VaultTabFilter.notes,
        'docs' => _VaultTabFilter.docs,
        _ => _VaultTabFilter.all,
      };

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = AppTheme.vaultPalette(brightness);
    final prefs = ref.watch(appPreferencesProvider);
    final isUnlocked = ref.watch(vaultUnlockedProvider);
    final filter = ref.watch(vaultFilterProvider);
    final foldersAsync = ref.watch(vaultFoldersProvider);
    final itemsAsync = ref.watch(vaultItemsProvider);
    final statsAsync = ref.watch(vaultStatsProvider);

    final needsUnlock = prefs.vaultLockEnabled && !isUnlocked;

    final stats = statsAsync.value ??
        const VaultStats(totalItems: 0, totalBytes: 0, favouriteCount: 0);
    final activeTab = _selectedTabOverride ?? _tabFromPref(prefs.defaultVaultView);
    final allItems = itemsAsync.value ?? [];
    final visibleItems = allItems.where((item) {
      return switch (activeTab) {
        _VaultTabFilter.all => true,
        _VaultTabFilter.images => item.itemType == VaultItemType.image,
        _VaultTabFilter.notes => item.itemType == VaultItemType.note,
        _VaultTabFilter.docs =>
          item.itemType == VaultItemType.pdf ||
              item.itemType == VaultItemType.document ||
              item.itemType == VaultItemType.video ||
              item.itemType == VaultItemType.other,
      };
    }).toList();

    return Scaffold(
      backgroundColor: palette.surface,
      appBar: ComboTopBar(
        title: 'Vault',
        palette: palette,
      ),
      body: needsUnlock
          ? PinLockView(
              title: 'Personal Vault Locked',
              subtitle:
                  'Enter your PIN or use biometrics to access private files.',
              biometricEnabled: prefs.biometricEnabled,
              onUnlocked: () =>
                  ref.read(vaultUnlockedProvider.notifier).unlock(),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    children: [
                      // Local storage summary card
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: palette.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Local storage',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${AppFormatters.fileSize(stats.totalBytes)} used',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (prefs.vaultLockEnabled && isUnlocked) ...[
                                IconButton(
                                  tooltip: 'Lock Vault',
                                  constraints: const BoxConstraints.tightFor(
                                    width: 34,
                                    height: 34,
                                  ),
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    Icons.lock_outline,
                                    size: 19,
                                    color: palette.primary,
                                  ),
                                  onPressed: () {
                                    ref
                                        .read(vaultRepositoryProvider)
                                        .clearPreviewCache();
                                    ref
                                        .read(vaultUnlockedProvider.notifier)
                                        .lock();
                                  },
                                ),
                                const SizedBox(width: 6),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.container,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${stats.totalItems} ${stats.totalItems == 1 ? 'item' : 'items'}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: palette.onContainer,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: 'monospace',
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Category pills: All, Images, Notes, Docs (+ Folder selector)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _VaultCategoryPill(
                              label: 'All',
                              selected: activeTab == _VaultTabFilter.all,
                              palette: palette,
                              onTap: () => setState(
                                () =>
                                    _selectedTabOverride = _VaultTabFilter.all,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _VaultCategoryPill(
                              label: 'Images',
                              selected: activeTab == _VaultTabFilter.images,
                              palette: palette,
                              onTap: () => setState(
                                () => _selectedTabOverride =
                                    _VaultTabFilter.images,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _VaultCategoryPill(
                              label: 'Notes',
                              selected: activeTab == _VaultTabFilter.notes,
                              palette: palette,
                              onTap: () => setState(
                                () => _selectedTabOverride =
                                    _VaultTabFilter.notes,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _VaultCategoryPill(
                              label: 'Docs',
                              selected: activeTab == _VaultTabFilter.docs,
                              palette: palette,
                              onTap: () => setState(
                                () =>
                                    _selectedTabOverride = _VaultTabFilter.docs,
                              ),
                            ),
                            if ((foldersAsync.value ?? []).isNotEmpty) ...[
                              const SizedBox(width: 8),
                              ActionChip(
                                avatar: Icon(
                                  Icons.folder_outlined,
                                  size: 16,
                                  color: palette.primary,
                                ),
                                label: Text(
                                  filter.folderId == null
                                      ? 'Folders'
                                      : (foldersAsync.value!
                                              .where((f) =>
                                                  f.id == filter.folderId)
                                              .firstOrNull
                                              ?.name ??
                                          'Folder'),
                                ),
                                onPressed: () => _showFolderFilterDialog(
                                  foldersAsync.value ?? [],
                                  filter.folderId,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Vault items feed
                      if (itemsAsync.isLoading)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (visibleItems.isEmpty)
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: palette.outlineVariant),
                          ),
                          child: EmptyStateView(
                            icon: Icons.folder_off_outlined,
                            title: 'Your Vault is Empty',
                            message:
                                'Type a note below or tap the paperclip to import PDFs, photos, videos, or documents securely on your device.',
                            actionLabel: 'Import Files',
                            onAction: _showAttachOptionsSheet,
                          ),
                        )
                      else
                        for (final item in visibleItems) ...[
                          _VaultFeedCard(
                            item: item,
                            palette: palette,
                            onTap: () => _openPreview(item),
                            onToggleFav: () => _toggleFavourite(item),
                            onMenuAction: (action) =>
                                _handleItemAction(item, action),
                          ),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),

                // Pinned bottom chat-like note & attachment capture bar
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  decoration: BoxDecoration(
                    color: palette.surface,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_pendingFile != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: palette.container,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.attach_file,
                                  size: 16, color: palette.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${_pendingFile!.name} · ${AppFormatters.fileSize(_pendingFile!.size)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: palette.onContainer,
                                        fontFamily: 'monospace',
                                      ),
                                ),
                              ),
                              InkWell(
                                onTap: () =>
                                    setState(() => _pendingFile = null),
                                child: Icon(
                                  Icons.close,
                                  size: 16,
                                  color: palette.onContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: palette.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('vault_quick_input'),
                                controller: _noteController,
                                onSubmitted: (_) => _submitQuickCapture(),
                                decoration: const InputDecoration(
                                  hintText: 'Type a note to mark in vault...',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding:
                                      EdgeInsets.symmetric(horizontal: 6),
                                ),
                              ),
                            ),
                            IconButton(
                              key: const Key('vault_attach_button'),
                              tooltip: 'Attach file or photo',
                              style: IconButton.styleFrom(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerLow,
                              ),
                              onPressed: _showAttachOptionsSheet,
                              icon: const Icon(Icons.attach_file, size: 20),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              key: const Key('vault_send_button'),
                              tooltip: 'Save and mark in vault',
                              style: IconButton.styleFrom(
                                backgroundColor: palette.primary,
                                foregroundColor: palette.onPrimary,
                              ),
                              onPressed: _submitQuickCapture,
                              icon: const Icon(Icons.arrow_upward, size: 19),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  void _openPreview(VaultItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VaultPreviewScreen(item: item),
      ),
    );
  }

  Future<void> _toggleFavourite(VaultItem item) async {
    await ref
        .read(vaultRepositoryProvider)
        .toggleFavourite(item.id, !item.isFavourite);
  }

  Future<void> _submitQuickCapture() async {
    final text = _noteController.text.trim();
    final pending = _pendingFile;
    if (text.isEmpty && pending == null) return;

    final repo = ref.read(vaultRepositoryProvider);
    final prefs = ref.read(appPreferencesProvider);
    final filter = ref.read(vaultFilterProvider);

    if (pending != null) {
      final id = await repo.importLocalFile(
        file: pending.file,
        displayName: text.isNotEmpty ? text : pending.name,
        folderId: filter.folderId,
        category: 'Marked',
        encrypt: prefs.encryptVaultFiles,
      );
      await repo.toggleFavourite(id, true);
    } else {
      final id = await repo.createNote(
        title: text.length > 60 ? '${text.substring(0, 60)}...' : text,
        content: text,
        folderId: filter.folderId,
        category: 'Notes',
        encrypt: prefs.encryptVaultFiles,
      );
      await repo.toggleFavourite(id, true);
    }

    _noteController.clear();
    if (mounted) setState(() => _pendingFile = null);
  }

  Future<void> _showAttachOptionsSheet() async {
    final prefs = ref.read(appPreferencesProvider);
    final filter = ref.read(vaultFilterProvider);
    final repo = ref.read(vaultRepositoryProvider);

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.upload_file),
                title: const Text('Import Files (PDF, Docs, Any)'),
                subtitle: const Text('Stored privately with AES-256 encryption'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final picked = await FilePicker.pickFiles(
                      dialogTitle: 'Select files for Personal Vault',
                    );
                    if (picked.isEmpty) return;
                    if (picked.length == 1 && picked.first.path != null) {
                      final file = File(picked.first.path!);
                      setState(() {
                        _pendingFile = (
                          name: picked.first.name,
                          file: file,
                          size: file.lengthSync(),
                        );
                      });
                    } else {
                      var count = 0;
                      for (final f in picked) {
                        if (f.path != null) {
                          await repo.importLocalFile(
                            file: File(f.path!),
                            displayName: f.name,
                            folderId: filter.folderId,
                            encrypt: prefs.encryptVaultFiles,
                          );
                        } else {
                          final bytes = await f.readAsBytes();
                          await repo.importBytes(
                            bytes: bytes,
                            originalFileName: f.name,
                            folderId: filter.folderId,
                            encrypt: prefs.encryptVaultFiles,
                          );
                        }
                        count++;
                      }
                      if (count > 0 && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Imported $count file(s)')),
                        );
                      }
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Import failed: $e')),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Import Photo from Gallery'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final picked = await ImagePicker()
                        .pickImage(source: ImageSource.gallery);
                    if (picked != null && mounted) {
                      final file = File(picked.path);
                      setState(() {
                        _pendingFile = (
                          name: picked.name,
                          file: file,
                          size: file.lengthSync(),
                        );
                      });
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Photo import failed: $e')),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Capture Photo with Camera'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final count = await repo.importMediaFromImagePicker(
                      source: ImageSource.camera,
                      isVideo: false,
                      folderId: filter.folderId,
                      encrypt: prefs.encryptVaultFiles,
                    );
                    if (count > 0 && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Photo captured to Vault')),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Camera capture failed: $e')),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam_outlined),
                title: const Text('Import Video from Gallery'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final count = await repo.importMediaFromImagePicker(
                      source: ImageSource.gallery,
                      isVideo: true,
                      folderId: filter.folderId,
                      encrypt: prefs.encryptVaultFiles,
                    );
                    if (count > 0 && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Video added to Vault')),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Video import failed: $e')),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: const Text('Create New Folder'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCreateFolderDialog();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFolderFilterDialog(
    List<VaultFolder> folders,
    int? currentFolderId,
  ) async {
    final chosen = await showDialog<int?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Filter by Folder'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('All Folders'),
          ),
          for (final f in folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f.id),
              child: Text(f.name),
            ),
        ],
      ),
    );
    if (chosen != null) {
      ref
          .read(vaultFilterProvider.notifier)
          .setFolder(chosen == -1 ? null : chosen);
    }
  }

  Future<void> _handleItemAction(VaultItem item, String action) async {
    switch (action) {
      case 'preview':
        _openPreview(item);
      case 'rename':
        await _showRenameDialog(item);
      case 'move':
        await _showMoveFolderDialog(item);
      case 'delete':
        final confirmed = await showConfirmDialog(
          context,
          title: 'Delete from Vault?',
          message:
              'Permanently remove "${item.title}" from your device vault?',
        );
        if (confirmed) {
          await ref.read(vaultRepositoryProvider).deleteItem(item);
        }
    }
  }

  Future<void> _showCreateFolderDialog() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _TextPromptDialog(
        title: 'Create Folder',
        label: 'Folder Name',
        hint: 'e.g. Tax Records',
        confirmLabel: 'Create',
      ),
    );
    if (name != null && name.isNotEmpty) {
      await ref.read(vaultRepositoryProvider).createFolder(name: name);
    }
  }

  Future<void> _showRenameDialog(VaultItem item) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: 'Rename Item',
        label: 'New Name',
        initialValue: item.title,
        confirmLabel: 'Rename',
      ),
    );
    if (newName != null && newName.isNotEmpty) {
      await ref.read(vaultRepositoryProvider).renameItem(item.id, newName);
    }
  }

  Future<void> _showMoveFolderDialog(VaultItem item) async {
    final folders = ref.read(vaultFoldersProvider).value ?? [];
    final selected = await showDialog<int?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Move to Folder'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('No Folder (Root)'),
          ),
          for (final folder in folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, folder.id),
              child: Text(folder.name),
            ),
        ],
      ),
    );
    if (selected != null) {
      await ref
          .read(vaultRepositoryProvider)
          .moveToFolder(item.id, selected == -1 ? null : selected);
    }
  }
}

class _VaultCategoryPill extends StatelessWidget {
  const _VaultCategoryPill({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ModulePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.surfaceLow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? palette.primary : palette.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? palette.onPrimary : palette.onContainer,
              ),
        ),
      ),
    );
  }
}

class _VaultFeedCard extends StatelessWidget {
  const _VaultFeedCard({
    required this.item,
    required this.palette,
    required this.onTap,
    required this.onToggleFav,
    required this.onMenuAction,
  });

  final VaultItem item;
  final ModulePalette palette;
  final VoidCallback onTap;
  final VoidCallback onToggleFav;
  final ValueChanged<String> onMenuAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final tagLabel = switch (item.itemType) {
      VaultItemType.image => 'Marked · Image',
      VaultItemType.note => 'Marked · Note',
      VaultItemType.pdf || VaultItemType.document => 'Marked · Docs',
      VaultItemType.video => 'Marked · Video',
      VaultItemType.other => 'Marked · File',
    };

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: onToggleFav,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.container,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                item.isFavourite
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                size: 14,
                                color: palette.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  tagLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: palette.onContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppFormatters.relativeDay(item.updatedAt),
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      onSelected: onMenuAction,
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'preview', child: Text('Open')),
                        PopupMenuItem(value: 'rename', child: Text('Rename')),
                        PopupMenuItem(
                            value: 'move', child: Text('Move to Folder')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (item.itemType == VaultItemType.image &&
                  item.relativePath.isNotEmpty) ...[
                _VaultCardImagePreview(item: item),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.originalFileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppFormatters.fileSize(item.sizeBytes),
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.itemType != VaultItemType.note) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceLow,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.itemType == VaultItemType.video
                              ? Icons.videocam_outlined
                              : Icons.description_outlined,
                          size: 16,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            item.originalFileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppFormatters.fileSize(item.sizeBytes),
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VaultCardImagePreview extends ConsumerStatefulWidget {
  const _VaultCardImagePreview({required this.item});
  final VaultItem item;

  @override
  ConsumerState<_VaultCardImagePreview> createState() =>
      _VaultCardImagePreviewState();
}

class _VaultCardImagePreviewState
    extends ConsumerState<_VaultCardImagePreview> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = ref.read(vaultRepositoryProvider).readFileBytes(widget.item);
  }

  @override
  void didUpdateWidget(covariant _VaultCardImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.item.updatedAt != widget.item.updatedAt) {
      _bytesFuture =
          ref.read(vaultRepositoryProvider).readFileBytes(widget.item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytesFuture,
      builder: (context, snap) {
        if (!snap.hasData) {
          return Container(
            height: 140,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(child: Icon(Icons.image_outlined)),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            snap.data!,
            height: 150,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        );
      },
    );
  }
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    this.hint,
    this.initialValue = '',
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String? hint;
  final String initialValue;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
