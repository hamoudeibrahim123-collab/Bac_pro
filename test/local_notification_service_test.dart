import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/notifications/local_notification_service.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Algiers'));
  });

  test('next daily reminder stays today when its time is still ahead', () {
    final now = tz.TZDateTime(tz.local, 2026, 10, 2, 18, 30);
    final next = LocalNotificationService.nextDailyOccurrence(now, 19, 0);

    expect(next.year, 2026);
    expect(next.month, 10);
    expect(next.day, 2);
    expect(next.hour, 19);
    expect(next.minute, 0);
  });

  test('next daily reminder rolls to tomorrow after the scheduled time', () {
    final now = tz.TZDateTime(tz.local, 2026, 10, 2, 19, 0);
    final next = LocalNotificationService.nextDailyOccurrence(now, 19, 0);

    expect(next, tz.TZDateTime(tz.local, 2026, 10, 3, 19, 0));
  });

  test('rejects invalid reminder time', () {
    final now = tz.TZDateTime(tz.local, 2026, 10, 2, 18);
    expect(
      () => LocalNotificationService.nextDailyOccurrence(now, 24, 0),
      throwsArgumentError,
    );
    expect(
      () => LocalNotificationService.nextDailyOccurrence(now, 19, 60),
      throwsArgumentError,
    );
  });
}
