import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_planner.dart';

/// Thông báo nhắc bỏ heo (thông báo cục bộ, không cần server).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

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
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// Hỏi quyền gửi thông báo. Trả về false nếu người dùng từ chối.
  Future<bool> requestPermission() async {
    await init();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true, badge: true) ?? false;
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? true;
    return false;
  }

  /// Thay toàn bộ lịch nhắc. Gọi liên tiếp thì chỉ lần cuối được đặt đủ.
  Future<void> replaceAll(List<Reminder> list) {
    final mine = ++_generation;
    return _queue = _queue.then((_) async {
      if (mine != _generation) return;
      await init();
      try {
        // Lấy lại mỗi lần vì người dùng có thể vừa bay sang múi giờ khác.
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (e) {
        debugPrint('Timezone: $e');
      }
      await _plugin.cancelAll();
      for (final (i, r) in list.indexed) {
        if (mine != _generation) return;
        await _plugin.zonedSchedule(
          id: i + 1,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime(
              tz.local, r.at.year, r.at.month, r.at.day, r.at.hour, r.at.minute),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('feed_piggy', 'Daily reminder',
                channelDescription: 'A daily reminder to feed your piggy bank'),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }).catchError((Object e) => debugPrint('Reminders: $e'));
  }
}
