import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/tables/task_tables.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/security_service.dart';
import '../../../core/services/vault_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/viewmodel/finance_viewmodel.dart';
import '../../vault/viewmodel/vault_viewmodel.dart';
import '../viewmodel/settings_viewmodel.dart';
import 'pin_lock_screen.dart';

/// Controls which module's settings are emphasized when opening [SettingsScreen].
enum SettingsScope {
  all,
  home,
  vault,
  money,
  tasks,
}

/// Helper to navigate cleanly to a screen-specific Settings view whether inside
/// GoRouter or a standalone MaterialApp in tests.
void openScopedSettings(BuildContext context, SettingsScope scope) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.push('/settings?scope=${scope.name}');
  } else {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SettingsScreen(scope: scope)),
    );
  }
}

/// Settings screen tailored per module ([SettingsScope.home], [vault], [money], [tasks], or [all]).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    this.scope = SettingsScope.all,
  });

  final SettingsScope scope;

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

    final title = switch (scope) {
      SettingsScope.vault => 'Vault Settings',
      SettingsScope.money => 'Finance Settings',
      SettingsScope.tasks => 'Tasks Settings',
      SettingsScope.home || SettingsScope.all => 'Settings & Backup',
    };

    final showAppearanceAndBackup =
        scope == SettingsScope.all || scope == SettingsScope.home;
    final showMoney =
        scope == SettingsScope.all || scope == SettingsScope.money;
    final showVault =
        scope == SettingsScope.all || scope == SettingsScope.vault;
    final showTasks =
        scope == SettingsScope.all || scope == SettingsScope.tasks;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (scope == SettingsScope.home) ...[
            const SectionHeader(
              title: 'Module Settings',
              subtitle: 'Open tailored settings for Vault, Finances, or Tasks',
            ),
            const SizedBox(height: 8),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: const Text('Vault Settings'),
                    subtitle: const Text('PIN lock, biometrics, AES-256 & default tab'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openScopedSettings(context, SettingsScope.vault),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: const Text('Finance Settings'),
                    subtitle: const Text('Currency & default summary period'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openScopedSettings(context, SettingsScope.money),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.task_alt_outlined),
                    title: const Text('Tasks Settings'),
                    subtitle: const Text('Reminders, default view & task priority'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openScopedSettings(context, SettingsScope.tasks),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ],

          if (showAppearanceAndBackup) ...[
            const SectionHeader(
              title: 'Appearance',
              subtitle: 'Charcoal + Champagne across Light and Dark modes',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: EdgeInsets.zero,
              child: RadioGroup<ThemeMode>(
                groupValue: prefs.themeMode,
                onChanged: (mode) {
                  if (mode != null) {
                    repo.setThemeMode(mode.name);
                  }
                },
                child: Column(
                  children: [
                    _AppearanceOptionTile(
                      mode: ThemeMode.light,
                      selected: prefs.themeMode == ThemeMode.light,
                      icon: Icons.light_mode_outlined,
                      title: 'Light',
                      subtitle: 'Warm ivory surface with charcoal accents',
                      onTap: () => repo.setThemeMode(ThemeMode.light.name),
                    ),
                    const Divider(height: 1),
                    _AppearanceOptionTile(
                      mode: ThemeMode.dark,
                      selected: prefs.themeMode == ThemeMode.dark,
                      icon: Icons.dark_mode_outlined,
                      title: 'Dark',
                      subtitle: 'Deep charcoal surface with subtle champagne',
                      onTap: () => repo.setThemeMode(ThemeMode.dark.name),
                    ),
                    const Divider(height: 1),
                    _AppearanceOptionTile(
                      mode: ThemeMode.system,
                      selected: prefs.themeMode == ThemeMode.system,
                      icon: Icons.brightness_auto_outlined,
                      title: 'System Default',
                      subtitle: 'Automatically match device appearance',
                      onTap: () => repo.setThemeMode(ThemeMode.system.name),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
          ],

          if (showMoney) ...[
            const SectionHeader(
              title: 'Finance Preferences',
              subtitle: 'Display currency and default summary timeframe',
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _FinancePreferenceRow<String>(
                    icon: Icons.currency_exchange_rounded,
                    title: 'Currency',
                    subtitle: 'Selected: ${_currencyDisplayLabel(prefs.currencySymbol)}',
                    value: const [r'$', '€', '£', '₹', '¥']
                            .contains(prefs.currencySymbol)
                        ? prefs.currencySymbol
                        : '₹',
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
                  Divider(
                    height: 1,
                    indent: AppSpacing.lg,
                    endIndent: AppSpacing.lg,
                    color: context.tokens.border,
                  ),
                  _FinancePreferenceRow<FinancePeriod>(
                    icon: Icons.date_range_outlined,
                    title: 'Default Summary Period',
                    subtitle: 'Selected: ${_periodDisplayLabel(prefs.financeDefaultPeriod)}',
                    value: prefs.financeDefaultPeriod,
                    onChanged: (period) {
                      if (period != null) {
                        repo.setFinanceDefaultPeriod(period.name);
                        ref
                            .read(financeFilterProvider.notifier)
                            .setPeriod(period);
                      }
                    },
                    items: const [
                      DropdownMenuItem(
                        value: FinancePeriod.daily,
                        child: Text('Daily'),
                      ),
                      DropdownMenuItem(
                        value: FinancePeriod.weekly,
                        child: Text('Weekly'),
                      ),
                      DropdownMenuItem(
                        value: FinancePeriod.monthly,
                        child: Text('Monthly'),
                      ),
                      DropdownMenuItem(
                        value: FinancePeriod.all,
                        child: Text('All Time'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],

          if (showVault) ...[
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
                    title:
                        Text(hasPin ? 'Change Security PIN' : 'Set Security PIN'),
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
                            const SnackBar(
                              content: Text('Security PIN updated'),
                            ),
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
                    subtitle: const Text(
                      'AES-256 encryption inside app-private storage',
                    ),
                    value: prefs.encryptVaultFiles,
                    onChanged: (v) => repo.setEncryptVaultFiles(v),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.filter_list_outlined),
                    title: const Text('Default Vault Category'),
                    trailing: DropdownButton<String>(
                      value: prefs.defaultVaultView,
                      underline: const SizedBox.shrink(),
                      onChanged: (view) {
                        if (view != null) {
                          repo.setDefaultVaultView(view);
                        }
                      },
                      items: const [
                        DropdownMenuItem(value: 'all', child: Text('All')),
                        DropdownMenuItem(value: 'images', child: Text('Images')),
                        DropdownMenuItem(value: 'notes', child: Text('Notes')),
                        DropdownMenuItem(value: 'docs', child: Text('Docs')),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cleaning_services_outlined),
                    title: const Text('Clear Temporary Preview Cache'),
                    subtitle:
                        const Text('Wipe decrypted temporary media previews'),
                    onTap: () async {
                      await ref
                          .read(vaultStorageServiceProvider)
                          .clearPreviewCache();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Preview cache cleared'),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ],

          if (showTasks) ...[
            const SectionHeader(
              title: 'Tasks & Local Notifications',
              subtitle: 'Offline task deadline reminders and defaults',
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
                              title: 'Abacus Reminder Check',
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
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.calendar_today_outlined),
                    title: const Text("Start on Today's Tasks View"),
                    subtitle: const Text(
                      'Open schedule list first instead of Dashboard overview',
                    ),
                    value: prefs.taskStartInSchedule,
                    onChanged: (v) => repo.setTaskStartInSchedule(v),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('Default Task Priority'),
                    trailing: DropdownButton<TaskPriority>(
                      value: prefs.taskDefaultPriority,
                      underline: const SizedBox.shrink(),
                      onChanged: (p) {
                        if (p != null) {
                          repo.setTaskDefaultPriority(p.name);
                        }
                      },
                      items: const [
                        DropdownMenuItem(
                          value: TaskPriority.low,
                          child: Text('Low'),
                        ),
                        DropdownMenuItem(
                          value: TaskPriority.medium,
                          child: Text('Medium'),
                        ),
                        DropdownMenuItem(
                          value: TaskPriority.high,
                          child: Text('High'),
                        ),
                        DropdownMenuItem(
                          value: TaskPriority.urgent,
                          child: Text('Urgent'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ],

          if (showAppearanceAndBackup) ...[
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
                    onTap: () =>
                        _handleCreateBackup(context, ref, exportCopy: false),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.drive_file_move_outlined),
                    title: const Text('Export Backup File'),
                    subtitle:
                        const Text('Save .combobackup to Downloads or SD card'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        _handleCreateBackup(context, ref, exportCopy: true),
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
                                icon:
                                    const Icon(Icons.delete_outline, size: 18),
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
                    color: context.tokens.accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Offline-First Guarantee: Abacus has zero cloud servers, zero analytics, and keeps your database and files strictly on your device.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SectionHeader(
              title: 'General Settings & Backup',
              subtitle: 'Appearance mode and encrypted device backups',
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              onTap: () => openScopedSettings(context, SettingsScope.home),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.tokens.selected,
                        borderRadius: BorderRadius.circular(AppRadius.small),
                        border: Border.all(
                          color: context.tokens.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Icon(
                        Icons.settings_backup_restore_outlined,
                        size: 20,
                        color: context.tokens.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'General Settings & Local Backup',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: context.tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Theme mode, backup export & restore',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: context.tokens.surfaceSecondary,
                        borderRadius: BorderRadius.circular(AppRadius.small),
                      ),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _currencyDisplayLabel(String symbol) {
    return switch (symbol) {
      '₹' => '₹ (INR)',
      r'$' => r'$ (USD)',
      '€' => '€ (EUR)',
      '£' => '£ (GBP)',
      '¥' => '¥ (JPY)',
      _ => '₹ (INR)',
    };
  }

  static String _periodDisplayLabel(FinancePeriod period) {
    return switch (period) {
      FinancePeriod.daily => 'Daily',
      FinancePeriod.weekly => 'Weekly',
      FinancePeriod.monthly => 'Monthly',
      FinancePeriod.all => 'All Time',
      FinancePeriod.custom => 'Custom',
    };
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

class _FinancePreferenceRow<T> extends StatelessWidget {
  const _FinancePreferenceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 14,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: t.selected,
              borderRadius: BorderRadius.circular(AppRadius.small),
              border: Border.all(color: t.border),
            ),
            child: Icon(icon, size: 19, color: t.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: t.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: t.surfaceSecondary,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: t.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                dropdownColor: t.surface,
                isDense: true,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: t.textSecondary,
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
                onChanged: onChanged,
                items: items,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceOptionTile extends StatelessWidget {
  const _AppearanceOptionTile({
    required this.mode,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final ThemeMode mode;
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: selected ? t.selected.withValues(alpha: 0.55) : Colors.transparent,
      child: ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: selected ? t.selected : t.surfaceSecondary,
            borderRadius: BorderRadius.circular(AppRadius.small),
            border: Border.all(
              color: selected ? t.accent : t.border,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: selected ? t.primary : t.secondary,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: t.textPrimary,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: Radio<ThemeMode>(value: mode),
        onTap: onTap,
      ),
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
