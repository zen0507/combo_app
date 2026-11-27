import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await pdfrxFlutterInitialize();
  } catch (e) {
    debugPrint('Pdfrx initialization deferred: $e');
  }

  final container = ProviderContainer();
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
