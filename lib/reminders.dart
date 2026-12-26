import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// The phone's own notifications, at 09:00 on the day before a feast. The web has none.
class Reminders {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  late final Future<void> _ready = _start();

  static DateTime timeFor(DateTime feast) => DateTime(feast.year, feast.month, feast.day - 1, 9);

  /// The same for a feast in every run of the app, so that a notification can be found again: 2027-10-26 is 20271026.
  static int _id(String day) => int.parse(day.replaceAll('-', ''));

  IOSFlutterLocalNotificationsPlugin? get _iPhone => _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for no permission: [ask] does, once the visitor wants a reminder.
  Future<void> _start() async {
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(requestAlertPermission: false, requestSoundPermission: false, requestBadgePermission: false),
    ));
  }

  /// Whether the phone lets notifications through. The phone shows its question only the first time; later it answers by itself.
  Future<bool> ask() async {
    await _ready;
    return await _iPhone?.requestPermissions(alert: true, sound: true) ?? await _android?.requestNotificationsPermission() ?? true;
  }

  Future<bool> _allowed() async {
    await _ready;
    return (await _iPhone?.checkPermissions())?.isEnabled ?? await _android?.areNotificationsEnabled() ?? true;
  }

  /// [day] is the feast's date as `yyyy-mm-dd`. One already set for that day is replaced.
  Future<void> set(String day, {required String title, required String body}) async {
    await _ready;
    // The moment is what counts, whatever zone it is written in: 09:00 on the phone's own clock.
    await _plugin.zonedSchedule(_id(day), title, body, tz.TZDateTime.from(timeFor(DateTime.parse(day)), tz.UTC),
      NotificationDetails(
        android: AndroidNotificationDetails('saint_channel', title, importance: Importance.max, priority: Priority.high),
        iOS: const DarwinNotificationDetails(),
      ),
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      // To the minute would need one more permission on Android; this may come a little later
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
  }

  Future<void> cancel(String day) async {
    await _ready;
    await _plugin.cancel(_id(day));
  }

  /// Sets the coming ones anew: the phone may have changed time zone, or have come from a backup without its notifications.
  Future<void> renew(Map<String, String> bodies, {required String title}) async {
    if (kIsWeb || bodies.isEmpty || !await _allowed()) return;
    for (final MapEntry(key: day, value: body) in bodies.entries) {
      await set(day, title: title, body: body);
    }
  }
}
