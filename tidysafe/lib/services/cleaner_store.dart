import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/grouping.dart';
import '../models/media.dart';
import 'device.dart';
import 'history_store.dart';

enum Pile { duplicates, similar, screenshots, blurry, recordings, largeVideos }

/// Quét thư viện ảnh, chia thành từng nhóm cần dọn và xóa.
class CleanerStore extends ChangeNotifier {
  CleanerStore(this.device, this.history, {this.cacheFile});
  final Device device;
  final HistoryStore history;

  /// Nơi lưu kết quả phân tích. null thì không lưu.
  final File? cacheFile;
  static const _batch = 60;

  Access access = Access.ask;
  int diskTotal = 0, diskFree = 0;
  bool scanning = false, scanned = false;
  double progress = 0;
  String? error;
  List<Media> all = [];
  Map<Pile, List<Media>> piles = {};
  List<MediaGroup> duplicates = [], similar = [];
  Set<String> kept = {};

  /// Số bản quét đang chạy; quét mới thì bản cũ tự dừng.
  int _run = 0;

  Future<void> init() async {
    kept = ((await SharedPreferences.getInstance()).getStringList('kept') ?? []).toSet();
    await refreshDisk();
    try {
      access = await device.photoAccess();
    } catch (e) {
      debugPrint('Access: $e');
    }
    notifyListeners();
    if (access.ok) await scan();
  }

  Future<void> refreshDisk() async {
    try {
      final d = await device.disk();
      diskTotal = d.total;
      diskFree = d.free;
      notifyListeners();
    } catch (e) {
      debugPrint('Disk: $e');
    }
  }

  /// Hỏi quyền xem ảnh rồi quét.
  Future<void> askAndScan() async {
    access = await device.photoAccess(ask: true);
    notifyListeners();
    if (access.ok) await scan();
  }

  /// Người dùng có thể vừa đổi quyền trong Cài đặt.
  Future<void> onResume() async {
    await refreshDisk();
    final now = await device.photoAccess();
    if (now == access) return;
    access = now;
    notifyListeners();
    if (access.ok) await scan();
  }

  Future<void> scan() async {
    final run = ++_run;
    scanning = true;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      final list = await device.listMedia();
      final cache = await _readCache();
      final todo = <Media>[];
      for (final m in list) {
        final c = cache[_key(m)];
        c == null ? todo.add(m) : m.look = c;
      }
      for (var i = 0; i < todo.length; i += _batch) {
        final part = todo.skip(i).take(_batch).toList();
        final looks = await device.analyze([for (final m in part) m.id]);
        if (run != _run) return;
        for (final m in part) {
          m.look = looks[m.id] ?? Look.none;
        }
        progress = (i + part.length) / todo.length;
        notifyListeners();
      }
      if (run != _run) return;
      all = list;
      _sort();
      scanned = true;
      await _writeCache();
    } catch (e) {
      if (run != _run) return;
      debugPrint('Scan: $e');
      error = errorText(e);
    } finally {
      if (run == _run) {
        scanning = false;
        notifyListeners();
      }
    }
  }

  void _sort() {
    duplicates = findDuplicates(all);
    final skip = {for (final g in duplicates) for (final m in g.items) m.id};
    similar = findSimilar(all, skip: skip);
    Look.forgetBits();
    final grouped = {...skip, for (final g in similar) for (final m in g.items) m.id};
    List<Media> where(bool Function(Media) f) => [for (final m in all) if (f(m)) m];
    piles = {
      Pile.duplicates: [for (final g in duplicates) ...g.extras],
      Pile.similar: [for (final g in similar) ...g.extras],
      Pile.screenshots: where((m) => m.isScreenshot && !skip.contains(m.id)),
      Pile.blurry: where((m) =>
          !m.isVideo && !m.isScreenshot && !m.isFavorite && !grouped.contains(m.id) &&
          !kept.contains(m.id) && m.look.sharpness >= 0 && m.look.sharpness < blurLimit),
      Pile.recordings: where((m) => m.isVideo && m.look.isRecording && !skip.contains(m.id)),
      Pile.largeVideos: where((m) => m.isVideo && !m.look.isRecording && m.bytes >= largeVideoBytes)
        ..sort((a, b) => b.bytes.compareTo(a.bytes)),
    };
  }

  /// Ảnh, video do app chat lưu, mới nhất trước. Không tính vào [reviewBytes] vì có thể là ảnh cần giữ.
  List<Media> get chats => [for (final m in all) if (m.chat != null) m];

  int bytesOf(Pile p) => (piles[p] ?? []).fold(0, (n, m) => n + m.bytes);

  /// Tổng dung lượng đáng xem lại, mỗi mục chỉ tính một lần. Không tính video lớn vì đó thường là
  /// thứ người dùng muốn giữ.
  int get reviewBytes {
    final seen = <String>{};
    var n = 0;
    for (final e in piles.entries) {
      if (e.key == Pile.largeVideos) continue;
      for (final m in e.value) {
        if (seen.add(m.id)) n += m.bytes;
      }
    }
    return n;
  }

  List<Media> get videos =>
      [for (final m in all) if (m.isVideo && m.bytes >= compressibleBytes) m]..sort((a, b) => b.bytes.compareTo(a.bytes));

  /// Xóa khỏi Photos. Trả về false nếu người dùng từ chối ở bảng hỏi của iOS.
  /// Có [copies] (mã ảnh gốc và mã bản nhỏ) thì ảnh gốc được thay bằng bản nhỏ.
  Future<bool> delete(Iterable<Media> items, {CleanKind? log = CleanKind.photos, Map<String, String>? copies}) async {
    final list = items.toList();
    if (list.isEmpty) return false;
    final ok = copies == null ? device.deleteMedia([for (final m in list) m.id]) : device.swapPhotos(copies);
    if (!await ok) return false;
    final gone = {for (final m in list) m.id};
    all = [for (final m in all) if (!gone.contains(m.id)) m];
    _sort();
    notifyListeners();
    if (log != null) await history.add(log, list.length, list.fold(0, (n, m) => n + m.bytes));
    await refreshDisk();
    return true;
  }

  /// Đánh dấu đã xem và muốn giữ, để chế độ vuốt không hỏi lại.
  Future<void> keep(Iterable<String> ids) async {
    kept.addAll(ids);
    _sort();
    notifyListeners();
    await (await SharedPreferences.getInstance()).setStringList('kept', kept.toList());
  }

  Future<void> forgetKept() async {
    kept.clear();
    _sort();
    notifyListeners();
    await (await SharedPreferences.getInstance()).remove('kept');
  }

  // Ảnh sửa lại thì ngày sửa đổi, nên phải phân tích lại.
  static String _key(Media m) => '${m.id}|${m.modifiedMs}';

  Future<Map<String, Look>> _readCache() async {
    try {
      final f = cacheFile;
      if (f == null || !await f.exists()) return {};
      final m = jsonDecode(await f.readAsString()) as Map;
      return {for (final e in m.entries) e.key as String: Look.fromRow(e.value as List)};
    } catch (e) {
      debugPrint('Cache: $e');
      return {};
    }
  }

  Future<void> _writeCache() async {
    try {
      // Mục chưa có vân tay (ảnh còn nằm trên iCloud) thì lần sau thử lại.
      await cacheFile?.writeAsString(jsonEncode({
        for (final m in all)
          if (m.bytes > 0 && (m.isVideo || m.look.hash.isNotEmpty)) _key(m): m.look.toRow(),
      }));
    } catch (e) {
      debugPrint('Cache: $e');
    }
  }
}
