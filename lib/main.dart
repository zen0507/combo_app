import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/services/notification_service.dart';
import 'features/settings/viewmodel/settings_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await pdfrxFlutterInitialize();
  } catch (e) {
    debugPrint('Pdfrx initialization deferred: $e');
  }

  // Load persisted appearance and app settings before first frame to avoid startup theme flash.
  AppPreferencesState initialPrefs = const AppPreferencesState();
  try {
    final bootstrapDb = AppDatabase();
    final map = await bootstrapDb.settingsDao.getAllSettings();
    initialPrefs = AppPreferencesState.fromMap(map);
    await bootstrapDb.close();
  } catch (e) {
    debugPrint('Settings preload deferred: $e');
  }

  final container = ProviderContainer(
    overrides: [
      initialPreferencesProvider.overrideWithValue(initialPrefs),
    ],
  );
  try {
    await container.read(notificationServiceProvider).initialize();
  } catch (e) {
    debugPrint('Notification initialization deferred: $e');
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const ComboApp(),
    ),
  );
}
