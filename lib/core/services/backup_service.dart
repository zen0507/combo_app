import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/tasks/data/task_repository.dart';
import '../constants/app_constants.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../database/tables/finance_tables.dart';
import '../database/tables/task_tables.dart';
import '../database/tables/vault_tables.dart';
import 'encryption_service.dart';
import 'vault_storage_service.dart';

/// Summary returned after creating or restoring a local backup.
class BackupSummary {
  const BackupSummary({
    required this.vaultItemsCount,
    required this.transactionsCount,
    required this.tasksCount,
    required this.settingsCount,
    this.backupFile,
  });

  final int vaultItemsCount;
  final int transactionsCount;
  final int tasksCount;
  final int settingsCount;
  final File? backupFile;
}

/// Offline backup & restore service bundling Drift records, app settings,
/// encrypted Personal Vault files, and a passphrase-protected master key.
class BackupService {
  BackupService({
    required this.db,
    required this.vaultStorageService,
    required this.encryptionService,
    required this.reminderScheduler,
    this.backupDirProvider,
  });

  final AppDatabase db;
  final VaultStorageService vaultStorageService;
  final EncryptionService encryptionService;
  final TaskReminderScheduler reminderScheduler;
  final Future<Directory> Function()? backupDirProvider;

  static const int _backupFormatVersion = 1;
  static const int _kdfIterations = 12000;

  Future<Directory> getBackupDirectory() async {
    if (backupDirProvider != null) {
      final dir = await backupDirProvider!();
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, AppConstants.backupDirectoryName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<List<File>> listLocalBackups() async {
    final dir = await getBackupDirectory();
    final entities = await dir.list().toList();
    final files = entities
        .whereType<File>()
        .where((f) => f.path.endsWith('.combobackup'))
        .toList()
      ..sort(
        (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
      );
    return files;
  }

  Future<BackupSummary> createLocalBackup({
    required String passphrase,
    bool alsoExportWithPicker = false,
  }) async {
    final built = await buildBackupArchiveBytes(passphrase: passphrase);
    final dir = await getBackupDirectory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final fileName = 'combo_backup_$stamp.combobackup';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(built.bytes, flush: true);

    if (alsoExportWithPicker) {
      await FilePicker.saveFile(
        fileName: fileName,
        bytes: built.bytes,
        dialogTitle: 'Export Combo App Backup',
      );
    }

    return BackupSummary(
      vaultItemsCount: built.summary.vaultItemsCount,
      transactionsCount: built.summary.transactionsCount,
      tasksCount: built.summary.tasksCount,
      settingsCount: built.summary.settingsCount,
      backupFile: file,
    );
  }

  Future<({Uint8List bytes, BackupSummary summary})> buildBackupArchiveBytes({
    required String passphrase,
  }) async {
    if (passphrase.trim().length < 4) {
      throw ArgumentError('Backup passphrase must be at least 4 characters.');
    }

    final masterKey = await encryptionService.getOrCreateMasterKey();
    final wrappedMasterKey = _wrapKeyWithPassphrase(masterKey, passphrase.trim());

    final vaultFolders = await db.vaultDao.getAllFolders();
    final vaultItems = await db.vaultDao.getAllItems();
    final financeCategories = await db.financeDao.getAllCategories();
    final financeTransactions = await db.financeDao.getAllTransactions();
    final categoryBudgets = await db.financeDao.getAllCategoryBudgets();
    final taskCategories = await db.taskDao.getAllCategories();
    final tasks = await db.taskDao.getAllTasks();
    final subtasks = await db.taskDao.getAllSubtasks();
    final settings = await db.settingsDao.getAllSettings();

    final snapshot = {
      'schemaVersion': db.schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'vaultFolders': vaultFolders
          .map((f) => {
                'id': f.id,
                'name': f.name,
                'iconName': f.iconName,
                'colorValue': f.colorValue,
                'parentId': f.parentId,
                'createdAt': f.createdAt.toIso8601String(),
              })
          .toList(),
      'vaultItems': vaultItems
          .map((i) => {
                'id': i.id,
                'title': i.title,
                'originalFileName': i.originalFileName,
                'relativePath': i.relativePath.replaceAll('\\', '/'),
                'itemType': i.itemType.name,
                'mimeType': i.mimeType,
                'sizeBytes': i.sizeBytes,
                'folderId': i.folderId,
                'category': i.category,
                'isFavourite': i.isFavourite,
                'isEncrypted': i.isEncrypted,
                'noteContent': i.noteContent,
                'checksum': i.checksum,
                'createdAt': i.createdAt.toIso8601String(),
                'updatedAt': i.updatedAt.toIso8601String(),
              })
          .toList(),
      'financeCategories': financeCategories
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'type': c.type.name,
                'iconName': c.iconName,
                'colorValue': c.colorValue,
                'budgetAmount': c.budgetAmount,
                'isDefault': c.isDefault,
                'createdAt': c.createdAt.toIso8601String(),
              })
          .toList(),
      'financeTransactions': financeTransactions
          .map((t) => {
                'id': t.id,
                'title': t.title,
                'amount': t.amount,
                'type': t.type.name,
                'categoryId': t.categoryId,
                'notes': t.notes,
                'transactionDate': t.transactionDate.toIso8601String(),
                'createdAt': t.createdAt.toIso8601String(),
                'updatedAt': t.updatedAt.toIso8601String(),
              })
          .toList(),
      'categoryBudgets': categoryBudgets
          .map((b) => {
                'id': b.id,
                'categoryId': b.categoryId,
                'periodType': b.periodType.name,
                'periodKey': b.periodKey,
                'amount': b.amount,
                'createdAt': b.createdAt.toIso8601String(),
                'updatedAt': b.updatedAt.toIso8601String(),
              })
          .toList(),
      'taskCategories': taskCategories
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'groupTag': c.groupTag,
                'description': c.description,
                'startDate': c.startDate?.toIso8601String(),
                'endDate': c.endDate?.toIso8601String(),
                'iconName': c.iconName,
                'colorValue': c.colorValue,
                'isDefault': c.isDefault,
                'createdAt': c.createdAt.toIso8601String(),
              })
          .toList(),
      'tasks': tasks
          .map((t) => {
                'id': t.id,
                'title': t.title,
                'description': t.description,
                'categoryId': t.categoryId,
                'priority': t.priority.name,
                'status': t.status.name,
                'startDate': t.startDate?.toIso8601String(),
                'dueDate': t.dueDate?.toIso8601String(),
                'reminderAt': t.reminderAt?.toIso8601String(),
                'notificationId': t.notificationId,
                'isCompleted': t.isCompleted,
                'completedAt': t.completedAt?.toIso8601String(),
                'createdAt': t.createdAt.toIso8601String(),
                'updatedAt': t.updatedAt.toIso8601String(),
              })
          .toList(),
      'subtasks': subtasks
          .map((s) => {
                'id': s.id,
                'taskId': s.taskId,
                'title': s.title,
                'isCompleted': s.isCompleted,
                'sortOrder': s.sortOrder,
              })
          .toList(),
      'appSettings': settings,
    };

    final archive = Archive();

    final snapshotBytes = utf8.encode(jsonEncode(snapshot));
    archive.addFile(ArchiveFile('database_snapshot.json', snapshotBytes.length, snapshotBytes));

    var storedFileCount = 0;
    for (final item in vaultItems) {
      if (item.relativePath.isEmpty) continue;
      final file = await vaultStorageService.resolveFile(item.relativePath);
      if (await file.exists()) {
        final fileBytes = await file.readAsBytes();
        final entryName =
            'vault/${item.relativePath.replaceAll('\\', '/')}';
        archive.addFile(ArchiveFile(entryName, fileBytes.length, fileBytes));
        storedFileCount++;
      }
    }

    final manifest = {
      'formatVersion': _backupFormatVersion,
      'app': AppConstants.appName,
      'createdAt': DateTime.now().toIso8601String(),
      'vaultFileCount': storedFileCount,
      'wrappedMasterKey': wrappedMasterKey,
    };
    final manifestBytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));

    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    return (
      bytes: zipBytes,
      summary: BackupSummary(
        vaultItemsCount: vaultItems.length,
        transactionsCount: financeTransactions.length,
        tasksCount: tasks.length,
        settingsCount: settings.length,
      ),
    );
  }

  Future<BackupSummary?> pickAndRestoreBackup({
    required String passphrase,
  }) async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Select Combo App Backup (.combobackup)',
    );
    if (picked == null) return null;

    final bytes = picked.path != null
        ? await File(picked.path!).readAsBytes()
        : await picked.readAsBytes();
    return restoreFromBytes(bytes, passphrase: passphrase);
  }

  Future<BackupSummary> restoreFromFile(
    File file, {
    required String passphrase,
  }) async {
    final bytes = await file.readAsBytes();
    return restoreFromBytes(bytes, passphrase: passphrase);
  }

  Future<BackupSummary> restoreFromBytes(
    Uint8List zipBytes, {
    required String passphrase,
  }) async {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final manifestFile = archive.findFile('manifest.json');
    final snapshotFile = archive.findFile('database_snapshot.json');
    if (manifestFile == null || snapshotFile == null) {
      throw const FormatException('Invalid Combo App backup archive.');
    }

    final manifest = jsonDecode(
      utf8.decode(manifestFile.content as List<int>),
    ) as Map<String, dynamic>;
    final wrappedKey = manifest['wrappedMasterKey'] as String?;
    if (wrappedKey == null || wrappedKey.isEmpty) {
      throw const FormatException('Backup manifest missing encryption header.');
    }

    // Verify passphrase & unwrap Vault AES master key BEFORE mutating live data.
    final restoredMasterKey =
        _unwrapKeyWithPassphrase(wrappedKey, passphrase.trim());

    final snapshot = jsonDecode(
      utf8.decode(snapshotFile.content as List<int>),
    ) as Map<String, dynamic>;

    // Store master key first
    await encryptionService.storeMasterKey(restoredMasterKey);

    // Clear and restore Vault files on disk
    final vaultRoot = await vaultStorageService.getVaultRootDirectory();
    final filesDir = Directory(p.join(vaultRoot.path, 'files'));
    if (await filesDir.exists()) {
      await filesDir.delete(recursive: true);
    }
    await filesDir.create(recursive: true);

    for (final entry in archive.files) {
      if (!entry.isFile || !entry.name.startsWith('vault/')) continue;
      final rel = entry.name.substring('vault/'.length);
      if (rel.contains('..')) continue; // Guard against zip-slip traversal
      final dest = File(
        p.join(vaultRoot.path, rel.replaceAll('/', p.separator)),
      );
      await dest.parent.create(recursive: true);
      await dest.writeAsBytes(entry.content as List<int>, flush: true);
    }

    final vaultFolders = (snapshot['vaultFolders'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final vaultItems = (snapshot['vaultItems'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final financeCategories =
        (snapshot['financeCategories'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
    final financeTransactions =
        (snapshot['financeTransactions'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
    final categoryBudgets =
        (snapshot['categoryBudgets'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
    final taskCategories = (snapshot['taskCategories'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final tasks =
        (snapshot['tasks'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final subtasks = (snapshot['subtasks'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final settings =
        (snapshot['appSettings'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, v.toString()),
    );

    await db.transaction(() async {
      // Clear tables in reverse FK dependency order
      await db.delete(db.subtasks).go();
      await db.delete(db.tasks).go();
      await db.delete(db.taskCategories).go();
      await db.delete(db.financeTransactions).go();
      await db.delete(db.categoryBudgets).go();
      await db.delete(db.financeCategories).go();
      await db.delete(db.vaultItems).go();
      await db.delete(db.vaultFolders).go();
      await db.delete(db.appSettings).go();

      // Re-insert folders (parents first if nested)
      final pendingFolders = List<Map<String, dynamic>>.from(vaultFolders)
        ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
      for (final f in pendingFolders) {
        await db.into(db.vaultFolders).insert(
              VaultFoldersCompanion.insert(
                id: Value(f['id'] as int),
                name: f['name'] as String,
                iconName: Value(f['iconName'] as String? ?? 'folder'),
                colorValue: Value(f['colorValue'] as int? ?? 0xFF5C6BC0),
                parentId: Value(f['parentId'] as int?),
                createdAt: Value(DateTime.parse(f['createdAt'] as String)),
              ),
            );
      }

      for (final item in vaultItems) {
        await db.into(db.vaultItems).insert(
              VaultItemsCompanion.insert(
                id: Value(item['id'] as int),
                title: item['title'] as String,
                originalFileName: item['originalFileName'] as String,
                relativePath: item['relativePath'] as String,
                itemType: VaultItemType.values.byName(item['itemType'] as String),
                mimeType: Value(
                  item['mimeType'] as String? ?? 'application/octet-stream',
                ),
                sizeBytes: Value(item['sizeBytes'] as int? ?? 0),
                folderId: Value(item['folderId'] as int?),
                category: Value(item['category'] as String? ?? 'General'),
                isFavourite: Value(item['isFavourite'] as bool? ?? false),
                isEncrypted: Value(item['isEncrypted'] as bool? ?? true),
                noteContent: Value(item['noteContent'] as String?),
                checksum: Value(item['checksum'] as String?),
                createdAt: Value(DateTime.parse(item['createdAt'] as String)),
                updatedAt: Value(DateTime.parse(item['updatedAt'] as String)),
              ),
            );
      }

      for (final c in financeCategories) {
        await db.into(db.financeCategories).insert(
              FinanceCategoriesCompanion.insert(
                id: Value(c['id'] as int),
                name: c['name'] as String,
                type: TransactionType.values.byName(c['type'] as String),
                iconName: Value(c['iconName'] as String? ?? 'category'),
                colorValue: Value(c['colorValue'] as int? ?? 0xFF1D5D9B),
                budgetAmount:
                    Value((c['budgetAmount'] as num?)?.toDouble() ?? 0.0),
                isDefault: Value(c['isDefault'] as bool? ?? false),
                createdAt: Value(DateTime.parse(c['createdAt'] as String)),
              ),
            );
      }

      for (final t in financeTransactions) {
        await db.into(db.financeTransactions).insert(
              FinanceTransactionsCompanion.insert(
                id: Value(t['id'] as int),
                title: t['title'] as String,
                amount: (t['amount'] as num).toDouble(),
                type: TransactionType.values.byName(t['type'] as String),
                categoryId: Value(t['categoryId'] as int?),
                notes: Value(t['notes'] as String?),
                transactionDate:
                    DateTime.parse(t['transactionDate'] as String),
                createdAt: Value(DateTime.parse(t['createdAt'] as String)),
                updatedAt: Value(DateTime.parse(t['updatedAt'] as String)),
              ),
            );
      }

      for (final b in categoryBudgets) {
        await db.into(db.categoryBudgets).insert(
              CategoryBudgetsCompanion.insert(
                id: Value(b['id'] as int),
                categoryId: b['categoryId'] as int,
                periodType:
                    BudgetPeriodType.values.byName(b['periodType'] as String),
                periodKey: b['periodKey'] as String,
                amount: (b['amount'] as num).toDouble(),
                createdAt: Value(DateTime.parse(b['createdAt'] as String)),
                updatedAt: Value(DateTime.parse(b['updatedAt'] as String)),
              ),
            );
      }

      for (final c in taskCategories) {
        await db.into(db.taskCategories).insert(
              TaskCategoriesCompanion.insert(
                id: Value(c['id'] as int),
                name: c['name'] as String,
                groupTag: Value(c['groupTag'] as String? ?? 'General'),
                description: Value(c['description'] as String?),
                startDate: Value(
                  c['startDate'] != null
                      ? DateTime.parse(c['startDate'] as String)
                      : null,
                ),
                endDate: Value(
                  c['endDate'] != null
                      ? DateTime.parse(c['endDate'] as String)
                      : null,
                ),
                iconName: Value(c['iconName'] as String? ?? 'check_circle'),
                colorValue: Value(c['colorValue'] as int? ?? 0xFF5F33E1),
                isDefault: Value(c['isDefault'] as bool? ?? false),
                createdAt: Value(DateTime.parse(c['createdAt'] as String)),
              ),
            );
      }

      for (final t in tasks) {
        final restoredCompleted = t['isCompleted'] as bool? ?? false;
        final rawStatus = t['status'] as String?;
        final restoredStatus = rawStatus != null
            ? TaskStatus.values.byName(rawStatus)
            : (restoredCompleted ? TaskStatus.completed : TaskStatus.todo);
        await db.into(db.tasks).insert(
              TasksCompanion.insert(
                id: Value(t['id'] as int),
                title: t['title'] as String,
                description: Value(t['description'] as String?),
                categoryId: Value(t['categoryId'] as int?),
                priority: Value(
                  TaskPriority.values.byName(
                    t['priority'] as String? ?? 'medium',
                  ),
                ),
                status: Value(restoredStatus),
                startDate: Value(
                  t['startDate'] != null
                      ? DateTime.parse(t['startDate'] as String)
                      : null,
                ),
                dueDate: Value(
                  t['dueDate'] != null
                      ? DateTime.parse(t['dueDate'] as String)
                      : null,
                ),
                reminderAt: Value(
                  t['reminderAt'] != null
                      ? DateTime.parse(t['reminderAt'] as String)
                      : null,
                ),
                notificationId: Value(t['notificationId'] as int?),
                isCompleted: Value(restoredCompleted),
                completedAt: Value(
                  t['completedAt'] != null
                      ? DateTime.parse(t['completedAt'] as String)
                      : null,
                ),
                createdAt: Value(DateTime.parse(t['createdAt'] as String)),
                updatedAt: Value(DateTime.parse(t['updatedAt'] as String)),
              ),
            );
      }

      for (final s in subtasks) {
        await db.into(db.subtasks).insert(
              SubtasksCompanion.insert(
                id: Value(s['id'] as int),
                taskId: s['taskId'] as int,
                title: s['title'] as String,
                isCompleted: Value(s['isCompleted'] as bool? ?? false),
                sortOrder: Value(s['sortOrder'] as int? ?? 0),
              ),
            );
      }

      await db.settingsDao.restoreSettings(settings);
    });

    // Re-schedule future reminders for restored incomplete tasks
    final notificationsEnabled =
        (settings[AppConstants.prefNotificationsEnabled] ?? 'true') == 'true';
    if (notificationsEnabled) {
      final now = DateTime.now();
      for (final t in tasks) {
        final completed = t['isCompleted'] as bool? ?? false;
        final reminderStr = t['reminderAt'] as String?;
        final notifId = t['notificationId'] as int?;
        if (!completed && reminderStr != null && notifId != null) {
          final scheduledAt = DateTime.parse(reminderStr);
          if (scheduledAt.isAfter(now)) {
            await reminderScheduler.scheduleTaskReminder(
              notificationId: notifId,
              title: 'Task Reminder: ${t['title']}',
              body: (t['description'] as String?) ??
                  'Scheduled reminder from Combo App',
              scheduledAt: scheduledAt,
            );
          }
        }
      }
    }

    return BackupSummary(
      vaultItemsCount: vaultItems.length,
      transactionsCount: financeTransactions.length,
      tasksCount: tasks.length,
      settingsCount: settings.length,
    );
  }

  String _wrapKeyWithPassphrase(Uint8List masterKey, String passphrase) {
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final iv = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final derived = _derivePassphraseKey(passphrase, salt);
    final encKey = Uint8List.fromList(
      Hmac(sha256, derived).convert(utf8.encode('backup-enc')).bytes,
    );
    final macKey = Uint8List.fromList(
      Hmac(sha256, derived).convert(utf8.encode('backup-mac')).bytes,
    );

    final encrypter = enc.Encrypter(
      enc.AES(enc.Key(encKey), mode: enc.AESMode.cbc),
    );
    final cipher = encrypter.encryptBytes(masterKey, iv: enc.IV(iv)).bytes;

    final body = BytesBuilder(copy: false)
      ..add(salt)
      ..add(iv)
      ..add(cipher);
    final bodyBytes = body.toBytes();
    final mac = Hmac(sha256, macKey).convert(bodyBytes).bytes;

    final out = BytesBuilder(copy: false)
      ..add(bodyBytes)
      ..add(mac);
    return base64Encode(out.toBytes());
  }

  Uint8List _unwrapKeyWithPassphrase(String wrappedBase64, String passphrase) {
    final raw = base64Decode(wrappedBase64);
    if (raw.length <= 16 + 16 + 32) {
      throw const FormatException('Corrupted backup key envelope.');
    }
    final split = raw.length - 32;
    final body = raw.sublist(0, split);
    final providedMac = raw.sublist(split);

    final salt = body.sublist(0, 16);
    final iv = body.sublist(16, 32);
    final cipher = body.sublist(32);

    final derived = _derivePassphraseKey(passphrase, salt);
    final encKey = Uint8List.fromList(
      Hmac(sha256, derived).convert(utf8.encode('backup-enc')).bytes,
    );
    final macKey = Uint8List.fromList(
      Hmac(sha256, derived).convert(utf8.encode('backup-mac')).bytes,
    );

    final expectedMac = Hmac(sha256, macKey).convert(body).bytes;
    var diff = 0;
    for (var i = 0; i < 32; i++) {
      diff |= providedMac[i] ^ expectedMac[i];
    }
    if (diff != 0) {
      throw StateError('Invalid backup passphrase or corrupted backup.');
    }

    final encrypter = enc.Encrypter(
      enc.AES(enc.Key(encKey), mode: enc.AESMode.cbc),
    );
    final plain = encrypter.decryptBytes(
      enc.Encrypted(cipher),
      iv: enc.IV(iv),
    );
    return Uint8List.fromList(plain);
  }

  Uint8List _derivePassphraseKey(String passphrase, Uint8List salt) {
    List<int> digest = [
      ...salt,
      ...utf8.encode(passphrase),
    ];
    for (var i = 0; i < _kdfIterations; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return Uint8List.fromList(digest);
  }
}

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    db: ref.watch(appDatabaseProvider),
    vaultStorageService: ref.watch(vaultStorageServiceProvider),
    encryptionService: ref.watch(encryptionServiceProvider),
    reminderScheduler: ref.watch(taskReminderSchedulerProvider),
  );
});

final localBackupsProvider = FutureProvider<List<File>>((ref) {
  return ref.watch(backupServiceProvider).listLocalBackups();
});
