import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CleanKind { photos, video, contacts, calendar, shrink }

class CleanRecord {
  const CleanRecord(this.at, this.kind, this.count, this.bytes);
  final DateTime at;
  final CleanKind kind;
  final int count, bytes;
}

/// Những gì bản miễn phí được làm mỗi ngày. Hết lượt thì mời PRO, sang ngày mới lại có.
enum FreeUse {
  photos(20),
  video(1),
  shrink(10),
  contacts(3),
  events(20);

  const FreeUse(this.perDay);
  final int perDay;
}

/// Két miễn phí giữ được từng này mục. Hết gói PRO vẫn xem và lấy lại được mọi thứ.
const freeVaultItems = 10, freeVaultNotes = 3, freeVaultDocs = 3;

/// Lịch sử dọn và số lượt miễn phí đã dùng hôm nay.
class HistoryStore extends ChangeNotifier {
  HistoryStore({DateTime Function()? now}) : _now = now ?? DateTime.now;
  final DateTime Function() _now;

  List<CleanRecord> records = [];
  String _day = '';
  Map<String, int> _used = {};

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      records = [
        for (final r in jsonDecode(p.getString('history') ?? '[]') as List)
          CleanRecord(DateTime.fromMillisecondsSinceEpoch(r[0] as int), CleanKind.values.byName(r[1] as String),
              r[2] as int, r[3] as int),
      ];
      _day = p.getString('quotaDay') ?? '';
      _used = (jsonDecode(p.getString('quotaUsed') ?? '{}') as Map).cast<String, int>();
    } catch (e) {
      debugPrint('History: $e');
    }
    notifyListeners();
  }

  Future<void> add(CleanKind kind, int count, int bytes) async {
    if (count <= 0) return;
    records.insert(0, CleanRecord(_now(), kind, count, bytes));
    if (records.length > 500) records.removeRange(500, records.length);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('history',
        jsonEncode([for (final r in records) [r.at.millisecondsSinceEpoch, r.kind.name, r.count, r.bytes]]));
  }

  Future<void> clear() async {
    records = [];
    notifyListeners();
    await (await SharedPreferences.getInstance()).remove('history');
  }

  int get totalBytes => records.fold(0, (n, r) => n + r.bytes);

  /// Dung lượng dọn được trong [weeks] tuần gần nhất, tuần này đứng cuối.
  List<int> weekly(int weeks) {
    final n = _now();
    final out = List.filled(weeks, 0);
    for (final r in records) {
      // Tính theo ngày lịch (UTC) để đổi giờ mùa hè không làm lệch tuần.
      final days = DateTime.utc(n.year, n.month, n.day)
          .difference(DateTime.utc(r.at.year, r.at.month, r.at.day))
          .inDays;
      final w = days ~/ 7;
      if (days >= 0 && w < weeks) out[weeks - 1 - w] += r.bytes;
    }
    return out;
  }

  String get _today {
    final n = _now();
    return '${n.year}-${n.month}-${n.day}';
  }

  int left(FreeUse u) => (u.perDay - (_day == _today ? _used[u.name] ?? 0 : 0)).clamp(0, u.perDay);

  Future<void> use(FreeUse u, int n) async {
    if (_day != _today) {
      _day = _today;
      _used = {};
    }
    _used[u.name] = (_used[u.name] ?? 0) + n;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('quotaDay', _day);
    await p.setString('quotaUsed', jsonEncode(_used));
  }
}
