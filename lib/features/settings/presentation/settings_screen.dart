import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/services/security_service.dart';
import '../../../core/services/vault_storage_service.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../vault/viewmodel/vault_viewmodel.dart';
import '../viewmodel/settings_viewmodel.dart';
import 'pin_lock_screen.dart';

/// Settings screen managing Appearance, Security (PIN/Biometrics/Encryption),
/// Local Notifications, and Backup & Restore (Phase 8).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final repo = ref.read(settingsRepositoryProvider);
    final security = ref.read(securityServiceProvider);
    final hasPinAsync = ref.watch(hasPinConfiguredProvider);
    final biometricAvailableAsync = ref.watch(biometricAvailableProvider);

    final hasPin = hasPinAsync.value ?? false;
    final biometricSupported = biometricAvailableAsync.value ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Privacy')),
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
                    value: prefs.currencySymbol,
                    underline: const SizedBox.shrink(),
                    onChanged: (symbol) {
                      if (symbol != null) {
                        repo.setCurrencySymbol(symbol);
                      }
                    },
                    items: const [
                      DropdownMenuItem(value: r'$', child: Text(r'$ (USD)')),
                      DropdownMenuItem(value: '€', child: Text('€ (EUR)')),
                      DropdownMenuItem(value: '£', child: Text('£ (GBP)')),
                      DropdownMenuItem(value: '₹', child: Text('₹ (INR)')),
                      DropdownMenuItem(value: '¥', child: Text('¥ (JPY)')),
                    ],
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
                    hasPin ? 'PIN stored with salted SHA-256 hash' : 'Not configured',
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
                  subtitle: const Text('AES-256 encryption inside app-private storage'),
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
}
