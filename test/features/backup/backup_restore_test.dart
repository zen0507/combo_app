import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/tables/finance_tables.dart';
import 'package:combo_app/core/database/tables/task_tables.dart';
import 'package:combo_app/core/services/backup_service.dart';
import 'package:combo_app/core/services/encryption_service.dart';
import 'package:combo_app/core/services/vault_storage_service.dart';
import 'package:combo_app/features/finance/data/finance_repository.dart';
import 'package:combo_app/features/settings/data/settings_repository.dart';
import 'package:combo_app/features/tasks/data/task_repository.dart';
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

class _RecordingScheduler implements TaskReminderScheduler {
  final List<int> scheduledIds = [];
  @override
  Future<void> cancelReminder(int notificationId) async {}
  @override
  Future<void> scheduleTaskReminder({
    required int notificationId,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    scheduledIds.add(notificationId);
  }
}

void main() {
  test(
      'BackupService exports and restores DB relationships, Vault files, and settings',
      () async {
    final tempRoot =
        await Directory.systemTemp.createTemp('combo_backup_test_');
    addTearDown(() async {
      if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
    });

    // Source environment
    final sourceDb = AppDatabase.forTesting(NativeDatabase.memory());
    final sourceSecrets = _InMemorySecretStore();
    final sourceEnc = EncryptionService(sourceSecrets);
    final sourceVaultDir = Directory('${tempRoot.path}/src_vault');
    final sourceBackupDir = Directory('${tempRoot.path}/src_backups');
    final sourceStorage = VaultStorageService(
      sourceEnc,
      vaultRootProvider: () async => sourceVaultDir,
      previewCacheProvider: () async => Directory('${tempRoot.path}/src_prev'),
    );
    final vaultRepo = VaultRepository(
      vaultDao: sourceDb.vaultDao,
      storageService: sourceStorage,
      encryptionService: sourceEnc,
    );
    final financeRepo = FinanceRepository(sourceDb.financeDao);
    final taskRepo = TaskRepository(
      taskDao: sourceDb.taskDao,
      reminderScheduler: const NoOpTaskReminderScheduler(),
    );
    final settingsRepo = SettingsRepository(sourceDb.settingsDao);

    // Populate source data across all modules
    final customFolderId = await vaultRepo.createFolder(name: 'Tax 2026');
    await vaultRepo.importBytes(
      bytes: Uint8List.fromList(utf8.encode('Secret receipt PDF bytes')),
      originalFileName: 'receipt.pdf',
      folderId: customFolderId,
      encrypt: true,
    );
    await vaultRepo.createNote(
      title: 'Seed Phrase',
      content: 'alpha beta gamma',
      folderId: customFolderId,
      encrypt: true,
    );

    final customFinanceCatId = await financeRepo.createCategory(
      name: 'Consulting',
      type: TransactionType.income,
    );
    final foodCat = (await sourceDb.financeDao.getAllCategories())
        .firstWhere((c) => c.name == 'Food & Groceries');
    await financeRepo.setCategoryPeriodBudget(
      categoryId: foodCat.id,
      period: BudgetPeriod.monthly,
      anchorDate: DateTime(2026, 11, 20),
      amount: 4500.0,
    );
    await financeRepo.addTransaction(
      title: 'Client Retainer',
      amount: 1850.0,
      type: TransactionType.income,
      categoryId: customFinanceCatId,
      transactionDate: DateTime(2026, 11, 20),
    );

    final futureReminder = DateTime.now().add(const Duration(days: 2));
    await taskRepo.createTask(
      title: 'File quarterly taxes',
      priority: TaskPriority.high,
      dueDate: futureReminder,
      reminderAt: futureReminder,
      subtasks: const ['Attach receipt.pdf', 'Verify totals'],
    );
    await settingsRepo.setThemeMode('dark');
    await settingsRepo.setCurrencySymbol('€');

    final sourceBackupService = BackupService(
      db: sourceDb,
      vaultStorageService: sourceStorage,
      encryptionService: sourceEnc,
      reminderScheduler: const NoOpTaskReminderScheduler(),
      backupDirProvider: () async => sourceBackupDir,
    );

    final created = await sourceBackupService.createLocalBackup(
      passphrase: 'strong-passphrase',
    );
    expect(created.backupFile, isNotNull);
    expect(created.vaultItemsCount, 2);
    expect(created.transactionsCount, 1);
    expect(created.tasksCount, 1);

    await sourceDb.close();

    // Target fresh environment (simulating reinstall / new device)
    final targetDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(targetDb.close);
    final targetSecrets = _InMemorySecretStore();
    final targetEnc = EncryptionService(targetSecrets);
    final targetVaultDir = Directory('${tempRoot.path}/dst_vault');
    final targetStorage = VaultStorageService(
      targetEnc,
      vaultRootProvider: () async => targetVaultDir,
      previewCacheProvider: () async => Directory('${tempRoot.path}/dst_prev'),
    );
    final targetScheduler = _RecordingScheduler();
    final targetBackupService = BackupService(
      db: targetDb,
      vaultStorageService: targetStorage,
      encryptionService: targetEnc,
      reminderScheduler: targetScheduler,
      backupDirProvider: () async => Directory('${tempRoot.path}/dst_backups'),
    );

    // Wrong passphrase must fail cleanly
    await expectLater(
      targetBackupService.restoreFromFile(
        created.backupFile!,
        passphrase: 'wrong-passphrase',
      ),
      throwsStateError,
    );

    // Correct passphrase restores everything including relationships & encrypted files
    final restored = await targetBackupService.restoreFromFile(
      created.backupFile!,
      passphrase: 'strong-passphrase',
    );
    expect(restored.vaultItemsCount, 2);
    expect(restored.transactionsCount, 1);
    expect(restored.tasksCount, 1);

    // Verify settings
    expect(await targetDb.settingsDao.getSetting('theme_mode'), 'dark');
    expect(await targetDb.settingsDao.getSetting('currency_symbol'), '€');

    // Verify Vault folder relationship & file decryption with restored master key
    final targetVaultRepo = VaultRepository(
      vaultDao: targetDb.vaultDao,
      storageService: targetStorage,
      encryptionService: targetEnc,
    );
    final restoredItems = await targetDb.vaultDao.getAllItems();
    final pdfItem = restoredItems.firstWhere((i) => i.originalFileName == 'receipt.pdf');
    expect(pdfItem.folderId, customFolderId);
    final decryptedPdf = await targetVaultRepo.readFileBytes(pdfItem);
    expect(utf8.decode(decryptedPdf), 'Secret receipt PDF bytes');

    final noteItem = restoredItems.firstWhere((i) => i.title == 'Seed Phrase');
    expect(await targetVaultRepo.readNoteContent(noteItem), 'alpha beta gamma');

    // Verify Finance relationship
    final txRows = await targetDb.financeDao.watchTransactions().first;
    expect(txRows.single.transaction.amount, 1850.0);
    expect(txRows.single.category?.name, 'Consulting');
    final restoredBudgets = await targetDb.financeDao.getAllCategoryBudgets();
    expect(restoredBudgets.length, 1);
    expect(restoredBudgets.single.periodKey, '2026-11');
    expect(restoredBudgets.single.amount, 4500.0);

    // Verify Task, subtasks, and rescheduled reminder
    final restoredTasks = await targetDb.taskDao.getAllTasks();
    expect(restoredTasks.single.title, 'File quarterly taxes');
    final restoredSubtasks =
        await targetDb.taskDao.watchSubtasks(restoredTasks.single.id).first;
    expect(restoredSubtasks.length, 2);
    expect(targetScheduler.scheduledIds.length, 1);
  });
}
