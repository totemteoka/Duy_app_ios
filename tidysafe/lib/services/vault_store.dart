import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media.dart';
import 'device.dart';

class VaultItem {
  const VaultItem(this.id, this.file, this.motion, this.isVideo, this.createdMs, this.bytes, this.durationMs,
      {this.name, this.pages = 0});
  factory VaultItem.fromJson(Map<String, dynamic> m) => VaultItem(m['id'] as String, m['file'] as String,
      m['motion'] as String?, m['video'] as bool, m['created'] as int, m['bytes'] as int, m['ms'] as int? ?? 0,
      name: m['name'] as String?, pages: m['pages'] as int? ?? 0);

  final String id, file;
  final String? motion;
  final bool isVideo;
  final int createdMs, bytes, durationMs;

  /// Chỉ giấy tờ quét mới có tên và số trang.
  final String? name;
  final int pages;

  bool get isDoc => name != null;
  List<String> get files => [file, ?motion];

  Map<String, dynamic> toJson() => {
        'id': id, 'file': file, 'motion': motion, 'video': isVideo,
        'created': createdMs, 'bytes': bytes, 'ms': durationMs,
        if (isDoc) ...{'name': name, 'pages': pages},
      };
}

class VaultNote {
  VaultNote(this.id, this.text, this.updated);
  final String id;
  String text;
  DateTime updated;

  String get title => text.trimLeft().split('\n').first.trim();
  String get preview => text.trimLeft().split('\n').skip(1).join(' ').trim();
}

enum PinResult { ok, wrong, wait }

/// Két riêng tư: file nằm trong vùng riêng của app, iOS khóa lại mỗi khi máy khóa.
/// Mã PIN chỉ mở két trong app. Quên mã thì đặt lại bằng Face ID hoặc mật mã máy.
class VaultStore extends ChangeNotifier {
  VaultStore(this.device, this.dir, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final Device device;
  final Directory dir;
  final DateTime Function() _now;

  static const pinLength = 6, _tries = 5;

  List<VaultItem> items = [];
  List<VaultNote> notes = [];
  bool unlocked = false, biometrics = true;

  /// Danh mục hỏng và không đọc được: không ghi đè để còn cứu được dữ liệu.
  bool broken = false;
  String _salt = '', _hash = '';
  int _failed = 0;
  DateTime? _waitUntil;

  bool get hasPin => _hash.isNotEmpty;
  List<VaultItem> get media => [for (final i in items) if (!i.isDoc) i];
  List<VaultItem> get docs => [for (final i in items) if (i.isDoc) i];
  int get bytes => items.fold(0, (n, i) => n + i.bytes);
  int get waitSeconds => max(0, ((_waitUntil?.difference(_now()).inMilliseconds ?? 0) / 1000).ceil());
  String pathOf(String file) => '${dir.path}/$file';
  Directory get _staging => Directory(pathOf('restore'));
  File get _index => File(pathOf('index.json'));

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _salt = p.getString('pinSalt') ?? '';
    _hash = p.getString('pinHash') ?? '';
    _failed = p.getInt('pinFailed') ?? 0;
    final w = p.getInt('pinWait');
    _waitUntil = w == null ? null : DateTime.fromMillisecondsSinceEpoch(w);
    biometrics = p.getBool('vaultBiometrics') ?? true;
    final b = p.getInt('vaultBackupAt');
    backupAt = b == null ? null : DateTime.fromMillisecondsSinceEpoch(b);
  }

  DateTime? backupAt;
  bool _away = false, _restoring = false;
  DateTime? _leftAt;

  /// Mở màn hình ngoài app (quét, chọn file, chia sẻ) mà không khóa két ngay.
  Future<T> away<T>(Future<T> Function() job) async {
    _away = true;
    try {
      return await job();
    } finally {
      _away = false;
    }
  }

  /// App xuống nền. Trả về true nếu két đã khóa.
  bool leave() {
    if (!unlocked) return false;
    if (_away) {
      _leftAt = _now();
      return false;
    }
    lock();
    return true;
  }

  /// App trở lại. Đi quá lâu thì vẫn khóa, phòng khi máy đã sang tay người khác.
  bool back() {
    final at = _leftAt;
    _leftAt = null;
    if (!unlocked || at == null || _now().difference(at) < const Duration(minutes: 5)) return false;
    lock();
    return true;
  }

  /// Danh mục cũng bị iOS khóa khi máy khóa, nên chỉ đọc lúc mở két.
  Future<void> _open() async {
    await dir.create(recursive: true);
    try {
      await device.protect(dir.path);
    } catch (e) {
      debugPrint('Protect: $e');
    }
    // Khôi phục dở dang vì app bị tắt giữa chừng thì bỏ phần đã giải mã.
    if (!_restoring && await _staging.exists()) await _staging.delete(recursive: true);
    if (await _index.exists()) {
      try {
        final m = jsonDecode(await _index.readAsString()) as Map;
        items = [for (final i in m['items'] as List) VaultItem.fromJson(i as Map<String, dynamic>)];
        notes = [
          for (final n in m['notes'] as List)
            VaultNote(n['id'] as String, n['text'] as String, DateTime.fromMillisecondsSinceEpoch(n['at'] as int)),
        ];
        broken = false;
      } catch (e) {
        debugPrint('Vault index: $e');
        broken = true;
      }
    }
    unlocked = true;
    notifyListeners();
  }

  void lock() {
    if (!unlocked) return;
    unlocked = false;
    notifyListeners();
  }

  // Các lần ghi xếp hàng để không ghi chồng lên nhau.
  Future<void> _queue = Future.value();
  Future<void> _save() {
    if (broken) throw const FileSystemException('Vault index is unreadable');
    final text = _encode(items);
    final job = _queue.then((_) async {
      final tmp = File('${_index.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(_index.path);
      await device.protect(_index.path);
    });
    _queue = job.catchError((Object _) {});
    return job;
  }

  String _encode(List<VaultItem> list) => jsonEncode({
        'items': [for (final i in list) i.toJson()],
        'notes': [for (final n in notes) {'id': n.id, 'text': n.text, 'at': n.updated.millisecondsSinceEpoch}],
      });

  static String _digest(String salt, String pin) {
    var d = utf8.encode('$salt$pin');
    for (var i = 0; i < 20000; i++) {
      d = Uint8List.fromList(sha256.convert(d).bytes);
    }
    return base64Encode(d);
  }

  Future<void> setPin(String pin) async {
    final r = Random.secure();
    _salt = base64Encode(List.generate(16, (_) => r.nextInt(256)));
    _hash = _digest(_salt, pin);
    final p = await SharedPreferences.getInstance();
    await p.setString('pinSalt', _salt);
    await p.setString('pinHash', _hash);
    await _setTries(0, null);
    await _open();
  }

  Future<void> _setTries(int failed, DateTime? wait) async {
    _failed = failed;
    _waitUntil = wait;
    final p = await SharedPreferences.getInstance();
    await p.setInt('pinFailed', failed);
    wait == null ? await p.remove('pinWait') : await p.setInt('pinWait', wait.millisecondsSinceEpoch);
  }

  Future<PinResult> tryPin(String pin) async {
    if (waitSeconds > 0) return PinResult.wait;
    if (_digest(_salt, pin) == _hash) {
      await _setTries(0, null);
      await _open();
      return PinResult.ok;
    }
    final n = _failed + 1;
    // Sai 5 lần thì chờ 30 giây, sai tiếp thì chờ lâu gấp đôi, tối đa một giờ.
    final wait = n < _tries ? null : Duration(seconds: min(3600, 30 << min(7, n - _tries)));
    await _setTries(n, wait == null ? null : _now().add(wait));
    return wait == null ? PinResult.wrong : PinResult.wait;
  }

  /// Gọi sau khi Face ID hoặc mật mã máy đã xác nhận đúng chủ.
  Future<void> openAsOwner() async {
    await _setTries(0, null);
    await _open();
  }

  Future<void> setBiometrics(bool on) async {
    biometrics = on;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('vaultBiometrics', on);
  }

  /// Chép các mục vào két. Trả về những mục đã nằm an toàn trong két; mục lỗi bị bỏ qua.
  Future<({List<Media> done, String? error})> add(List<Media> list, {void Function(int)? onProgress}) async {
    final done = <Media>[];
    String? error;
    for (final (i, m) in list.indexed) {
      final id = '${_now().microsecondsSinceEpoch}_$i';
      try {
        final e = await device.export(m.id, dir.path, id);
        items.insert(0, VaultItem(id, e.file, e.motion, m.isVideo, m.createdMs, e.bytes, m.durationMs));
        try {
          await _save();
        } catch (_) {
          items.removeAt(0);
          rethrow;
        }
        done.add(m);
      } catch (e) {
        debugPrint('Vault add: $e');
        error = errorText(e);
      }
      onProgress?.call(i + 1);
    }
    notifyListeners();
    return (done: done, error: error);
  }

  /// Đưa trở lại Photos rồi mới bỏ khỏi két. Mục nào lỗi thì vẫn còn trong két.
  Future<({int done, String? error})> putBack(List<VaultItem> list) async {
    var n = 0;
    String? error;
    for (final i in list) {
      try {
        await device.restore(pathOf(i.file),
            motion: i.motion == null ? null : pathOf(i.motion!), isVideo: i.isVideo, createdMs: i.createdMs);
        await remove([i]);
        n++;
      } catch (e) {
        debugPrint('Vault restore: $e');
        error = errorText(e);
      }
    }
    return (done: n, error: error);
  }

  Future<void> remove(List<VaultItem> list) async {
    final gone = {for (final i in list) i.id};
    final before = items;
    items = [for (final i in items) if (!gone.contains(i.id)) i];
    try {
      await _save();
    } catch (_) {
      items = before;
      rethrow;
    }
    notifyListeners();
    for (final i in list) {
      await _erase(i);
    }
  }

  Future<void> _erase(VaultItem i) async {
    for (final f in i.files) {
      try {
        await File(pathOf(f)).delete();
      } catch (e) {
        debugPrint('Vault delete: $e');
      }
    }
  }

  /// Quét giấy tờ thẳng vào két. null là người dùng thôi quét.
  Future<VaultItem?> scan() async {
    if (broken) throw const FileSystemException('Vault index is unreadable');
    final now = _now(), id = '${now.microsecondsSinceEpoch}_0';
    final s = await away(() => device.scanDocument(dir.path, id));
    if (s == null) return null;
    final i = VaultItem(id, s.file, null, false, now.millisecondsSinceEpoch, s.bytes, 0,
        name: 'Scan ${docs.length + 1}', pages: s.pages);
    items.insert(0, i);
    try {
      await _save();
    } catch (_) {
      items.remove(i);
      await _erase(i);
      rethrow;
    }
    notifyListeners();
    return i;
  }

  Future<void> rename(String id, String name) async {
    items = [
      for (final i in items)
        i.id == id
            ? VaultItem(i.id, i.file, i.motion, i.isVideo, i.createdMs, i.bytes, i.durationMs, name: name, pages: i.pages)
            : i,
    ];
    notifyListeners();
    await _save();
  }

  /// Ghi cả két vào một file có mật khẩu. null là người dùng thôi chọn chỗ lưu.
  /// missing: số mục mà file của nó không còn trên máy.
  Future<({int bytes, int missing})?> backup(String password, void Function(double) onProgress) async {
    if (broken) throw const FileSystemException('Vault index is unreadable');
    final n = _now();
    String two(int v) => '$v'.padLeft(2, '0');
    final uri = await away(() => device.createBackup('TidySafe-${n.year}-${two(n.month)}-${two(n.day)}.tidysafe'));
    if (uri == null) return null;
    await _queue;
    final ready = <VaultItem>[];
    for (final i in items) {
      var ok = true;
      for (final f in i.files) {
        ok = ok && await File(pathOf(f)).exists();
      }
      if (ok) ready.add(i);
    }
    final missing = items.length - ready.length;
    final bytes = await device.writeBackup(
        uri, dir.path, [for (final i in ready) ...i.files], _encode(ready), password, onProgress);
    if (!await away(() => device.finishBackup(uri))) return null;
    backupAt = _now();
    notifyListeners();
    await (await SharedPreferences.getInstance()).setInt('vaultBackupAt', backupAt!.millisecondsSinceEpoch);
    return (bytes: bytes, missing: missing);
  }

  Future<String?> chooseBackup() => away(device.chooseBackup);

  /// Thêm những gì còn thiếu từ bản sao lưu; thứ đang có trong két giữ nguyên.
  Future<({int items, int notes})> restore(String uri, String password, void Function(double) onProgress) async {
    if (broken) throw const FileSystemException('Vault index is unreadable');
    final tmp = _staging;
    _restoring = true;
    try {
      if (await tmp.exists()) await tmp.delete(recursive: true);
      await tmp.create(recursive: true);
      await device.readBackup(uri, tmp.path, password, onProgress);
      final m = jsonDecode(await File('${tmp.path}/index.json').readAsString()) as Map;
      final have = {for (final i in items) i.id};
      final added = <VaultItem>[];
      final oldNotes = [...notes];
      final known = {for (final n in notes) n.id};
      try {
        for (final j in m['items'] as List) {
          final i = VaultItem.fromJson(j as Map<String, dynamic>);
          if (have.contains(i.id)) continue;
          added.add(i);
          for (final f in i.files) {
            await File('${tmp.path}/$f').rename(pathOf(f));
          }
        }
        final more = [
          for (final n in m['notes'] as List)
            if (!known.contains(n['id']))
              VaultNote(n['id'] as String, n['text'] as String, DateTime.fromMillisecondsSinceEpoch(n['at'] as int)),
        ];
        items = [...items, ...added];
        notes = [...notes, ...more]..sort((a, b) => b.updated.compareTo(a.updated));
        await _save();
        notifyListeners();
        return (items: added.length, notes: more.length);
      } catch (_) {
        final gone = {for (final i in added) i.id};
        items = [for (final i in items) if (!gone.contains(i.id)) i];
        notes = oldNotes;
        for (final i in added) {
          await _erase(i);
        }
        rethrow;
      }
    } finally {
      try {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      } catch (e) {
        debugPrint('Restore cleanup: $e');
      }
      _restoring = false;
    }
  }

  Future<VaultNote> saveNote(VaultNote? note, String text) async {
    final n = note ?? VaultNote('${_now().microsecondsSinceEpoch}', '', _now());
    n
      ..text = text
      ..updated = _now();
    notes
      ..remove(n)
      ..insert(0, n);
    notifyListeners();
    await _save();
    return n;
  }

  Future<void> removeNote(VaultNote n) async {
    notes.remove(n);
    notifyListeners();
    await _save();
  }
}
