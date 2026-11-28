import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/backup_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/security_service.dart';
import '../../../core/services/vault_storage_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../vault/viewmodel/vault_viewmodel.dart';
import '../viewmodel/settings_viewmodel.dart';
import 'pin_lock_screen.dart';

/// Settings screen managing Appearance, Security (PIN/Biometrics/Encryption),
/// Local Notifications, and Local Backup & Restore.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final repo = ref.read(settingsRepositoryProvider);
    final security = ref.read(securityServiceProvider);
    final hasPinAsync = ref.watch(hasPinConfiguredProvider);
    final biometricAvailableAsync = ref.watch(biometricAvailableProvider);
    final backupsAsync = ref.watch(localBackupsProvider);

    final hasPin = hasPinAsync.value ?? false;
    final biometricSupported = biometricAvailableAsync.value ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Backup')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SectionHeader(title: 'Appearance & Regional'),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: const Text('Theme Mode'),
                  trailing: DropdownButton<ThemeMode>(
                    value: prefs.themeMode,
                    underline: const SizedBox.shrink(),
                    onChanged: (mode) {
                      if (mode != null) {
                        repo.setThemeMode(mode.name);
                      }
                    },
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.attach_money),
                  title: const Text('Currency Symbol'),
                  trailing: DropdownButton<String>(
                    value: const [r'$', '€', '£', '₹', '¥']
                            .contains(prefs.currencySymbol)
                        ? prefs.currencySymbol
                        : '₹',
                    underline: const SizedBox.shrink(),
                    onChanged: (symbol) {
                      if (symbol != null) {
                        repo.setCurrencySymbol(symbol);
                      }
                    },
                    items: const [
                      DropdownMenuItem(value: '₹', child: Text('₹ (INR)')),
                      DropdownMenuItem(value: r'$', child: Text(r'$ (USD)')),
                      DropdownMenuItem(value: '€', child: Text('€ (EUR)')),
                      DropdownMenuItem(value: '£', child: Text('£ (GBP)')),
                      DropdownMenuItem(value: '¥', child: Text('¥ (JPY)')),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pie_chart_outline),
                  title: const Text('Monthly Budget'),
                  subtitle: Text(
                    AppFormatters.currency(
                      prefs.monthlyBudget,
                      symbol: prefs.currencySymbol,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editMonthlyBudget(
                    context,
                    ref,
                    prefs.monthlyBudget,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          const SectionHeader(
            title: 'Vault Security & Privacy',
            subtitle: 'Protect private files with PIN, biometrics & AES-256',
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.lock_outline),
                  title: const Text('Lock Personal Vault'),
                  subtitle: Text(
                    hasPin
                        ? 'Require PIN or biometrics to open Vault'
                        : 'Configure a 4-6 digit PIN to enable',
                  ),
                  value: prefs.vaultLockEnabled,
                  onChanged: (value) async {
                    if (value && !hasPin) {
                      final pin = await showPinSetupDialog(context);
                      if (pin == null) return;
                      await security.setPin(pin);
                      ref.invalidate(hasPinConfiguredProvider);
                    }
                    await repo.setVaultLockEnabled(value);
                    if (value) {
                      ref.read(vaultUnlockedProvider.notifier).lock();
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: Text(hasPin ? 'Change Security PIN' : 'Set Security PIN'),
                  subtitle: Text(
                    hasPin
                        ? 'PIN stored with salted SHA-256 hash'
                        : 'Not configured',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final pin = await showPinSetupDialog(context);
                    if (pin != null) {
                      await security.setPin(pin);
                      ref.invalidate(hasPinConfiguredProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Security PIN updated')),
                        );
                      }
                    }
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('Biometric Authentication'),
                  subtitle: Text(
                    biometricSupported
                        ? 'Allow fingerprint or face unlock for Vault'
                        : 'Biometric hardware unavailable on this device',
                  ),
                  value: prefs.biometricEnabled,
                  onChanged: biometricSupported
                      ? (value) async {
                          if (value && !hasPin) {
                            final pin = await showPinSetupDialog(context);
                            if (pin == null) return;
                            await security.setPin(pin);
                            ref.invalidate(hasPinConfiguredProvider);
                          }
                          await repo.setBiometricEnabled(value);
                        }
                      : null,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.enhanced_encryption_outlined),
                  title: const Text('Encrypt Imported Vault Files'),
                  subtitle:
                      const Text('AES-256 encryption inside app-private storage'),
                  value: prefs.encryptVaultFiles,
                  onChanged: (v) => repo.setEncryptVaultFiles(v),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('Clear Temporary Preview Cache'),
                  subtitle: const Text('Wipe decrypted temporary media previews'),
                  onTap: () async {
                    await ref.read(vaultStorageServiceProvider).clearPreviewCache();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Preview cache cleared')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          const SectionHeader(
            title: 'Local Notifications',
            subtitle: 'Offline task deadline reminders',
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Task Reminder Alerts'),
                  subtitle: const Text('Schedule local reminders on device'),
                  value: prefs.notificationsEnabled,
                  onChanged: (value) async {
                    if (value) {
                      await ref
                          .read(notificationServiceProvider)
                          .requestPermissions();
                    }
                    await repo.setNotificationsEnabled(value);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Send Test Notification'),
                  onTap: () async {
                    try {
                      await ref
                          .read(notificationServiceProvider)
                          .showInstantNotification(
                            id: 999,
                            title: 'Combo App Reminder Check',
                            body: 'Local offline notifications are working!',
                          );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Notification preview: $e')),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          const SectionHeader(
            title: 'Local Backup & Restore',
            subtitle:
                'Includes database records, Personal Vault files & app settings',
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.save_alt_outlined),
                  title: const Text('Create Local Backup'),
                  subtitle:
                      const Text('Save encrypted snapshot on device storage'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _handleCreateBackup(context, ref, exportCopy: false),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.drive_file_move_outlined),
                  title: const Text('Export Backup File'),
                  subtitle: const Text('Save .combobackup to Downloads or SD card'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _handleCreateBackup(context, ref, exportCopy: true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: const Text('Restore from Backup File'),
                  subtitle:
                      const Text('Pick a .combobackup file to restore everything'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _handleRestoreFromPicker(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          backupsAsync.when(
            data: (files) {
              if (files.isEmpty) return const SizedBox.shrink();
              return AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Saved Device Backups',
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    for (final file in files.take(5))
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.archive_outlined),
                        title: Text(
                          p.basename(file.path),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${AppFormatters.fileSize(file.lengthSync())} • ${AppFormatters.shortDateTime(file.lastModifiedSync())}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  _handleRestoreFile(context, ref, file),
                              child: const Text('Restore'),
                            ),
                            IconButton(
                              tooltip: 'Delete backup',
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Delete Backup?',
                                  message:
                                      'Remove ${p.basename(file.path)} from device?',
                                );
                                if (ok && await file.exists()) {
                                  await file.delete();
                                  ref.invalidate(localBackupsProvider);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 22),

          AppCard(
            child: Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Offline-First Guarantee: Combo App has zero cloud servers, zero analytics, and keeps your database and files strictly on your device.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editMonthlyBudget(
    BuildContext context,
    WidgetRef ref,
    double current,
  ) async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _SettingsBudgetDialog(initialBudget: current),
    );
    if (value != null && value > 0) {
      await ref.read(settingsRepositoryProvider).setMonthlyBudget(value);
    }
  }

  Future<void> _handleCreateBackup(
    BuildContext context,
    WidgetRef ref, {
    required bool exportCopy,
  }) async {
    final passphrase = await showDialog<String>(
      context: context,
      builder: (_) => const _BackupPassphraseDialog(
        title: 'Encrypt Backup',
        subtitle:
            'Choose a passphrase (4+ chars) to protect your Vault keys inside this backup.',
        confirmLabel: 'Create Backup',
      ),
    );
    if (passphrase == null || passphrase.isEmpty || !context.mounted) return;

    try {
      final summary = await ref.read(backupServiceProvider).createLocalBackup(
            passphrase: passphrase,
            alsoExportWithPicker: exportCopy,
          );
      ref.invalidate(localBackupsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup saved (${summary.vaultItemsCount} vault items, ${summary.transactionsCount} transactions, ${summary.tasksCount} tasks)',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $e')),
        );
      }
    }
  }

  Future<void> _handleRestoreFromPicker(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final passphrase = await showDialog<String>(
      context: context,
      builder: (_) => const _BackupPassphraseDialog(
        title: 'Restore Backup',
        subtitle:
            'Enter the backup passphrase. Current local data will be replaced by the snapshot.',
        confirmLabel: 'Select File & Restore',
      ),
    );
    if (passphrase == null || passphrase.isEmpty || !context.mounted) return;

    try {
      final summary = await ref
          .read(backupServiceProvider)
          .pickAndRestoreBackup(passphrase: passphrase);
      if (summary != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Restored ${summary.vaultItemsCount} vault items, ${summary.transactionsCount} transactions, and ${summary.tasksCount} tasks.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }

  Future<void> _handleRestoreFile(
    BuildContext context,
    WidgetRef ref,
    File file,
  ) async {
    final passphrase = await showDialog<String>(
      context: context,
      builder: (_) => _BackupPassphraseDialog(
        title: 'Restore ${p.basename(file.path)}',
        subtitle:
            'Enter the passphrase for this backup. Current local data will be replaced.',
        confirmLabel: 'Restore Now',
      ),
    );
    if (passphrase == null || passphrase.isEmpty || !context.mounted) return;

    try {
      final summary = await ref
          .read(backupServiceProvider)
          .restoreFromFile(file, passphrase: passphrase);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Restored ${summary.vaultItemsCount} vault items, ${summary.transactionsCount} transactions, and ${summary.tasksCount} tasks.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }
}

class _SettingsBudgetDialog extends StatefulWidget {
  const _SettingsBudgetDialog({required this.initialBudget});
  final double initialBudget;

  @override
  State<_SettingsBudgetDialog> createState() => _SettingsBudgetDialogState();
}

class _SettingsBudgetDialogState extends State<_SettingsBudgetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialBudget.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Monthly Budget Limit'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Monthly Limit'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, double.tryParse(_controller.text.trim())),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _BackupPassphraseDialog extends StatefulWidget {
  const _BackupPassphraseDialog({
    required this.title,
    required this.subtitle,
    required this.confirmLabel,
  });

  final String title;
  final String subtitle;
  final String confirmLabel;

  @override
  State<_BackupPassphraseDialog> createState() =>
      _BackupPassphraseDialogState();
}

class _BackupPassphraseDialogState extends State<_BackupPassphraseDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.subtitle),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Backup Passphrase'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = _controller.text.trim();
            if (value.length < 4) {
              setState(() => _error = 'Enter at least 4 characters.');
              return;
            }
            Navigator.pop(context, value);
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
