import 'dart:io';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/vault_dao.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/tables/vault_tables.dart';
import '../../../core/services/encryption_service.dart';
import '../../../core/services/vault_storage_service.dart';

/// Repository coordinating Personal Vault metadata (Drift) and encrypted
/// private file storage (VaultStorageService).
class VaultRepository {
  VaultRepository({
    required this.vaultDao,
    required this.storageService,
    required this.encryptionService,
  });

  final VaultDao vaultDao;
  final VaultStorageService storageService;
  final EncryptionService encryptionService;

  Stream<List<VaultFolder>> watchFolders() => vaultDao.watchAllFolders();

  Future<int> createFolder({
    required String name,
    String iconName = 'folder',
    int colorValue = 0xFF5C6BC0,
  }) {
    return vaultDao.createFolder(
      VaultFoldersCompanion.insert(
        name: name.trim(),
        iconName: Value(iconName),
        colorValue: Value(colorValue),
      ),
    );
  }

  Future<int> renameFolder(int id, String name) =>
      vaultDao.renameFolder(id, name.trim());

  Future<int> deleteFolder(int id) => vaultDao.deleteFolder(id);

  Stream<List<VaultItem>> watchItems({
    int? folderId,
    VaultItemType? itemType,
    String? category,
    bool favouritesOnly = false,
    String searchQuery = '',
  }) {
    return vaultDao.watchItems(
      folderId: folderId,
      itemType: itemType,
      category: category,
      favouritesOnly: favouritesOnly,
      searchQuery: searchQuery,
    );
  }

  Stream<VaultStats> watchStats() => vaultDao.watchVaultStats();

  /// Imports arbitrary files selected through the device FilePicker.
  Future<int> importFromFilePicker({
    int? folderId,
    String category = 'Documents',
    bool encrypt = true,
  }) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select files for Personal Vault',
    );
    if (files.isEmpty) return 0;

    var count = 0;
    for (final picked in files) {
      final path = picked.path;
      if (path != null) {
        await importLocalFile(
          file: File(path),
          displayName: picked.name,
          folderId: folderId,
          category: category,
          encrypt: encrypt,
        );
      } else {
        final bytes = await picked.readAsBytes();
        await importBytes(
          bytes: bytes,
          originalFileName: picked.name,
          folderId: folderId,
          category: category,
          encrypt: encrypt,
        );
      }
      count++;
    }
    return count;
  }

  /// Imports an image or video via ImagePicker (Gallery or Camera).
  Future<int> importMediaFromImagePicker({
    required ImageSource source,
    required bool isVideo,
    int? folderId,
    String category = 'Media',
    bool encrypt = true,
  }) async {
    final picker = ImagePicker();
    final XFile? picked = isVideo
        ? await picker.pickVideo(source: source)
        : await picker.pickImage(source: source, imageQuality: 95);
    if (picked == null) return 0;

    await importLocalFile(
      file: File(picked.path),
      displayName: picked.name,
      folderId: folderId,
      category: category,
      encrypt: encrypt,
    );
    return 1;
  }

  /// Copies a local [File] into app-private encrypted storage and records metadata.
  Future<int> importLocalFile({
    required File file,
    String? displayName,
    int? folderId,
    String category = 'General',
    bool encrypt = true,
  }) async {
    final originalName = displayName ?? p.basename(file.path);
    final stored = await storageService.importFile(
      sourceFile: file,
      originalFileName: originalName,
      encrypt: encrypt,
    );
    return _insertStoredRecord(
      stored: stored,
      originalName: originalName,
      folderId: folderId,
      category: category,
    );
  }

  /// Saves raw bytes into app-private encrypted storage and records metadata.
  Future<int> importBytes({
    required Uint8List bytes,
    required String originalFileName,
    int? folderId,
    String category = 'General',
    bool encrypt = true,
  }) async {
    final stored = await storageService.saveBytes(
      bytes: bytes,
      originalFileName: originalFileName,
      encrypt: encrypt,
    );
    return _insertStoredRecord(
      stored: stored,
      originalName: originalFileName,
      folderId: folderId,
      category: category,
    );
  }

  Future<int> _insertStoredRecord({
    required VaultStoredFile stored,
    required String originalName,
    int? folderId,
    required String category,
  }) {
    final mime = guessMimeType(originalName);
    final itemType = detectItemType(originalName, mime);
    final title = p.basenameWithoutExtension(originalName).trim();

    return vaultDao.insertItem(
      VaultItemsCompanion.insert(
        title: title.isEmpty ? originalName : title,
        originalFileName: originalName,
        relativePath: stored.relativePath,
        itemType: itemType,
        mimeType: Value(mime),
        sizeBytes: Value(stored.sizeBytes),
        folderId: Value(folderId),
        category: Value(category),
        isEncrypted: Value(stored.isEncrypted),
        checksum: Value(stored.checksum),
      ),
    );
  }

  /// Creates an encrypted personal note stored in the Vault.
  Future<int> createNote({
    required String title,
    required String content,
    int? folderId,
    String category = 'Notes',
    bool encrypt = true,
  }) async {
    final cleanTitle = title.trim();
    final storedNote =
        encrypt ? await encryptionService.encryptText(content) : content;

    return vaultDao.insertItem(
      VaultItemsCompanion.insert(
        title: cleanTitle,
        originalFileName: '$cleanTitle.txt',
        relativePath: '',
        itemType: VaultItemType.note,
        mimeType: const Value('text/plain'),
        sizeBytes: Value(content.length),
        folderId: Value(folderId),
        category: Value(category),
        isEncrypted: Value(encrypt),
        noteContent: Value(storedNote),
      ),
    );
  }

  Future<void> updateNote({
    required VaultItem item,
    required String title,
    required String content,
  }) async {
    final cleanTitle = title.trim();
    final storedNote =
        item.isEncrypted ? await encryptionService.encryptText(content) : content;

    await vaultDao.updateItem(
      item.id,
      VaultItemsCompanion(
        title: Value(cleanTitle),
        sizeBytes: Value(content.length),
        noteContent: Value(storedNote),
      ),
    );
  }

  Future<String> readNoteContent(VaultItem item) async {
    final raw = item.noteContent ?? '';
    if (raw.isEmpty || !item.isEncrypted) return raw;
    return encryptionService.decryptText(raw);
  }

  Future<Uint8List> readFileBytes(VaultItem item) {
    return storageService.readBytes(
      relativePath: item.relativePath,
      isEncrypted: item.isEncrypted,
    );
  }

  Future<File> materializeTempFileForPreview(VaultItem item) {
    return storageService.materializeTempFile(
      relativePath: item.relativePath,
      originalFileName: item.originalFileName,
      isEncrypted: item.isEncrypted,
    );
  }

  Future<void> clearPreviewCache() => storageService.clearPreviewCache();

  Future<void> renameItem(int id, String newTitle) =>
      vaultDao.renameItem(id, newTitle.trim());

  Future<void> toggleFavourite(int id, bool isFavourite) =>
      vaultDao.toggleFavourite(id, isFavourite);

  Future<void> moveToFolder(int id, int? folderId) =>
      vaultDao.moveItemToFolder(id, folderId);

  Future<void> updateCategory(int id, String category) => vaultDao.updateItem(
        id,
        VaultItemsCompanion(category: Value(category.trim())),
      );

  Future<void> deleteItem(VaultItem item) async {
    if (item.relativePath.isNotEmpty) {
      await storageService.deleteStoredFile(item.relativePath);
    }
    await vaultDao.deleteItem(item.id);
  }

  static String guessMimeType(String fileName) {
    return switch (p.extension(fileName).toLowerCase()) {
      '.pdf' => 'application/pdf',
      '.png' => 'image/png',
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.webp' => 'image/webp',
      '.gif' => 'image/gif',
      '.bmp' => 'image/bmp',
      '.heic' => 'image/heic',
      '.mp4' => 'video/mp4',
      '.mov' => 'video/quicktime',
      '.mkv' => 'video/x-matroska',
      '.avi' => 'video/x-msvideo',
      '.webm' => 'video/webm',
      '.3gp' => 'video/3gpp',
      '.txt' || '.log' => 'text/plain',
      '.md' => 'text/markdown',
      '.csv' => 'text/csv',
      '.json' => 'application/json',
      '.xml' => 'application/xml',
      '.doc' => 'application/msword',
      '.docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      '.xls' => 'application/vnd.ms-excel',
      '.xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      '.ppt' => 'application/vnd.ms-powerpoint',
      '.pptx' =>
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      _ => 'application/octet-stream',
    };
  }

  static VaultItemType detectItemType(String fileName, String mimeType) {
    final ext = p.extension(fileName).toLowerCase();
    if (ext == '.pdf' || mimeType == 'application/pdf') {
      return VaultItemType.pdf;
    }
    if (mimeType.startsWith('image/') ||
        const ['.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp', '.heic']
            .contains(ext)) {
      return VaultItemType.image;
    }
    if (mimeType.startsWith('video/') ||
        const ['.mp4', '.mov', '.mkv', '.avi', '.webm', '.3gp'].contains(ext)) {
      return VaultItemType.video;
    }
    if (mimeType.startsWith('text/') ||
        const [
          '.txt',
          '.md',
          '.csv',
          '.json',
          '.xml',
          '.doc',
          '.docx',
          '.xls',
          '.xlsx',
          '.ppt',
          '.pptx',
          '.rtf',
        ].contains(ext)) {
      return VaultItemType.document;
    }
    return VaultItemType.other;
  }
}

final vaultRepositoryProvider = Provider<VaultRepository>((ref) {
  return VaultRepository(
    vaultDao: ref.watch(vaultDaoProvider),
    storageService: ref.watch(vaultStorageServiceProvider),
    encryptionService: ref.watch(encryptionServiceProvider),
  );
});
