import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import 'encryption_service.dart';

/// Result returned when storing a file into Android app-private vault storage.
class VaultStoredFile {
  const VaultStoredFile({
    required this.relativePath,
    required this.sizeBytes,
    required this.checksum,
    required this.isEncrypted,
  });

  final String relativePath;
  final int sizeBytes;
  final String checksum;
  final bool isEncrypted;
}

/// Manages copying, encrypting, decrypting, and cleaning up files inside
/// Android app-private internal storage so deleted source files never affect the vault.
class VaultStorageService {
  VaultStorageService(
    this._encryptionService, {
    this.vaultRootProvider,
    this.previewCacheProvider,
  });

  final EncryptionService _encryptionService;
  final Future<Directory> Function()? vaultRootProvider;
  final Future<Directory> Function()? previewCacheProvider;
  final Uuid _uuid = const Uuid();

  Future<Directory> getVaultRootDirectory() async {
    if (vaultRootProvider != null) {
      final dir = await vaultRootProvider!();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    final appDocs = await getApplicationDocumentsDirectory();
    final vaultDir = Directory(p.join(appDocs.path, AppConstants.vaultDirectoryName));
    if (!await vaultDir.exists()) {
      await vaultDir.create(recursive: true);
    }
    return vaultDir;
  }

  Future<Directory> getPreviewCacheDirectory() async {
    if (previewCacheProvider != null) {
      final dir = await previewCacheProvider!();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    final tempDir = await getTemporaryDirectory();
    final previewDir =
        Directory(p.join(tempDir.path, AppConstants.vaultTempDirectoryName));
    if (!await previewDir.exists()) {
      await previewDir.create(recursive: true);
    }
    return previewDir;
  }

  Future<VaultStoredFile> importFile({
    required File sourceFile,
    required String originalFileName,
    bool encrypt = true,
  }) async {
    final bytes = await sourceFile.readAsBytes();
    return saveBytes(
      bytes: bytes,
      originalFileName: originalFileName,
      encrypt: encrypt,
    );
  }

  Future<VaultStoredFile> saveBytes({
    required Uint8List bytes,
    required String originalFileName,
    bool encrypt = true,
  }) async {
    final root = await getVaultRootDirectory();
    final filesDir = Directory(p.join(root.path, 'files'));
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }

    final safeName = _sanitizeFileName(originalFileName);
    final storedName =
        encrypt ? '${_uuid.v4()}_$safeName.enc' : '${_uuid.v4()}_$safeName';
    final relativePath = p.join('files', storedName);
    final destination = File(p.join(root.path, relativePath));

    final checksum = _encryptionService.computeSha256(bytes);
    final outputBytes =
        encrypt ? await _encryptionService.encryptBytes(bytes) : bytes;

    await destination.writeAsBytes(outputBytes, flush: true);

    return VaultStoredFile(
      relativePath: relativePath,
      sizeBytes: bytes.length,
      checksum: checksum,
      isEncrypted: encrypt,
    );
  }

  Future<Uint8List> readBytes({
    required String relativePath,
    required bool isEncrypted,
  }) async {
    final file = await resolveFile(relativePath);
    if (!await file.exists()) {
      throw FileSystemException('Vault file missing on device', file.path);
    }
    final raw = await file.readAsBytes();
    if (!isEncrypted) {
      return raw;
    }
    return _encryptionService.decryptBytes(raw);
  }

  /// Creates a temporary decrypted file for native media players (e.g. VideoPlayer).
  Future<File> materializeTempFile({
    required String relativePath,
    required String originalFileName,
    required bool isEncrypted,
  }) async {
    final bytes = await readBytes(
      relativePath: relativePath,
      isEncrypted: isEncrypted,
    );
    final previewDir = await getPreviewCacheDirectory();
    final tempFile = File(
      p.join(previewDir.path, '${_uuid.v4()}_${_sanitizeFileName(originalFileName)}'),
    );
    await tempFile.writeAsBytes(bytes, flush: true);
    return tempFile;
  }

  Future<File> resolveFile(String relativePath) async {
    final root = await getVaultRootDirectory();
    // Normalize path separators for cross-backup portability
    final normalized = relativePath.replaceAll('\\', p.separator).replaceAll('/', p.separator);
    return File(p.join(root.path, normalized));
  }

  Future<void> deleteStoredFile(String relativePath) async {
    if (relativePath.isEmpty) return;
    final file = await resolveFile(relativePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> clearPreviewCache() async {
    final previewDir = await getPreviewCacheDirectory();
    if (await previewDir.exists()) {
      await for (final entity in previewDir.list()) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {
          // Best-effort cleanup of temp preview files.
        }
      }
    }
  }

  String _sanitizeFileName(String name) {
    final base = p.basename(name);
    final cleaned = base.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return cleaned.isEmpty ? 'vault_file' : cleaned;
  }
}

final vaultStorageServiceProvider = Provider<VaultStorageService>(
  (ref) => VaultStorageService(ref.watch(encryptionServiceProvider)),
);
