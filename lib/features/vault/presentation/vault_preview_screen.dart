import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:video_player/video_player.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/vault_tables.dart';
import '../../../core/utils/formatters.dart';
import '../data/vault_repository.dart';

/// Offline in-app preview screen for Images, PDFs, Videos, Notes, and Text Documents.
class VaultPreviewScreen extends ConsumerStatefulWidget {
  const VaultPreviewScreen({
    super.key,
    required this.item,
  });

  final VaultItem item;

  @override
  ConsumerState<VaultPreviewScreen> createState() => _VaultPreviewScreenState();
}

class _VaultPreviewScreenState extends ConsumerState<VaultPreviewScreen> {
  Uint8List? _bytes;
  String? _noteText;
  VideoPlayerController? _videoController;
  File? _tempVideoFile;
  bool _loading = true;
  String? _error;

  late final TextEditingController _noteTitleController;
  late final TextEditingController _noteBodyController;
  bool _editingNote = false;

  @override
  void initState() {
    super.initState();
    _noteTitleController = TextEditingController(text: widget.item.title);
    _noteBodyController = TextEditingController();
    _loadContent();
  }

  Future<void> _loadContent() async {
    final repo = ref.read(vaultRepositoryProvider);
    try {
      switch (widget.item.itemType) {
        case VaultItemType.note:
          final text = await repo.readNoteContent(widget.item);
          _noteText = text;
          _noteBodyController.text = text;
        case VaultItemType.video:
          final file = await repo.materializeTempFileForPreview(widget.item);
          _tempVideoFile = file;
          final controller = VideoPlayerController.file(file);
          await controller.initialize();
          _videoController = controller;
        case VaultItemType.pdf:
          await pdfrxFlutterInitialize();
          if (widget.item.relativePath.isNotEmpty) {
            _bytes = await repo.readFileBytes(widget.item);
          }
        case VaultItemType.image:
        case VaultItemType.document:
        case VaultItemType.other:
          if (widget.item.relativePath.isNotEmpty) {
            _bytes = await repo.readFileBytes(widget.item);
          }
      }
      if (mounted) {
        setState(() => _loading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Unable to decrypt or preview file: $e';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    if (_tempVideoFile != null && _tempVideoFile!.existsSync()) {
      try {
        _tempVideoFile!.deleteSync();
      } catch (_) {}
    }
    _noteTitleController.dispose();
    _noteBodyController.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    final title = _noteTitleController.text.trim();
    if (title.isEmpty) return;
    await ref.read(vaultRepositoryProvider).updateNote(
          item: widget.item,
          title: title,
          content: _noteBodyController.text,
        );
    if (!mounted) return;
    setState(() {
      _noteText = _noteBodyController.text;
      _editingNote = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Note saved securely')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNote = widget.item.itemType == VaultItemType.note;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (isNote && !_loading)
            IconButton(
              tooltip: _editingNote ? 'Save Note' : 'Edit Note',
              icon: Icon(_editingNote ? Icons.save : Icons.edit_outlined),
              onPressed: () {
                if (_editingNote) {
                  _saveNote();
                } else {
                  setState(() => _editingNote = true);
                }
              },
            ),
          IconButton(
            tooltip: 'File details',
            icon: const Icon(Icons.info_outline),
            onPressed: _showMetadataSheet,
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }

    switch (widget.item.itemType) {
      case VaultItemType.note:
        return _buildNotePreview(context);
      case VaultItemType.image:
        return InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Center(
            child: Image.memory(
              _bytes!,
              fit: BoxFit.contain,
            ),
          ),
        );
      case VaultItemType.pdf:
        return PdfViewer.data(
          _bytes!,
          sourceName: widget.item.originalFileName,
        );
      case VaultItemType.video:
        return _buildVideoPreview();
      case VaultItemType.document:
      case VaultItemType.other:
        return _buildDocumentPreview(context);
    }
  }

  Widget _buildNotePreview(BuildContext context) {
    if (_editingNote) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _noteTitleController,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TextField(
                controller: _noteBodyController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  labelText: 'Encrypted Note Content',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SelectableText(
        _noteText?.isNotEmpty == true ? _noteText! : '(Empty note)',
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.55),
      ),
    );
  }

  Widget _buildVideoPreview() {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: Text('Video could not be initialized.'));
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
        const SizedBox(height: 12),
        VideoProgressIndicator(controller, allowScrubbing: true),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filled(
              onPressed: () {
                setState(() {
                  if (controller.value.isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }
                });
              },
              icon: Icon(
                controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDocumentPreview(BuildContext context) {
    final bytes = _bytes;
    final canDecodeText = widget.item.mimeType.startsWith('text/') ||
        const ['.txt', '.md', '.json', '.csv', '.xml', '.log']
            .any((ext) => widget.item.originalFileName.toLowerCase().endsWith(ext));

    if (bytes != null && canDecodeText) {
      final decoded = utf8.decode(bytes, allowMalformed: true);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          decoded,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
                height: 1.5,
              ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.insert_drive_file_outlined, size: 54),
                const SizedBox(height: 12),
                Text(
                  widget.item.originalFileName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.item.mimeType} • ${AppFormatters.fileSize(widget.item.sizeBytes)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Text(
                  widget.item.isEncrypted
                      ? 'Stored privately with AES-256 encryption.'
                      : 'Stored in app-private storage.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMetadataSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Vault Item Details',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _DetailRow('Original Name', widget.item.originalFileName),
              _DetailRow('Category', widget.item.category),
              _DetailRow('Type', widget.item.itemType.name.toUpperCase()),
              _DetailRow('Size', AppFormatters.fileSize(widget.item.sizeBytes)),
              _DetailRow(
                'Protection',
                widget.item.isEncrypted ? 'AES-256 Encrypted' : 'App-Private',
              ),
              _DetailRow(
                'Added',
                AppFormatters.shortDateTime(widget.item.createdAt),
              ),
              if (widget.item.checksum != null)
                _DetailRow(
                  'SHA-256',
                  '${widget.item.checksum!.substring(0, 16)}...',
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
