import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'app_store.dart';

class Nudge {
  const Nudge(this.minute, this.title, this.body, [this.weekday]);
  final int minute;
  final String title, body;

  /// null là mỗi ngày.
  final int? weekday;
}

/// Mỗi ngày trong tuần một câu, bắt đầu từ thứ Hai.
const _trainLines = [
  ('How is your body today?', 'Two taps, then a session made for today.'),
  ('Five minutes is enough', 'A short session keeps your muscles lit.'),
  ('Which muscle is dark?', 'Open your body map and light one up.'),
  ('Tired today?', 'Tell Limbry. You get an easier session, not a guilty feeling.'),
  ('Time to move', 'Finish the working week with ten good minutes.'),
  ('A little weekend energy', 'Walk, play, dance or train. Everything you log counts.'),
  ('Before the new week', 'See what is about to fade and give it a few minutes.'),
];

/// Danh sách nhắc lặp lại. iOS giữ tối đa 64 thông báo chờ, ở đây nhiều nhất là 31.
List<Nudge> planNudges(ReminderPrefs p) => [
      if (p.train)
        for (final (i, (title, body)) in _trainLines.indexed) Nudge(p.trainAt, title, body, i + 1),
      if (p.report) const Nudge(9 * 60, 'Your body report is ready', 'See which muscles lit up last week and what comes next.', DateTime.monday),
      if (p.water)
        for (final h in [10, 14, 17]) Nudge(h * 60, 'Water break', 'A glass now, and log it in Limbry.'),
      if (p.breaks)
        for (var d = 1; d <= 5; d++)
          for (final m in [630, 690, 870, 930]) Nudge(m, 'Stand up for two minutes', 'Roll your shoulders, look far away, walk a little.', d),
    ];

/// Thông báo cục bộ, không cần máy chủ.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  int _generation = 0;
  Future<void> _queue = Future.value();

  Future<void> init() async {
    if (_ready || kIsWeb) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Không hỏi quyền lúc mở app; chỉ hỏi khi người dùng bật nhắc.
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return true;
    await init();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true, badge: true) ?? false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> apply(ReminderPrefs prefs) {
    if (kIsWeb) return Future.value();
    final mine = ++_generation, list = planNudges(prefs);
    return _queue = _queue.then((_) async {
      if (mine != _generation) return;
      await init();
      try {
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (e) {
        debugPrint('Timezone: $e');
      }
      await _plugin.cancelAll();
      final now = tz.TZDateTime.now(tz.local);
      for (final (i, n) in list.indexed) {
        if (mine != _generation) return;
        var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, n.minute ~/ 60, n.minute % 60);
        while (!at.isAfter(now) || (n.weekday != null && at.weekday != n.weekday)) {
          at = tz.TZDateTime(tz.local, at.year, at.month, at.day + 1, at.hour, at.minute);
        }
        await _plugin.zonedSchedule(
          id: i + 1,
          title: n.title,
          body: n.body,
          scheduledDate: at,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('limbry', 'Reminders', channelDescription: 'Workout, water and break reminders you turned on'),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: n.weekday == null ? DateTimeComponents.time : DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }).catchError((Object e) => debugPrint('Reminders: $e'));
  }
}
