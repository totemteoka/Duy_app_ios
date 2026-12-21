import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dữ liệu giữ chân người dùng: chuỗi ngày mở app, lá tarot hôm nay đã lật chưa,
/// lượt trải bài miễn phí, giờ nhắc hằng ngày.
class EngagementService extends ChangeNotifier {
  late SharedPreferences _prefs;

  int streak = 0;
  int bestStreak = 0;
  String? _lastVisit;
  String? _tarotRevealed;
  int freeSpreadsUsed = 0;

  /// Số lượt trải bài 3 lá được thử miễn phí.
  static const freeSpreads = 1;

  bool reminderOn = false;
  int reminderHour = 8;
  int reminderMinute = 0;
  bool reminderPromptDismissed = false;

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    streak = _prefs.getInt('streak') ?? 0;
    bestStreak = _prefs.getInt('bestStreak') ?? 0;
    _lastVisit = _prefs.getString('lastVisit');
    _tarotRevealed = _prefs.getString('tarotRevealed');
    freeSpreadsUsed = _prefs.getInt('freeSpreadsUsed') ?? 0;
    reminderOn = _prefs.getBool('reminderOn') ?? false;
    reminderHour = _prefs.getInt('reminderHour') ?? 8;
    reminderMinute = _prefs.getInt('reminderMinute') ?? 0;
    reminderPromptDismissed = _prefs.getBool('reminderPromptDismissed') ?? false;
    await recordVisit();
  }

  /// Gọi khi mở app (và khi app quay lại từ nền).
  Future<void> recordVisit() async {
    final now = DateTime.now();
    final today = _key(now);
    if (_lastVisit == today) return;
    final yesterday = _key(now.subtract(const Duration(days: 1)));
    streak = _lastVisit == yesterday ? streak + 1 : 1;
    if (streak > bestStreak) bestStreak = streak;
    _lastVisit = today;
    await _prefs.setInt('streak', streak);
    await _prefs.setInt('bestStreak', bestStreak);
    await _prefs.setString('lastVisit', today);
    notifyListeners();
  }

  bool get tarotRevealedToday => _tarotRevealed == _key(DateTime.now());

  Future<void> revealTarot() async {
    _tarotRevealed = _key(DateTime.now());
    await _prefs.setString('tarotRevealed', _tarotRevealed!);
    notifyListeners();
  }

  bool get hasFreeSpread => freeSpreadsUsed < freeSpreads;

  Future<void> useFreeSpread() async {
    freeSpreadsUsed++;
    await _prefs.setInt('freeSpreadsUsed', freeSpreadsUsed);
    notifyListeners();
  }

  Future<void> setReminder({required bool on, int? hour, int? minute}) async {
    reminderOn = on;
    if (hour != null) reminderHour = hour;
    if (minute != null) reminderMinute = minute;
    reminderPromptDismissed = true;
    await _prefs.setBool('reminderOn', on);
    await _prefs.setInt('reminderHour', reminderHour);
    await _prefs.setInt('reminderMinute', reminderMinute);
    await _prefs.setBool('reminderPromptDismissed', true);
    notifyListeners();
  }

  Future<void> dismissReminderPrompt() async {
    reminderPromptDismissed = true;
    await _prefs.setBool('reminderPromptDismissed', true);
    notifyListeners();
  }
}
