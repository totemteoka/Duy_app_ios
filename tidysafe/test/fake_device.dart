import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:tidysafe/main.dart';
import 'package:tidysafe/models/media.dart';
import 'package:tidysafe/models/person.dart';
import 'package:tidysafe/screens/vault_tab.dart';
import 'package:tidysafe/services/cleaner_store.dart';
import 'package:tidysafe/services/device.dart';
import 'package:tidysafe/services/history_store.dart';
import 'package:tidysafe/services/premium_service.dart';
import 'package:tidysafe/services/reminder_service.dart';
import 'package:tidysafe/services/vault_store.dart';

import 'mem_fs.dart';

/// Vân tay ngẫu nhiên nhưng cố định theo [seed]; [flip] là số bit bị đổi.
String hashOf(int seed, {int flip = 0}) {
  final r = Random(seed);
  final bits = List.generate(256, (_) => r.nextInt(2));
  for (var i = 0; i < flip; i++) {
    bits[i * 7 % 256] ^= 1;
  }
  return [
    for (var i = 0; i < 256; i += 4) (bits[i] << 3 | bits[i + 1] << 2 | bits[i + 2] << 1 | bits[i + 3]).toRadixString(16),
  ].join();
}

final day = DateTime(2026, 11, 20, 9).millisecondsSinceEpoch;

Media photo(String id,
        {int at = 0, int? seed, int flip = 0, int bytes = 3000000, double sharp = 200, int color = 0x808080,
        bool shot = false, bool fav = false, int w = 4032, int h = 3024, ChatApp? chat}) =>
    Media(id: id, chat: chat, isVideo: false, isScreenshot: shot, isFavorite: fav, createdMs: day + at * 1000, width: w, height: h)
      ..look = Look(bytes, hashOf(seed ?? id.hashCode, flip: flip), sharp, color, false);

Media video(String id, {int bytes = 200000000, bool recording = false, int at = 0, int ms = 65000, ChatApp? chat}) =>
    Media(id: id, chat: chat, isVideo: true, createdMs: day + at * 1000, width: 3840, height: 2160, durationMs: ms)
      ..look = Look(bytes, '', -1, 0, recording);

/// iPhone giả lập, giữ mọi thứ trong bộ nhớ.
class FakeDevice implements Device {
  Access photos = Access.full, people = Access.full, calendar = Access.full;
  List<Media> media = [];
  List<Person> contacts = [];
  List<PastEvent> events = [];
  bool allowDelete = true, failExport = false, failRestore = false, failBackup = false;
  int? compressed = 40000000;
  int analyzed = 0;
  final List<String> log = [];

  @override
  Future<Access> photoAccess({bool ask = false}) async => photos == Access.ask && ask ? photos = Access.full : photos;
  @override
  Future<void> choosePhotos() async {}
  @override
  Future<List<Media>> listMedia() async => [...media]..sort((a, b) => b.createdMs.compareTo(a.createdMs));
  @override
  Future<Map<String, Look>> analyze(List<String> ids) async {
    analyzed += ids.length;
    return {for (final m in media) if (ids.contains(m.id)) m.id: m.look};
  }

  @override
  Future<Uint8List?> thumb(String id, int size) async => picture(id.hashCode);
  @override
  Future<bool> deleteMedia(List<String> ids) async {
    if (!allowDelete) return false;
    media = [for (final m in media) if (!ids.contains(m.id)) m];
    log.add('delete ${ids.join(',')}');
    return true;
  }

  @override
  Future<Exported> export(String id, String dir, String name) async {
    if (failExport) throw StateError('no');
    File('$dir/$name.jpg').writeAsBytesSync([1, 2, 3]);
    return Exported('$name.jpg', null, 3);
  }

  @override
  Future<void> restore(String path, {String? motion, required bool isVideo, required int createdMs}) async {
    if (failRestore) throw StateError('no');
    if (!File(path).existsSync()) throw StateError('missing');
    log.add('restore');
  }

  @override
  Future<void> play({String? id, String? path}) async => log.add('play');
  @override
  Future<int> estimate(String id, String quality) async =>
      {'high': 120000000, 'medium': 60000000, 'small': 30000000}[quality]!;
  @override
  Future<int?> compress(String id, String quality, String path, void Function(double) onProgress) async {
    onProgress(.5);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return compressed;
  }

  @override
  Future<void> cancelCompress() async {}
  @override
  Future<void> saveVideo(String path, String originalId) async => log.add('saveVideo');

  /// Các bản nén đã tạo, và ảnh nào thì bị coi là không đáng nén.
  final Map<String, Media> copies = {};
  Set<String> tooSmall = {};
  bool failShrink = false;
  @override
  Future<({String id, int bytes})?> shrinkPhoto(String id, {required bool small}) async {
    if (failShrink) throw StateError('no');
    if (tooSmall.contains(id)) return null;
    final bytes = small ? 500000 : 1000000;
    final m = photo('${id}_small', bytes: bytes);
    media = [...media, m];
    copies[m.id] = m;
    return (id: m.id, bytes: bytes);
  }

  // Giống Android: bản nhỏ đã có sẵn trong thư viện, chỉ còn xóa ảnh gốc.
  bool failSwap = false;
  @override
  Future<bool> swapPhotos(Map<String, String> copies) async {
    if (failSwap) throw PlatformException(code: 'device', message: 'Photos said no');
    return deleteMedia(copies.keys.toList());
  }

  @override
  Future<void> discardCopies(List<String> ids) async {
    media = [for (final m in media) if (!ids.contains(m.id)) m];
    log.add('discard ${ids.join(',')}');
  }

  /// null là người dùng thôi giữa chừng.
  int? scanPages = 2;
  @override
  Future<Scan?> scanDocument(String dir, String name) async {
    if (scanPages == null) return null;
    File('$dir/$name.pdf').writeAsBytesSync([9, 9]);
    return (file: '$name.pdf', bytes: 2, pages: scanPages!);
  }

  @override
  Future<int> pdfPages(String path) async => scanPages!;
  @override
  Future<Uint8List?> pdfPage(String path, int page, int size) async => picture(page);

  /// Bản sao lưu giả: giữ nguyên nội dung, chỉ so mật khẩu.
  String? backupUri = 'content://b';
  String backupPassword = '', backupIndex = '';
  Map<String, List<int>> backupFiles = {};
  @override
  Future<String?> createBackup(String name) async => backupUri;
  @override
  Future<String?> chooseBackup() async => backupUri;
  @override
  Future<int> writeBackup(String uri, String dir, List<String> files, String index, String password,
      void Function(double) onProgress) async {
    if (failBackup) throw PlatformException(code: 'device', message: 'No room');
    backupPassword = password;
    backupIndex = index;
    backupFiles = {for (final f in files) f: (IOOverrides.current! as MemFs).files['$dir/$f']!};
    return backupFiles.values.fold<int>(0, (n, b) => n + b.length);
  }

  bool finish = true;
  @override
  Future<bool> finishBackup(String uri) async => finish;

  @override
  Future<void> readBackup(String uri, String dir, String password, void Function(double) onProgress) async {
    if (password != backupPassword) throw PlatformException(code: 'device', message: 'Wrong password');
    for (final e in backupFiles.entries) {
      File('$dir/${e.key}').writeAsBytesSync(e.value);
    }
    await File('$dir/index.json').writeAsString(backupIndex);
  }

  @override
  Future<Access> contactAccess({bool ask = false}) async => people;
  @override
  Future<List<Person>> listContacts() async => contacts;
  @override
  Future<void> mergeContacts(String keep, List<String> others) async {
    contacts = [for (final c in contacts) if (!others.contains(c.id)) c];
    log.add('merge $keep<${others.join(',')}');
  }

  @override
  Future<void> deleteContacts(List<String> ids) async {
    contacts = [for (final c in contacts) if (!ids.contains(c.id)) c];
    log.add('deleteContacts');
  }

  @override
  Future<int> backupContacts(String path) async {
    if (failBackup) throw StateError('disk full');
    log.add('backup');
    return contacts.length;
  }

  @override
  Future<Access> calendarAccess({bool ask = false}) async => calendar;
  @override
  Future<List<PastEvent>> listEvents(DateTime before) async =>
      [for (final e in events) if (e.start.isBefore(before)) e];
  @override
  Future<int> deleteEvents(List<String> ids) async {
    events = [for (final e in events) if (!ids.contains(e.id)) e];
    return ids.length;
  }

  @override
  Future<({int total, int free})> disk() async => (total: 128000000000, free: 21400000000);
  @override
  Future<void> protect(String path) async {}
  @override
  Future<Uint8List?> fileImage(String path, int size, {required bool isVideo}) async => picture(path.hashCode);
}

/// Ảnh BMP nhỏ chuyển màu, đủ để nhìn ra từng tấm khác nhau.
Uint8List picture(int seed) {
  const n = 24;
  final r = Random(seed);
  final a = [r.nextInt(256), r.nextInt(256), r.nextInt(256)], b = [r.nextInt(256), r.nextInt(256), r.nextInt(256)];
  final d = ByteData(54 + n * n * 3)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, 54 + n * n * 3, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, n, Endian.little)
    ..setInt32(22, n, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      for (var c = 0; c < 3; c++) {
        d.setUint8(54 + (y * n + x) * 3 + c, a[c] + (b[c] - a[c]) * (x + y) ~/ (2 * n));
      }
    }
  }
  return d.buffer.asUint8List();
}

TidyApp testApp(FakeDevice d,
    {PremiumService? premium, HistoryStore? history, VaultStore? vault, CleanerStore? cleaner, ConfirmOwner? owner}) {
  final h = history ?? HistoryStore();
  return TidyApp(
    device: d,
    history: h,
    vault: vault ?? VaultStore(d, Directory('/vault')),
    reminder: ReminderService(),
    cleaner: cleaner ?? CleanerStore(d, h),
    premium: premium ?? PremiumService(),
    confirmOwner: owner,
  );
}
