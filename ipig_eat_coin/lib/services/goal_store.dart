import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/awards.dart';
import '../models/goal.dart';
import '../models/recurring.dart';
import 'notification_service.dart';
import 'photo_store.dart';
import 'reminder_planner.dart';
import 'spend_store.dart';
import 'world_store.dart';

/// Toàn bộ heo và cài đặt nhắc, lưu trên máy.
class GoalStore extends ChangeNotifier {
  GoalStore({DateTime Function()? clock, this.schedule}) : now = clock ?? DateTime.now {
    spend.addListener(() {
      _checkAwards();
      if (_planTag() != _planned) refreshReminders();
    });
    world.addListener(_checkAwards);
  }

  static const _key = 'goals_v1', _badKey = 'goals_v1_unreadable';

  final DateTime Function() now;

  /// Thay được để test không cần plugin thông báo.
  final Future<void> Function(List<Reminder>)? schedule;

  /// Sổ chi tiêu đi cùng: chung đồng hồ, chung nút xóa hết, và có huy hiệu riêng.
  late final SpendStore spend = SpendStore(now);

  /// Phòng của heo, nhiệm vụ và bài học.
  late final WorldStore world = WorldStore(now);

  /// Huy hiệu đã đạt và ngày đạt. Lưu riêng để xóa heo không làm mất huy hiệu.
  Map<String, DateTime> awards = {};
  int _feedDays = 0;

  /// Lịch nhắc đang đặt ứng với những món chờ và hóa đơn nào.
  String _planned = '';
  String _planTag() => [
        for (final w in spend.wishes) w.id,
        for (final b in spend.bills) '${b.id}${b.name}${b.plan.next}${b.plan.amount}',
        for (final d in spend.debts) '${d.id}${d.name}${d.payment}${d.dueDay}${d.paidIn}${d.paid}${d.balance == 0}',
      ].join('|');
  final List<Award> _fresh = [];
  bool lockOn = false;

  /// Số ngày đã cho ăn, không giảm khi xóa heo.
  int get feedDays => _feedDays;
  int get level => levelFor(_feedDays);

  /// Các huy hiệu vừa đạt mà chưa báo; gọi xong là hết.
  List<Award> takeFreshAwards() {
    final out = [..._fresh];
    _fresh.clear();
    return out;
  }

  List<Goal> _goals = [];
  String? _selectedId;
  bool reminderOn = false;
  int reminderHour = 8; // bản cũ cũng nhắc lúc 8 giờ sáng
  int reminderMinute = 0;
  int _lastId = 0;

  List<Goal> get active => [for (final g in _goals) if (g.finishedAt == null) g];
  List<Goal> get finished => [for (final g in _goals) if (g.finishedAt != null) g]
    ..sort((a, b) => b.finishedAt!.compareTo(a.finishedAt!));

  Goal? get selected {
    final a = active;
    return a.where((g) => g.id == _selectedId).firstOrNull ?? a.firstOrNull;
  }

  Goal? byId(String id) => _goals.where((g) => g.id == id).firstOrNull;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    reminderOn = p.getBool('reminder_on') ?? false;
    reminderHour = p.getInt('reminder_hour') ?? 8;
    reminderMinute = p.getInt('reminder_minute') ?? 0;
    lockOn = p.getBool('lock_on') ?? false;
    _feedDays = p.getInt('feed_days') ?? 0;
    awards = {
      for (final a in p.getStringList('awards') ?? const <String>[])
        a.substring(0, a.indexOf('|')): DateTime.parse(a.substring(a.indexOf('|') + 1))
    };
    _selectedId = p.getString('selected');
    final raw = p.getString(_key);
    if (raw != null) {
      try {
        _goals = [for (final j in jsonDecode(raw) as List) Goal.fromJson(j as Map<String, dynamic>)];
      } catch (e) {
        // Giữ lại bản gốc: lần lưu tới sẽ ghi đè lên _key.
        debugPrint('Goals unreadable: $e');
        await p.setString(_badKey, raw);
      }
    }
    await spend.load();
    await world.load();
    await applyRecurring();
    refreshReminders();
    notifyListeners();
  }

  String _newId() {
    final t = DateTime.now().microsecondsSinceEpoch;
    _lastId = t > _lastId ? t : _lastId + 1;
    return '$_lastId';
  }

  Future<void> _commit() async {
    _checkAwards(notify: false);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final g in _goals) g.toJson()]));
    final s = _selectedId;
    if (s != null) await p.setString('selected', s);
    refreshReminders();
  }

  void _checkAwards({bool notify = true}) {
    final s = SaverStats.from(_goals, expenses: spend.items.length, keptABudget: spend.keptABudget,
        lessons: world.lessonsDone,
        items: world.ownedCount,
        quests: world.questsClaimed,
        debtPaid: spend.debts.any((d) => d.balance == 0));
    final got = [for (final a in Award.all) if (!awards.containsKey(a.id) && a.earned(s)) a];
    if (got.isEmpty && s.feedDays <= _feedDays) return;
    if (s.feedDays > _feedDays) _feedDays = s.feedDays;
    awards = {...awards, for (final a in got) a.id: now()};
    _fresh.addAll(got);
    _saveAwards();
    if (got.isNotEmpty) world.earn(WorldStore.awardPay * got.length);
    if (notify) notifyListeners();
  }

  Future<void> _saveAwards() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('feed_days', _feedDays);
    await p.setStringList('awards', [for (final a in awards.entries) '${a.key}|${a.value.toIso8601String()}']);
  }

  /// Ghi các khoản tự lặp lại đã tới ngày, kể cả những ngày app không mở.
  Future<void> applyRecurring() async {
    final today = now();
    var changed = false;
    for (final old in active) {
      final r = old.recurring;
      if (r == null) continue;
      var g = old, n = r.done;
      while (daysBetween(r.occurrence(n), today) >= 0) {
        final d = r.occurrence(n);
        // Heo đã đầy thì bỏ qua, để lúc tăng mục tiêu không bị ghi bù một loạt.
        if (!g.reached) {
          g = g.copyWith(entries: [
            ...g.entries,
            Entry(id: _newId(), amount: r.amount, at: DateTime(d.year, d.month, d.day, 9), note: 'Automatic'),
          ]);
        }
        n++;
      }
      if (n == r.done) continue;
      final entries = [...g.entries]..sort((a, b) => a.at.compareTo(b.at));
      _replace(g.copyWith(entries: entries, recurring: () => r.withDone(n)));
      changed = true;
    }
    if (changed) await _commit();
  }

  /// Heo nhận tiền từ sổ chi tiêu: heo thường, cùng loại tiền, chưa đầy. Ưu tiên heo đang chọn.
  Goal? get spendJar {
    final ok = [
      for (final g in active)
        if (!g.isChallenge && !g.reached && g.currencyCode == spend.currencyCode) g
    ];
    return ok.where((g) => g.id == selected?.id).firstOrNull ?? ok.firstOrNull;
  }

  /// Ghi một khoản chi. Trả về số tiền các luật đã tự bỏ thêm vào heo.
  Future<int> addExpense(int amount, String category, {DateTime? at, String note = ''}) async {
    await spend.add(amount, category, at: at, note: note);
    await world.mark('expense');
    final extra = spend.extraFor(amount, category), jar = spendJar;
    if (extra == 0 || jar == null) return 0;
    await addEntry(jar.id, extra, note: 'Saved while spending');
    return extra;
  }

  Future<void> setLock(bool on) async {
    lockOn = on;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('lock_on', on);
  }

  void _replace(Goal g) => _goals = [for (final x in _goals) x.id == g.id ? g : x];

  Future<Goal> create({
    required String name,
    required int target,
    required String currencyCode,
    required DateTime end,
    GoalKind kind = GoalKind.flexible,
    int unitAmount = 0,
    bool reverse = false,
    List<int> boxes = const [],
    int skin = 0,
    String? photo,
    Recurring? recurring,
  }) async {
    final g = Goal(
        id: _newId(),
        name: name,
        target: target,
        currencyCode: currencyCode,
        start: now(),
        end: end,
        kind: kind,
        unitAmount: unitAmount,
        reverse: reverse,
        boxes: boxes,
        skin: skin,
        photo: photo,
        recurring: recurring);
    _goals = [..._goals, g];
    _selectedId = g.id;
    await _commit();
    await applyRecurring();
    return g;
  }

  Future<void> update(Goal g) async {
    final before = byId(g.id)?.photo;
    if (before != null && before != g.photo) PhotoStore.delete(before);
    _replace(g);
    await _commit();
    await applyRecurring();
  }

  Future<void> select(String id) {
    _selectedId = id;
    return _commit();
  }

  Future<void> delete(String id) {
    final photo = byId(id)?.photo;
    if (photo != null) PhotoStore.delete(photo);
    _goals = [for (final g in _goals) if (g.id != id) g];
    return _commit();
  }

  /// [amount] âm là lấy ra. Không cho lấy quá số đang có.
  Future<void> addEntry(String id, int amount, {String note = '', int? slot}) async {
    final g = byId(id);
    if (g == null || amount == 0 || g.saved + amount < 0) return;
    if (slot != null && g.filledSlots.contains(slot)) return;
    _replace(g.copyWith(entries: [
      ...g.entries,
      Entry(id: _newId(), amount: amount, at: now(), note: note, slot: slot),
    ]));
    await _commit();
    if (amount > 0) await world.mark('feed');
  }

  /// Trả về false nếu xóa khoản này làm heo âm tiền (đã lấy ra nhiều hơn phần còn lại).
  Future<bool> removeEntry(String id, String entryId) async {
    final g = byId(id);
    if (g == null) return false;
    final next = g.copyWith(entries: [for (final e in g.entries) if (e.id != entryId) e]);
    if (next.saved < 0) return false;
    _replace(next);
    await _commit();
    return true;
  }

  Future<void> breakPiggy(String id) async {
    final g = byId(id);
    if (g == null || !g.reached) return;
    await update(g.copyWith(finishedAt: now()));
  }

  Future<void> setReminder({required bool on, int? hour, int? minute}) async {
    reminderOn = on;
    reminderHour = hour ?? reminderHour;
    reminderMinute = minute ?? reminderMinute;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('reminder_on', on);
    await p.setInt('reminder_hour', reminderHour);
    await p.setInt('reminder_minute', reminderMinute);
    refreshReminders();
  }

  void refreshReminders() {
    final run = schedule ?? NotificationService.instance.replaceAll;
    _planned = _planTag();
    run(!reminderOn
        ? const []
        : [
            ...planReminders(active, now(), reminderHour, reminderMinute),
            ...planWishes(spend.wishes, now(), reminderHour, reminderMinute),
            ...planBills(spend.bills, spend.debts, now(), reminderHour, reminderMinute, spend.currency),
          ]);
  }

  Future<void> eraseAll() async {
    for (final g in _goals) {
      if (g.photo != null) PhotoStore.delete(g.photo!);
    }
    _goals = [];
    _selectedId = null;
    await spend.eraseAll();
    await world.eraseAll();
    awards = {};
    _feedDays = 0;
    _fresh.clear();
    await _saveAwards();
    final p = await SharedPreferences.getInstance();
    await p.remove('selected');
    await p.remove(_badKey);
    await setReminder(on: false);
    await _commit();
  }

  @override
  void dispose() {
    spend.dispose();
    world.dispose();
    super.dispose();
  }
}
