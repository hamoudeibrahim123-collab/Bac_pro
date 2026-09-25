import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/services/notifications/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await LocalNotificationService.instance.initialize();
  } catch (_) {
    // Notification support must never prevent the offline study app from starting.
  }
  runApp(const ProviderScope(child: BacProApp()));
}
