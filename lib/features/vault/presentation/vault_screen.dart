import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/database/app_database.dart';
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

/// Personal Vault screen for storing, encrypting, organizing, searching,
/// and previewing private files and notes offline.
class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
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
                // Stats + Tools + Search
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    children: [
                      statsAsync.maybeWhen(
                        data: (stats) => Row(
                          children: [
                            Icon(
                              Icons.enhanced_encryption_outlined,
                              size: 16,
                              color: palette.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${stats.totalItems} items · ${AppFormatters.fileSize(stats.totalBytes)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            IconButton(
                              tooltip:
                                  filter.isGridView ? 'List View' : 'Grid View',
                              constraints: const BoxConstraints.tightFor(
                                width: 34,
                                height: 34,
                              ),
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                filter.isGridView
                                    ? Icons.view_list_outlined
                                    : Icons.grid_view_outlined,
                                size: 20,
                              ),
                              onPressed: () => ref
                                  .read(vaultFilterProvider.notifier)
                                  .toggleGridView(),
                            ),
                            IconButton(
                              tooltip: 'New Folder',
                              constraints: const BoxConstraints.tightFor(
                                width: 34,
                                height: 34,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.create_new_folder_outlined,
                                size: 20,
                              ),
                              onPressed: _showCreateFolderDialog,
                            ),
                            if (prefs.vaultLockEnabled && isUnlocked)
                              IconButton(
                                tooltip: 'Lock Vault',
                                constraints: const BoxConstraints.tightFor(
                                  width: 34,
                                  height: 34,
                                ),
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.lock_outline, size: 20),
                                onPressed: () {
                                  ref
                                      .read(vaultRepositoryProvider)
                                      .clearPreviewCache();
                                  ref
                                      .read(vaultUnlockedProvider.notifier)
                                      .lock();
                                },
                              ),
                          ],
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 8),
                      SearchInputBar(
                        controller: _searchController,
                        hintText: 'Search files, notes, or categories...',
                        onChanged: (q) => ref
                            .read(vaultFilterProvider.notifier)
                            .setSearchQuery(q),
                      ),
                    ],
                  ),
                ),

                // Folders strip (long-press folder to delete)
                foldersAsync.when(
                  data: (folders) {
                    return SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: const Text('All Folders'),
                              selected: filter.folderId == null,
                              onSelected: (_) => ref
                                  .read(vaultFilterProvider.notifier)
                                  .setFolder(null),
                            ),
                          ),
                          for (final folder in folders)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onLongPress: () => _confirmDeleteFolder(folder),
                                child: ChoiceChip(
                                  avatar: Icon(
                                    Icons.folder_outlined,
                                    size: 16,
                                    color: Color(folder.colorValue),
                                  ),
                                  label: Text(folder.name),
                                  selected: filter.folderId == folder.id,
                                  onSelected: (_) => ref
                                      .read(vaultFilterProvider.notifier)
                                      .setFolder(
                                        filter.folderId == folder.id
                                            ? null
                                            : folder.id,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                  loading: () => const SizedBox(height: 44),
                  error: (_, _) => const SizedBox.shrink(),
                ),

                // File type & Favourites filter chips
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    children: [
                      FilterChip(
                        avatar: Icon(
                          filter.favouritesOnly
                              ? Icons.star
                              : Icons.star_border,
                          size: 16,
                        ),
                        label: const Text('Favourites'),
                        selected: filter.favouritesOnly,
                        onSelected: (_) => ref
                            .read(vaultFilterProvider.notifier)
                            .toggleFavouritesOnly(),
                      ),
                      const SizedBox(width: 8),
                      for (final type in VaultItemType.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(_labelForType(type)),
                            selected: filter.itemType == type,
                            onSelected: (_) => ref
                                .read(vaultFilterProvider.notifier)
                                .setItemType(
                                  filter.itemType == type ? null : type,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Items list or grid
                Expanded(
                  child: itemsAsync.when(
                    data: (items) {
                      if (items.isEmpty) {
                        return EmptyStateView(
                          icon: Icons.folder_off_outlined,
                          title: 'Your Vault is Empty',
                          message:
                              'Import PDFs, photos, videos, documents, or create encrypted notes. Everything stays private on your device.',
                          actionLabel: 'Add to Vault',
                          onAction: _showAddOptionsSheet,
                        );
                      }

                      if (filter.isGridView) {
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.88,
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, index) => _VaultGridCard(
                            item: items[index],
                            onTap: () => _openPreview(items[index]),
                            onToggleFav: () => _toggleFavourite(items[index]),
                            onMenuAction: (action) =>
                                _handleItemAction(items[index], action),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _VaultListCard(
                          item: items[index],
                          onTap: () => _openPreview(items[index]),
                          onToggleFav: () => _toggleFavourite(items[index]),
                          onMenuAction: (action) =>
                              _handleItemAction(items[index], action),
                        ),
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) =>
                        Center(child: Text('Error loading vault: $err')),
                  ),
                ),
              ],
            ),
      floatingActionButton: needsUnlock
          ? null
          : FloatingActionButton.extended(
              heroTag: 'vault_fab',
              backgroundColor: palette.primary,
              foregroundColor: palette.onPrimary,
              onPressed: _showAddOptionsSheet,
              icon: const Icon(Icons.add),
              label: const Text('Add'),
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

  Future<void> _showAddOptionsSheet() async {
    final prefs = ref.read(appPreferencesProvider);
    final filter = ref.read(vaultFilterProvider);
    final repo = ref.read(vaultRepositoryProvider);

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: const Text('Import Files (PDF, Docs, Any)'),
                  subtitle: const Text('Copied into encrypted private storage'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      final count = await repo.importFromFilePicker(
                        folderId: filter.folderId,
                        encrypt: prefs.encryptVaultFiles,
                      );
                      if (count > 0 && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Imported $count file(s)')),
                        );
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
                      final count = await repo.importMediaFromImagePicker(
                        source: ImageSource.gallery,
                        isVideo: false,
                        folderId: filter.folderId,
                        encrypt: prefs.encryptVaultFiles,
                      );
                      if (count > 0 && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Photo added to Vault')),
                        );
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
                          const SnackBar(
                              content: Text('Photo captured to Vault')),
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
                  leading: const Icon(Icons.note_add_outlined),
                  title: const Text('New Personal Note'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showCreateNoteDialog();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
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

  Future<void> _confirmDeleteFolder(VaultFolder folder) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Folder?',
      message:
          'Delete folder "${folder.name}"? Files inside will stay safely in the Vault.',
    );
    if (confirmed) {
      if (ref.read(vaultFilterProvider).folderId == folder.id) {
        ref.read(vaultFilterProvider.notifier).setFolder(null);
      }
      await ref.read(vaultRepositoryProvider).deleteFolder(folder.id);
    }
  }

  Future<void> _showCreateNoteDialog() async {
    final prefs = ref.read(appPreferencesProvider);
    final filter = ref.read(vaultFilterProvider);

    final result = await showDialog<({String title, String content})>(
      context: context,
      builder: (_) => const _NewNoteDialog(),
    );
    if (result != null && result.title.isNotEmpty) {
      await ref.read(vaultRepositoryProvider).createNote(
            title: result.title,
            content: result.content,
            folderId: filter.folderId,
            encrypt: prefs.encryptVaultFiles,
          );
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

  String _labelForType(VaultItemType type) {
    return switch (type) {
      VaultItemType.pdf => 'PDFs',
      VaultItemType.image => 'Images',
      VaultItemType.video => 'Videos',
      VaultItemType.document => 'Docs',
      VaultItemType.note => 'Notes',
      VaultItemType.other => 'Other',
    };
  }
}

class _VaultListCard extends StatelessWidget {
  const _VaultListCard({
    required this.item,
    required this.onTap,
    required this.onToggleFav,
    required this.onMenuAction,
  });

  final VaultItem item;
  final VoidCallback onTap;
  final VoidCallback onToggleFav;
  final ValueChanged<String> onMenuAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: onTap,
      child: Row(
        children: [
          _VaultTypeIcon(type: item.itemType),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.category} • ${AppFormatters.fileSize(item.sizeBytes)}${item.isEncrypted ? ' • Encrypted' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: item.isFavourite ? 'Remove favourite' : 'Mark favourite',
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            icon: Icon(
              item.isFavourite ? Icons.star : Icons.star_border,
              color: item.isFavourite ? Colors.amber : null,
              size: 20,
            ),
            onPressed: onToggleFav,
          ),
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            onSelected: onMenuAction,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'preview', child: Text('Preview')),
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'move', child: Text('Move to Folder')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}

class _VaultGridCard extends StatelessWidget {
  const _VaultGridCard({
    required this.item,
    required this.onTap,
    required this.onToggleFav,
    required this.onMenuAction,
  });

  final VaultItem item;
  final VoidCallback onTap;
  final VoidCallback onToggleFav;
  final ValueChanged<String> onMenuAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              _VaultTypeIcon(type: item.itemType),
              const Spacer(),
              IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 30, height: 30),
                padding: EdgeInsets.zero,
                icon: Icon(
                  item.isFavourite ? Icons.star : Icons.star_border,
                  color: item.isFavourite ? Colors.amber : null,
                  size: 19,
                ),
                onPressed: onToggleFav,
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                iconSize: 19,
                onSelected: onMenuAction,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'move', child: Text('Move')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${item.itemType.name.toUpperCase()} • ${AppFormatters.fileSize(item.sizeBytes)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ],
      ),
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

class _NewNoteDialog extends StatefulWidget {
  const _NewNoteDialog();

  @override
  State<_NewNoteDialog> createState() => _NewNoteDialogState();
}

class _NewNoteDialogState extends State<_NewNoteDialog> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Encrypted Note'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bodyController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Content',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            (
              title: _titleController.text.trim(),
              content: _bodyController.text,
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _VaultTypeIcon extends StatelessWidget {
  const _VaultTypeIcon({required this.type});

  final VaultItemType type;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (type) {
      VaultItemType.pdf => (Icons.picture_as_pdf_rounded, Colors.redAccent),
      VaultItemType.image => (Icons.image_rounded, Colors.teal),
      VaultItemType.video => (Icons.videocam_rounded, Colors.deepPurple),
      VaultItemType.document => (Icons.description_rounded, Colors.blue),
      VaultItemType.note => (Icons.sticky_note_2_rounded, Colors.amber.shade700),
      VaultItemType.other => (Icons.insert_drive_file_rounded, Colors.blueGrey),
    };

    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}
