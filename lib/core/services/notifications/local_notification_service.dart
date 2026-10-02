import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class LocalNotificationService {
  LocalNotificationService._();
  static final instance = LocalNotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Future<void>? _initialization;
  static const _channelId = 'bac_pro_study_reminders';
  static const _dailyId = 7001;

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      tz.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: android);
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } finally {
      _initialization = null;
    }
  }

  static tz.TZDateTime nextDailyOccurrence(
    tz.TZDateTime now,
    int hour,
    int minute,
  ) {
    if (hour < 0 || hour > 23) {
      throw ArgumentError.value(hour, 'hour', 'يجب أن تكون الساعة بين 0 و23.');
    }
    if (minute < 0 || minute > 59) {
      throw ArgumentError.value(
        minute,
        'minute',
        'يجب أن تكون الدقيقة بين 0 و59.',
      );
    }
    var next = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    return next;
  }

  Future<void> scheduleDailyStudyReminder({
    int hour = 19,
    int minute = 0,
  }) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final permissionGranted = await android?.requestNotificationsPermission();
    if (permissionGranted == false) {
      throw StateError('تم رفض إذن الإشعارات.');
    }

    await _plugin.cancel(id: _dailyId);
    final now = tz.TZDateTime.now(tz.local);
    final next = nextDailyOccurrence(now, hour, minute);
    await _plugin.zonedSchedule(
      id: _dailyId,
      title: 'وقت الدراسة',
      body: 'حافظ على هدفك اليومي وابدأ جلسة دراسة قصيرة.',
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'تذكيرات الدراسة',
          channelDescription: 'تذكيرات الدراسة اليومية في Bac Pro',
          importance: Importance.defaultImportance,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDailyStudyReminder() => _plugin.cancel(id: _dailyId);
}
