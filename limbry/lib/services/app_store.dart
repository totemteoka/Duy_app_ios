import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/badges.dart';
import '../models/body_today.dart';
import '../models/exercises.dart';
import '../models/profile.dart';
import '../models/paths.dart';
import '../models/workouts.dart';

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime weekStart(DateTime d) => addDays(d, 1 - d.weekday);

/// Một buổi đã tập, từ bài tập trong app hoặc môn thể thao tự ghi.
class Session {
  const Session(this.id, this.name, this.minutes, this.kcal, [this.moves = const []]);
  final String id, name;
  final int minutes, kcal;

  /// Động tác đã làm, để biết cơ nào được tập. Buổi thể thao và buổi cũ thì trống.
  final List<String> moves;

  List<Object> toJson() => [id, name, minutes, kcal, if (moves.isNotEmpty) moves];
  static Session fromJson(List j) => Session(j[0] as String, j[1] as String, (j[2] as num).toInt(), (j[3] as num).toInt(), j.length > 4 ? (j[4] as List).cast<String>() : const []);
}

class DayLog {
  final sessions = <Session>[];
  final food = <Portion, int>{};
  final habits = <String>{};
  int water = 0;
  double? kg;

  /// Câu trả lời của mục "Body today".
  Feel? feel;

  Map<String, dynamic> toJson() => {
        if (sessions.isNotEmpty) 's': [for (final s in sessions) s.toJson()],
        if (food.isNotEmpty) 'f': {for (final e in food.entries) e.key.name: e.value},
        if (habits.isNotEmpty) 'h': habits.toList(),
        if (water > 0) 'w': water,
        'kg': ?kg,
        'c': ?feel?.toJson(),
      };

  static DayLog fromJson(Map<String, dynamic> j) {
    final d = DayLog()
      ..water = (j['w'] as num?)?.toInt() ?? 0
      ..kg = (j['kg'] as num?)?.toDouble()
      ..feel = j['c'] is List ? Feel.fromJson(j['c'] as List) : null;
    for (final s in j['s'] as List? ?? const []) {
      d.sessions.add(Session.fromJson(s as List));
    }
    (j['f'] as Map? ?? const {}).forEach((k, v) {
      final p = Portion.values.asNameMap()[k];
      if (p != null) d.food[p] = (v as num).toInt();
    });
    d.habits.addAll((j['h'] as List? ?? const []).cast<String>());
    return d;
  }
}

/// Bài tập tự ghép (PRO).
class CustomWorkout {
  CustomWorkout(this.id, this.name, this.steps, this.rounds);
  final String id;
  final String name;
  final List<Step> steps;
  final int rounds;

  Workout get workout => Workout(id, name, 'My workout', steps, rounds: rounds);
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'rounds': rounds, 'steps': [for (final s in steps) [s.id, s.work, s.rest]],
      };
  static CustomWorkout fromJson(Map<String, dynamic> j) => CustomWorkout(j['id'] as String, j['name'] as String, [
        for (final s in j['steps'] as List) Step(s[0] as String, (s[1] as num).toInt(), (s[2] as num).toInt()),
      ], (j['rounds'] as num).toInt());
}

/// Lịch nhắc. Giờ lưu bằng số phút trong ngày.
class ReminderPrefs {
  bool train = false, water = false, breaks = false, report = false;
  int trainAt = 18 * 60;

  Map<String, dynamic> toJson() => {'train': train, 'water': water, 'breaks': breaks, 'report': report, 'at': trainAt};
  void read(Map<String, dynamic> j) {
    train = j['train'] == true;
    water = j['water'] == true;
    breaks = j['breaks'] == true;
    report = j['report'] == true;
    trainAt = ((j['at'] as num?)?.toInt() ?? 18 * 60).clamp(0, 1439);
  }
}

/// Toàn bộ dữ liệu của người dùng, chỉ nằm trên máy.
class AppStore extends ChangeNotifier {
  AppStore({DateTime Function()? clock, this.schedule}) : _clock = clock ?? DateTime.now;
  final DateTime Function() _clock;

  /// Đặt lại thông báo khi lịch nhắc đổi. Trong test để trống.
  final Future<void> Function(ReminderPrefs)? schedule;

  static const _key = 'limbry_v1';
  Profile profile = Profile();
  bool onboarded = false, sound = true;
  final reminders = ReminderPrefs();
  final custom = <CustomWorkout>[];
  String? planId;
  int planDone = 0;
  int bestQuiz = 0;
  int breaths = 0;

  /// Độ sáng cao nhất từng đạt và tuần đã mở báo cáo gần nhất.
  int bestLit = 0;
  String? reportSeen;
  final guidesRead = <String>{};

  /// Điểm cao nhất của câu đố sau mỗi bài đọc.
  final quizBest = <String, int>{};

  /// Lộ trình 7 ngày đang theo, các việc đã xong ("0r" là đọc bài ngày đầu) và ngày vừa xong gần nhất.
  String? pathId;
  final _ways = <String, Set<String>>{};
  String? _wayDate;

  /// Kết quả tự kiểm tra thể lực, cũ trước mới sau: mã bài -> [(ngày, giá trị)].
  final checks = <String, List<(String, int)>>{};
  final _days = <String, DayLog>{};
  Future<void> _saving = Future.value();

  DateTime get now => _clock();
  DayLog day(DateTime d) => _days[dayKey(d)] ?? DayLog();
  DayLog get today => day(now);
  DayLog _edit(DateTime d) => _days.putIfAbsent(dayKey(d), DayLog.new);

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      profile = Profile.fromJson(j['profile'] as Map<String, dynamic>? ?? {});
      onboarded = j['onboarded'] == true;
      sound = j['sound'] != false;
      reminders.read(j['reminders'] as Map<String, dynamic>? ?? {});
      planId = planOf(j['plan'] as String?)?.id;
      planDone = (j['planDone'] as num?)?.toInt() ?? 0;
      bestQuiz = (j['quiz'] as num?)?.toInt() ?? 0;
      breaths = (j['breaths'] as num?)?.toInt() ?? 0;
      bestLit = (j['lit'] as num?)?.toInt() ?? 0;
      reportSeen = j['report'] as String?;
      guidesRead.addAll((j['read'] as List? ?? const []).cast<String>());
      (j['guideQuiz'] as Map? ?? const {}).forEach((k, v) => quizBest[k as String] = (v as num).toInt());
      (j['ways'] as Map? ?? const {}).forEach((k, v) => _ways[k as String] = {...(v as List).cast<String>()});
      pathId = pathOf(j['path'] as String?)?.id;
      _wayDate = j['wayDate'] as String?;
      (j['checks'] as Map? ?? const {}).forEach((k, v) => checks[k as String] = [for (final x in v as List) (x[0] as String, (x[1] as num).toInt())]);
      for (final c in j['custom'] as List? ?? const []) {
        final w = CustomWorkout.fromJson(c as Map<String, dynamic>);
        if (w.steps.isNotEmpty && w.steps.every((s) => exercises.any((e) => e.id == s.id))) custom.add(w);
      }
      (j['days'] as Map<String, dynamic>? ?? {}).forEach((k, v) => _days[k] = DayLog.fromJson(v as Map<String, dynamic>));
    } catch (e) {
      debugPrint('AppStore load: $e');
    }
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'profile': profile.toJson(), 'onboarded': onboarded, 'sound': sound, 'reminders': reminders.toJson(), 'plan': planId,
        'planDone': planDone, 'quiz': bestQuiz, 'custom': [for (final c in custom) c.toJson()],
        'guideQuiz': quizBest, 'ways': {for (final e in _ways.entries) e.key: e.value.toList()}, 'path': pathId, 'wayDate': _wayDate,
        'breaths': breaths, 'lit': bestLit, 'report': reportSeen, 'read': guidesRead.toList(), 'checks': {for (final e in checks.entries) e.key: [for (final x in e.value) [x.$1, x.$2]]},
        'days': {for (final e in _days.entries) e.key: e.value.toJson()},
      };

  /// Các lần ghi xếp hàng để bản cũ không đè lên bản mới.
  Future<void> save() {
    notifyListeners();
    final text = jsonEncode(toJson());
    return _saving = _saving.then((_) async => (await SharedPreferences.getInstance()).setString(_key, text));
  }

  Future<void> erase() async {
    _days.clear();
    custom.clear();
    profile = Profile();
    reminders.read({});
    onboarded = false;
    planId = null;
    planDone = bestQuiz = breaths = bestLit = 0;
    reportSeen = null;
    guidesRead.clear();
    quizBest.clear();
    _ways.clear();
    pathId = _wayDate = null;
    checks.clear();
    await save();
    await schedule?.call(reminders);
  }

  Future<void> setReminders(void Function(ReminderPrefs) change) async {
    change(reminders);
    await save();
    await schedule?.call(reminders);
  }

  // Tập luyện
  int kcalFor(double met, num minutes) => (met * profile.kg * minutes / 60).round();

  int kcalOf(Workout w, int rounds) => (rounds *
          w.steps.fold<double>(0, (s, e) => s + (exerciseOf(e.id).met * e.work + 1.5 * e.rest) * profile.kg / 3600))
      .round();

  Future<void> addSession(Session s) {
    _edit(now).sessions.add(s);
    final lit = BodyState(this, now).percent;
    if (lit > bestLit) bestLit = lit;
    return save();
  }

  Future<void> removeSession(Session s) {
    today.sessions.remove(s);
    return save();
  }

  static const _dare = 'dare';
  bool get dareDone => today.habits.contains(_dare);
  Future<void> toggleDare() => toggleHabit(_dare);

  // Số liệu cho huy hiệu
  Iterable<Session> get _allSessions => _days.values.expand((d) => d.sessions);
  int get totalSessions => _allSessions.length;
  int get totalMinutes => _allSessions.fold(0, (s, e) => s + e.minutes);
  Set<String> get sessionIds => {for (final s in _allSessions) s.id};
  int get bestHabitDay => _days.values.fold(0, (m, d) => habitCount(d.habits) > m ? habitCount(d.habits) : m);
  int get waterDays => _days.values.where((d) => d.water > 0).length;
  int get feelDays => _days.values.where((d) => d.feel != null).length;
  int get dareDays => _days.values.where((d) => d.habits.contains(_dare)).length;

  /// Câu trả lời gần nhất, để hôm sau khỏi chọn lại thời gian và dụng cụ.
  Feel get lastFeel {
    for (var i = 0; i < 30; i++) {
      if (day(addDays(now, -i)).feel case final Feel f) return i == 0 ? f : Feel(minutes: f.minutes, weights: f.weights, jumps: f.jumps);
    }
    return const Feel();
  }

  Future<void> setFeel(Feel f) {
    _edit(now).feel = f;
    return save();
  }

  Future<void> breathed() {
    breaths++;
    return save();
  }

  Future<void> markRead(String id) async {
    if (guidesRead.add(id)) await save();
  }

  Future<void> quizzed(String id, int score) async {
    if (score <= (quizBest[id] ?? -1)) return;
    quizBest[id] = score;
    await save();
  }

  // Lộ trình 7 ngày. Người dưới 18 không thấy lộ trình dành cho cặp đôi, kể cả khi đổi tuổi giữa chừng.
  LearnPath? get path => pathsFor(profile.minor).where((p) => p.id == pathId).firstOrNull;
  bool taskDone(String id, int d, Task t) => _ways[id]?.contains('$d${t.code}') ?? false;
  bool pathDayDone(LearnPath p, int d) => p.days[d].tasks.every((t) => taskDone(p.id, d, t));
  int pathDaysDone(LearnPath p) => [for (var d = 0; d < p.days.length; d++) if (pathDayDone(p, d)) d].length;
  int get pathsFinished => paths.where((p) => pathDaysDone(p) == p.days.length).length;

  /// Ngày đầu tiên còn việc, null là đã xong cả lộ trình.
  int? pathNext(LearnPath p) => [for (var d = 0; d < p.days.length; d++) if (!pathDayDone(p, d)) d].firstOrNull;

  /// Hôm nay đã xong một ngày của lộ trình thì nghỉ, mai mới gợi ý ngày kế.
  bool get pathRestToday => _wayDate == dayKey(now);

  Future<void> startPath(String? id) {
    pathId = id;
    return save();
  }

  Future<void> restartPath(String id) {
    _ways.remove(id);
    if (id == pathId) _wayDate = null;
    return save();
  }

  void _mark(LearnPath p, int d, Task t, bool done) {
    final set = _ways.putIfAbsent(p.id, () => {}), was = pathDayDone(p, d);
    done ? set.add('$d${t.code}') : set.remove('$d${t.code}');
    if (p.id != pathId) return;
    if (!was && pathDayDone(p, d)) {
      _wayDate = dayKey(now);
    } else if (!done && _wayDate == dayKey(now)) {
      _wayDate = null;
    }
  }

  Future<void> toggleTask(String id, int d, Task t) {
    _mark(pathOf(id)!, d, t, !taskDone(id, d, t));
    return save();
  }

  /// Tập xong buổi của lộ trình thì tự đánh dấu.
  void _markSession(String id) {
    final m = RegExp(r'^way_(\w+)_(\d)$').firstMatch(id);
    final p = pathOf(m?[1]);
    if (p != null) _mark(p, int.parse(m![2]!), Task.move, true);
  }

  /// Mỗi ngày giữ một kết quả cho mỗi bài, lần sau đè lần trước.
  Future<void> addCheck(String id, int value) {
    final l = checks.putIfAbsent(id, () => []), k = dayKey(now);
    l.removeWhere((x) => x.$1 == k);
    l.add((k, value));
    return save();
  }

  bool get trainedToday => today.sessions.isNotEmpty;

  /// Số ngày có tập trong tuần chứa [d] (tuần bắt đầu thứ Hai).
  int activeDays(DateTime d) {
    final m = weekStart(d);
    return [for (var i = 0; i < 7; i++) if (day(addDays(m, i)).sessions.isNotEmpty) i].length;
  }

  int weekMinutes(DateTime d) {
    final m = weekStart(d);
    return [for (var i = 0; i < 7; i++) ...day(addDays(m, i)).sessions].fold(0, (s, e) => s + e.minutes);
  }

  /// Số tuần liên tiếp đạt mục tiêu. Tuần này chưa đạt thì chưa tính, nhưng không làm mất chuỗi.
  int get weekStreak {
    var n = activeDays(now) >= profile.weekly ? 1 : 0;
    for (var i = 1; activeDays(addDays(now, -7 * i)) >= profile.weekly; i++) {
      n++;
    }
    return n;
  }

  // Kế hoạch 4 tuần: đi theo thứ tự buổi, lỡ một ngày thì không bị mất gì.
  Plan? get plan => planOf(planId);
  int? get planDay {
    final p = plan;
    if (p == null) return null;
    var seen = 0;
    for (var i = 0; i < p.days; i++) {
      if (p.day(i) == null) continue;
      if (seen++ == planDone) return i;
    }
    return null;
  }

  Future<void> startPlan(String? id) {
    planId = id;
    planDone = 0;
    return save();
  }

  /// Buổi tập đúng với buổi đang chờ của kế hoạch thì kế hoạch tiến thêm một bước.
  Future<void> finishWorkout(Workout w, int rounds, int seconds, {bool whole = true, double part = 1}) {
    final i = planDay;
    if (whole) _markSession(w.id);
    if (whole && i != null && plan!.day(i)!.$1.id == w.id) planDone++;
    return addSession(Session(w.id, w.name, (seconds / 60).round().clamp(1, 600), (kcalOf(w, rounds) * part).round(),
        {for (final x in w.steps.take((w.steps.length * rounds * part).ceil())) x.id}.toList()));
  }

  Future<void> addCustom(CustomWorkout w) {
    custom.removeWhere((c) => c.id == w.id);
    custom.add(w);
    return save();
  }

  Future<void> removeCustom(String id) {
    custom.removeWhere((c) => c.id == id);
    return save();
  }

  // Ăn uống và sinh hoạt
  Future<void> setFood(Portion p, int n) {
    final f = _edit(now).food;
    n <= 0 ? f.remove(p) : f[p] = n;
    return save();
  }

  Future<void> setWater(int n) {
    _edit(now).water = n.clamp(0, 30);
    return save();
  }

  Future<void> toggleHabit(String id) {
    final h = _edit(now).habits;
    if (!h.remove(id)) h.add(id);
    return save();
  }

  Future<void> setWeight(double kg) {
    _edit(now).kg = kg;
    profile.kg = kg;
    return save();
  }

  /// Cân nặng đã ghi, cũ trước mới sau.
  List<(DateTime, double)> weights(int days) => [
        for (var i = days - 1; i >= 0; i--)
          if (day(addDays(now, -i)).kg case final double kg) (addDays(now, -i), kg),
      ];

  Future<void> scored(int n) async {
    if (n <= bestQuiz) return;
    bestQuiz = n;
    await save();
  }

  Future<void> update(void Function() change) {
    change();
    return save();
  }
}
