import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/tables/vault_tables.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/core/services/vault_storage_service.dart';
import 'package:combo_app/features/vault/data/vault_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySecretStore implements SecretStore {
  final Map<String, String> _map = {};

  @override
  Future<void> delete(String key) async => _map.remove(key);

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;
}

void main() {
  late Directory tempRoot;
  late Directory vaultDir;
  late Directory previewDir;
  late Directory sourceDir;
  late AppDatabase db;
  late EncryptionService encryptionService;
  late VaultStorageService storageService;
  late VaultRepository repository;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('combo_vault_test_');
    vaultDir = Directory('${tempRoot.path}/vault');
    previewDir = Directory('${tempRoot.path}/preview');
    sourceDir = Directory('${tempRoot.path}/source');
    await sourceDir.create(recursive: true);

    db = AppDatabase.forTesting(NativeDatabase.memory());
    encryptionService = EncryptionService(_InMemorySecretStore());
    storageService = VaultStorageService(
      encryptionService,
      vaultRootProvider: () async => vaultDir,
      previewCacheProvider: () async => previewDir,
    );
    repository = VaultRepository(
      vaultDao: db.vaultDao,
      storageService: storageService,
      encryptionService: encryptionService,
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('EncryptionService encrypts, decrypts, detects tampering, and hashes PIN',
      () async {
    final plain = Uint8List.fromList(utf8.encode('Confidential Vault Data'));
    final encrypted = await encryptionService.encryptBytes(plain);
    expect(encrypted, isNot(equals(plain)));

    final decrypted = await encryptionService.decryptBytes(encrypted);
    expect(utf8.decode(decrypted), 'Confidential Vault Data');

    // Tamper 1 byte -> HMAC check must fail
    final tampered = Uint8List.fromList(encrypted);
    tampered[20] ^= 0xFF;
    expect(
      () => encryptionService.decryptBytes(tampered),
      throwsStateError,
    );

    final salt = encryptionService.generateSalt();
    final hash = encryptionService.hashPin('2580', salt);
    expect(encryptionService.verifyPin('2580', salt, hash), isTrue);
    expect(encryptionService.verifyPin('9999', salt, hash), isFalse);
  });

  test('Vault persists imported file even after original source file is deleted',
      () async {
    final sourceFile = File('${sourceDir.path}/contract.pdf');
    final originalBytes = utf8.encode('%PDF-1.4 sample private document');
    await sourceFile.writeAsBytes(originalBytes);

    final itemId = await repository.importLocalFile(
      file: sourceFile,
      category: 'Documents',
      encrypt: true,
    );

    // Delete original file from external source location
    await sourceFile.delete();
    expect(await sourceFile.exists(), isFalse);

    final item = await db.vaultDao.getItemById(itemId);
    expect(item, isNotNull);
    expect(item!.itemType, VaultItemType.pdf);
    expect(item.isEncrypted, isTrue);

    final decrypted = await repository.readFileBytes(item);
    expect(decrypted, equals(originalBytes));

    // Delete item and verify private file is removed from vault storage
    await repository.deleteItem(item);
    final privateFile = await storageService.resolveFile(item.relativePath);
    expect(await privateFile.exists(), isFalse);
  });

  test('Encrypted notes can be created, decrypted, updated, and starred',
      () async {
    final folderId = await repository.createFolder(name: 'Private Notes');
    final noteId = await repository.createNote(
      title: 'Recovery Codes',
      content: 'code-123-456',
      folderId: folderId,
      encrypt: true,
    );

    final item = await db.vaultDao.getItemById(noteId);
    expect(item, isNotNull);
    expect(item!.noteContent, isNot('code-123-456'));

    final content = await repository.readNoteContent(item);
    expect(content, 'code-123-456');

    await repository.toggleFavourite(noteId, true);
    await repository.renameItem(noteId, 'Backup Codes');
    final updated = await db.vaultDao.getItemById(noteId);
    expect(updated!.title, 'Backup Codes');
    expect(updated.isFavourite, isTrue);
  });
}
