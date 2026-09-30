import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/services/notifications/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    developer.log(
      'Unhandled Flutter error',
      name: 'bac_pro',
      error: details.exception,
      stackTrace: details.stack,
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    developer.log(
      'Unhandled platform error',
      name: 'bac_pro',
      error: error,
      stackTrace: stack,
    );
    return true;
  };
  try {
    await LocalNotificationService.instance.initialize();
  } catch (_) {
    // Notification support must never prevent the offline study app from starting.
  }
  runZonedGuarded(
    () => runApp(const ProviderScope(child: BacProApp())),
    (error, stack) => developer.log(
      'Unhandled zone error',
      name: 'bac_pro',
      error: error,
      stackTrace: stack,
    ),
  );
}
