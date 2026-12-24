import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Lần nhắc kế tiếp: đúng thứ [weekday] (1 là thứ Hai) và đúng giờ, luôn ở tương lai.
DateTime nextWeekly(DateTime now, int weekday, int hour, int minute) {
  final ahead = (weekday - now.weekday) % 7;
  final d = DateTime(now.year, now.month, now.day + ahead, hour, minute);
  return d.isAfter(now) ? d : DateTime(d.year, d.month, d.day + 7, hour, minute);
}

/// Nhắc dọn hằng tuần bằng thông báo cục bộ, không cần server.
class ReminderService extends ChangeNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool on = false;
  int weekday = DateTime.sunday, hour = 10, minute = 0;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    on = p.getBool('remindOn') ?? false;
    weekday = p.getInt('remindDay') ?? DateTime.sunday;
    hour = p.getInt('remindHour') ?? 10;
    minute = p.getInt('remindMinute') ?? 0;
    notifyListeners();
  }

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    // Không hỏi quyền lúc mở app; chỉ hỏi khi người dùng bật nhắc.
    await _plugin.initialize(
        settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_notify'),
            iOS: DarwinInitializationSettings(
                requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false)));
    _ready = true;
  }

  /// Trả về false nếu người dùng không cho gửi thông báo.
  Future<bool> set({bool? on, int? weekday, int? hour, int? minute}) async {
    if (on == true && !this.on) {
      await _init();
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final ok = ios != null
          ? await ios.requestPermissions(alert: true, sound: true)
          : await android?.requestNotificationsPermission();
      if (ok != true) return false;
    }
    this.on = on ?? this.on;
    this.weekday = weekday ?? this.weekday;
    this.hour = hour ?? this.hour;
    this.minute = minute ?? this.minute;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('remindOn', this.on);
    await p.setInt('remindDay', this.weekday);
    await p.setInt('remindHour', this.hour);
    await p.setInt('remindMinute', this.minute);
    await _schedule();
    return true;
  }

  Future<void> _schedule() async {
    await _init();
    await _plugin.cancelAll();
    if (!on) return;
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (e) {
      debugPrint('Timezone: $e');
    }
    final at = nextWeekly(DateTime.now(), weekday, hour, minute);
    await _plugin.zonedSchedule(
      id: 1,
      title: 'Time for a quick tidy',
      body: 'A few swipes keep your storage under control.',
      scheduledDate: tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute),
      notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('weekly', 'Weekly reminder',
              channelDescription: 'A weekly reminder to tidy your storage'),
          iOS: DarwinNotificationDetails()),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }
}
