import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/lessons.dart';
import '../models/room.dart';

/// Phòng của heo, hạt sồi, nhiệm vụ trong ngày và các bài đã học.
class WorldStore extends ChangeNotifier {
  WorldStore(this.now);
  static const _key = 'world_v1', _badKey = 'world_v1_unreadable';
  static const questPay = 5, allQuestsPay = 10, lessonPay = 10, awardPay = 20;

  final DateTime Function() now;

  int acorns = 0;
  int questsClaimed = 0;
  Set<String> _owned = {}, _lessons = {}, _events = {}, _claimed = {};
  Map<RoomSlot, String> _placed = {};
  String _day = '';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      Set<String> set(String k) => {...(j[k] as List).cast<String>()};
      final placed = {
        for (final e in (j['placed'] as Map<String, dynamic>).entries) RoomSlot.values.byName(e.key): e.value as String
      };
      final (owned, lessons, events, claimed) = (set('owned'), set('lessons'), set('events'), set('claimed'));
      acorns = j['acorns'] as int;
      questsClaimed = j['quests'] as int;
      _day = j['day'] as String;
      _owned = owned;
      _lessons = lessons;
      _events = events;
      _claimed = claimed;
      _placed = placed;
    } catch (e) {
      debugPrint('World unreadable: $e');
      await p.setString(_badKey, raw);
    }
    notifyListeners();
  }

  Future<void> _commit() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _key,
        jsonEncode({
          'acorns': acorns,
          'quests': questsClaimed,
          'owned': [..._owned],
          'lessons': [..._lessons],
          'placed': {for (final e in _placed.entries) e.key.name: e.value},
          'day': _day,
          'events': [..._events],
          'claimed': [..._claimed],
        }));
  }

  Future<void> earn(int n) {
    acorns += n;
    return _commit();
  }

  // Phòng

  bool owns(RoomItem i) => i.price == 0 || _owned.contains(i.id);
  int get ownedCount => _owned.length;

  RoomItem? placed(RoomSlot s) =>
      RoomItem.of(_placed[s]) ?? (s.required ? RoomItem.all.firstWhere((i) => i.slot == s) : null);

  /// Đổi hạt sồi lấy đồ rồi đặt luôn. Trả về false nếu chưa đủ hạt.
  Future<bool> buy(RoomItem i) async {
    if (owns(i)) return true;
    if (acorns < i.price) return false;
    acorns -= i.price;
    _owned.add(i.id);
    _placed[i.slot] = i.id;
    await _commit();
    return true;
  }

  /// Đặt món đã có; chạm lần nữa thì cất đi.
  Future<void> toggle(RoomItem i) async {
    if (!owns(i)) return;
    if (!i.slot.required && _placed[i.slot] == i.id) {
      _placed.remove(i.slot);
    } else {
      _placed[i.slot] = i.id;
    }
    await _commit();
  }

  // Nhiệm vụ

  void _roll() {
    final t = now(), day = '${t.year}-${t.month}-${t.day}';
    if (day == _day) return;
    _day = day;
    _events = {};
    _claimed = {};
  }

  List<Quest> get quests => Quest.forDay(now());

  bool isDone(Quest q) {
    _roll();
    return _events.contains(q.id);
  }

  bool isClaimed(Quest q) {
    _roll();
    return _claimed.contains(q.id);
  }

  int get waiting => quests.where((q) => isDone(q) && !isClaimed(q)).length;

  Future<void> mark(String event) async {
    _roll();
    if (_events.add(event)) await _commit();
  }

  /// Nhận thưởng; xong cả ba thì được thêm. Trả về số hạt nhận được.
  Future<int> claim(Quest q, {bool pro = false}) async {
    if (!isDone(q) || isClaimed(q) || !quests.contains(q)) return 0;
    _claimed.add(q.id);
    questsClaimed++;
    final n = (questPay + (quests.every(isClaimed) ? allQuestsPay : 0)) * (pro ? 2 : 1);
    await earn(n);
    return n;
  }

  // Bài học

  bool learned(Lesson l) => _lessons.contains(l.id);
  int get lessonsDone => _lessons.length;

  /// Trả lời đúng câu đố. Chỉ lần đầu được thưởng.
  Future<int> finishLesson(Lesson l, {bool pro = false}) async {
    _roll();
    _events.add('lesson');
    final n = _lessons.add(l.id) ? lessonPay * (pro ? 2 : 1) : 0;
    await earn(n);
    return n;
  }

  Future<void> eraseAll() async {
    acorns = questsClaimed = 0;
    _owned = {};
    _lessons = {};
    _events = {};
    _claimed = {};
    _placed = {};
    final p = await SharedPreferences.getInstance();
    await p.remove(_badKey);
    await _commit();
  }
}
