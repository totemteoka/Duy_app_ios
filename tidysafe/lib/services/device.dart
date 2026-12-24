import 'package:flutter/services.dart';

import '../models/media.dart';
import '../models/person.dart';
import 'platform.dart';

/// ask: chưa hỏi. limited: chỉ được xem một phần.
enum Access { ask, full, limited, denied }

extension AccessOk on Access {
  bool get ok => this == Access.full || this == Access.limited;
}

class PastEvent {
  const PastEvent(this.id, this.title, this.calendar, this.start);
  final String id, title, calendar;
  final DateTime start;
}

/// File vừa chép từ Photos vào két. Tên file, không kèm đường dẫn.
class Exported {
  const Exported(this.file, this.motion, this.bytes);
  final String file;
  final String? motion;
  final int bytes;
}

/// Giấy tờ vừa quét, đã nằm trong thư mục được giao.
typedef Scan = ({String file, int bytes, int pages});

/// Mọi việc phải nhờ tới iOS. Tách thành lớp riêng để test được app mà không cần iPhone.
abstract class Device {
  Future<Access> photoAccess({bool ask = false});
  Future<void> choosePhotos();
  Future<List<Media>> listMedia();
  Future<Map<String, Look>> analyze(List<String> ids);
  Future<Uint8List?> thumb(String id, int size);

  /// iOS tự hỏi lại người dùng. false là họ bấm Không cho phép.
  Future<bool> deleteMedia(List<String> ids);
  Future<Exported> export(String id, String dir, String name);
  Future<void> restore(String path, {String? motion, required bool isVideo, required int createdMs});

  Future<void> play({String? id, String? path});
  Future<int> estimate(String id, String quality);

  /// Trả về dung lượng file mới, null nếu người dùng dừng giữa chừng.
  Future<int?> compress(String id, String quality, String path, void Function(double) onProgress);
  Future<void> cancelCompress();
  Future<void> saveVideo(String path, String originalId);

  /// Tạo một bản nhỏ hơn, ảnh gốc còn nguyên. null là không đáng nén.
  /// Android lưu ngay bản nhỏ vào thư viện, iPhone để tạm trong app chờ [swapPhotos].
  Future<({String id, int bytes})?> shrinkPhoto(String id, {required bool small});

  /// Thay ảnh gốc bằng bản nhỏ, theo cặp mã ảnh gốc và mã bản nhỏ. false là người dùng từ chối.
  Future<bool> swapPhotos(Map<String, String> copies);

  /// Bỏ các bản app vừa tạo, không hỏi lại.
  Future<void> discardCopies(List<String> ids);

  /// null là người dùng thôi quét.
  Future<Scan?> scanDocument(String dir, String name);
  Future<int> pdfPages(String path);
  Future<Uint8List?> pdfPage(String path, int page, int size);

  /// Chọn chỗ lưu hoặc chọn file bằng bảng của hệ thống. null là người dùng thôi.
  /// Trên iPhone [createBackup] chưa hỏi gì, vì iOS chỉ cho chọn chỗ khi file đã viết xong.
  Future<String?> createBackup(String name);
  Future<String?> chooseBackup();

  /// Trả về tổng dung lượng các file đã sao lưu.
  Future<int> writeBackup(String uri, String dir, List<String> files, String index, String password,
      void Function(double) onProgress);

  /// Gọi sau [writeBackup]: iPhone hỏi chỗ cất bản sao lưu. false là người dùng thôi.
  Future<bool> finishBackup(String uri);
  Future<void> readBackup(String uri, String dir, String password, void Function(double) onProgress);

  Future<Access> contactAccess({bool ask = false});
  Future<List<Person>> listContacts();
  Future<void> mergeContacts(String keep, List<String> others);
  Future<void> deleteContacts(List<String> ids);
  Future<int> backupContacts(String path);

  Future<Access> calendarAccess({bool ask = false});
  Future<List<PastEvent>> listEvents(DateTime before);
  Future<int> deleteEvents(List<String> ids);

  Future<({int total, int free})> disk();
  Future<void> protect(String path);
  Future<Uint8List?> fileImage(String path, int size, {required bool isVideo});
}

/// Phía iOS: ios/Runner/DeviceChannel.swift. Phía Android: DeviceChannel.kt.
class PhoneDevice implements Device {
  PhoneDevice() {
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'video.progress') _progress?.call((c.arguments as num).toDouble());
    });
  }

  static const _ch = MethodChannel('tidysafe/device');
  void Function(double)? _progress;

  Future<Access> _access(String area, bool ask) async =>
      Access.values.byName((await _ch.invokeMethod<String>('$area.${ask ? 'request' : 'status'}'))!);

  @override
  Future<Access> photoAccess({bool ask = false}) => _access('photos', ask);
  @override
  Future<void> choosePhotos() => _ch.invokeMethod('photos.manage');
  @override
  Future<List<Media>> listMedia() async => [
        for (final r in (await _ch.invokeListMethod<Object?>('photos.list'))!) Media.fromRow(r! as List),
      ];
  @override
  Future<Map<String, Look>> analyze(List<String> ids) async => {
        for (final e in (await _ch.invokeMapMethod<String, Object?>('photos.analyze', {'ids': ids}))!.entries)
          e.key: Look.fromRow(e.value! as List),
      };
  @override
  Future<Uint8List?> thumb(String id, int size) => _ch.invokeMethod('photos.thumb', {'id': id, 'size': size});
  @override
  Future<bool> deleteMedia(List<String> ids) async =>
      await _ch.invokeMethod<bool>('photos.delete', {'ids': ids}) ?? false;
  @override
  Future<Exported> export(String id, String dir, String name) async {
    final r = (await _ch.invokeMapMethod<String, Object?>('photos.export', {'id': id, 'dir': dir, 'name': name}))!;
    return Exported(r['file']! as String, r['motion'] as String?, r['bytes']! as int);
  }

  @override
  Future<void> restore(String path, {String? motion, required bool isVideo, required int createdMs}) =>
      _ch.invokeMethod(
          'photos.restore', {'path': path, 'motion': motion, 'video': isVideo, 'created': createdMs});

  @override
  Future<void> play({String? id, String? path}) => _ch.invokeMethod('video.play', {'id': id, 'path': path});
  @override
  Future<int> estimate(String id, String quality) async =>
      await _ch.invokeMethod<int>('video.estimate', {'id': id, 'quality': quality}) ?? 0;
  @override
  Future<int?> compress(String id, String quality, String path, void Function(double) onProgress) async {
    _progress = onProgress;
    try {
      return await _ch.invokeMethod<int>('video.compress', {'id': id, 'quality': quality, 'path': path});
    } finally {
      _progress = null;
    }
  }

  @override
  Future<void> cancelCompress() => _ch.invokeMethod('video.cancel');
  @override
  Future<void> saveVideo(String path, String originalId) =>
      _ch.invokeMethod('video.save', {'path': path, 'id': originalId});

  @override
  Future<({String id, int bytes})?> shrinkPhoto(String id, {required bool small}) async {
    final r = await _ch.invokeMapMethod<String, Object?>('photos.shrink', {'id': id, 'level': small ? 'small' : 'high'});
    return r == null ? null : (id: r['id']! as String, bytes: r['bytes']! as int);
  }

  @override
  Future<bool> swapPhotos(Map<String, String> copies) async => Phone.android
      ? deleteMedia(copies.keys.toList())
      : await _ch.invokeMethod<bool>('photos.swap', {'copies': copies}) ?? false;

  @override
  Future<void> discardCopies(List<String> ids) => _ch.invokeMethod('photos.discard', {'ids': ids});

  @override
  Future<Scan?> scanDocument(String dir, String name) async {
    final r = await _ch.invokeMapMethod<String, Object?>('vault.scan', {'dir': dir, 'name': name});
    return r == null ? null : (file: r['file']! as String, bytes: r['bytes']! as int, pages: r['pages']! as int);
  }

  @override
  Future<int> pdfPages(String path) async => await _ch.invokeMethod<int>('pdf.pages', {'path': path}) ?? 0;
  @override
  Future<Uint8List?> pdfPage(String path, int page, int size) =>
      _ch.invokeMethod('pdf.page', {'path': path, 'page': page, 'size': size});

  @override
  Future<String?> createBackup(String name) => _ch.invokeMethod('vault.create', {'name': name});
  @override
  Future<String?> chooseBackup() => _ch.invokeMethod('vault.choose');
  @override
  Future<int> writeBackup(String uri, String dir, List<String> files, String index, String password,
      void Function(double) onProgress) async {
    _progress = onProgress;
    try {
      return (await _ch.invokeMethod<int>('vault.write',
          {'uri': uri, 'dir': dir, 'files': files, 'index': index, 'password': password}))!;
    } finally {
      _progress = null;
    }
  }

  @override
  Future<bool> finishBackup(String uri) async =>
      Phone.android || (await _ch.invokeMethod<bool>('vault.finish', {'uri': uri}) ?? false);

  @override
  Future<void> readBackup(String uri, String dir, String password, void Function(double) onProgress) async {
    _progress = onProgress;
    try {
      await _ch.invokeMethod('vault.read', {'uri': uri, 'dir': dir, 'password': password});
    } finally {
      _progress = null;
    }
  }

  @override
  Future<Access> contactAccess({bool ask = false}) => _access('contacts', ask);
  @override
  Future<List<Person>> listContacts() async => [
        for (final m in (await _ch.invokeListMethod<Object?>('contacts.list'))!) Person.fromMap(m! as Map),
      ];
  @override
  Future<void> mergeContacts(String keep, List<String> others) =>
      _ch.invokeMethod('contacts.merge', {'keep': keep, 'others': others});
  @override
  Future<void> deleteContacts(List<String> ids) => _ch.invokeMethod('contacts.delete', {'ids': ids});
  @override
  Future<int> backupContacts(String path) async =>
      await _ch.invokeMethod<int>('contacts.backup', {'path': path}) ?? 0;

  @override
  Future<Access> calendarAccess({bool ask = false}) => _access('calendar', ask);
  @override
  Future<List<PastEvent>> listEvents(DateTime before) async => [
        for (final m in (await _ch.invokeListMethod<Object?>(
            'calendar.list', {'before': before.millisecondsSinceEpoch}))!.cast<Map>())
          PastEvent(m['id'] as String, m['title'] as String, m['calendar'] as String,
              DateTime.fromMillisecondsSinceEpoch(m['start'] as int)),
      ];
  @override
  Future<int> deleteEvents(List<String> ids) async =>
      await _ch.invokeMethod<int>('calendar.delete', {'ids': ids}) ?? 0;

  @override
  Future<({int total, int free})> disk() async {
    final r = (await _ch.invokeMapMethod<String, int>('disk.info'))!;
    return (total: r['total']!, free: r['free']!);
  }

  /// Chỉ Android: phiên bản hệ điều hành, mở trang cài đặt của app, cấm chụp màn hình.
  static Future<int> androidSdk() async => await _ch.invokeMethod<int>('device.sdk') ?? 0;
  static Future<void> openSettings() => _ch.invokeMethod('device.settings');
  static Future<void> secure(bool on) => _ch.invokeMethod('device.secure', {'on': on});

  @override
  Future<void> protect(String path) => _ch.invokeMethod('file.protect', {'path': path});
  @override
  Future<Uint8List?> fileImage(String path, int size, {required bool isVideo}) =>
      _ch.invokeMethod('file.image', {'path': path, 'size': size, 'video': isVideo});
}

/// Câu báo lỗi cho người dùng.
String errorText(Object e) =>
    e is PlatformException && (e.message ?? '').isNotEmpty ? e.message! : 'Something went wrong. Please try again.';
