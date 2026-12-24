import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../beauty/face_outline.dart';
import '../engine/effects.dart';
import '../engine/photo.dart';
import '../engine/renderer.dart';
import '../models/edit_state.dart';
import '../video/tracks.dart';

/// Những gì tự tìm được trong ảnh. [numbers] là chữ có số, email hoặc link.
enum Target {
  faces('Faces', 'face', 'faces'),
  text('All text', 'text area', 'text areas'),
  numbers('Numbers & emails', 'number or email', 'numbers or emails'),
  plates('License plates', 'license plate', 'license plates'),
  codes('QR & barcodes', 'code', 'codes');

  const Target(this.label, this.one, this.many);
  final String label, one, many;
  bool get isPro => this != faces;
}

class VisionUnsupported implements Exception {}

/// Một vùng tìm được: 4 góc (trên-trái, trên-phải, dưới-phải, dưới-trái), tỉ lệ 0..1 theo ảnh gốc.
class Detection {
  const Detection(this.target, this.corners, {this.text = '', this.eyes});
  final Target target;
  final List<Offset> corners;
  final String text;

  /// Hai mắt, trái rồi phải theo chiều nhìn ảnh. Chỉ có với mặt nhìn thấy rõ mắt.
  final (Offset, Offset)? eyes;
}

/// Thông tin ghi kèm trong file ảnh, người nhận ảnh gốc đọc được.
class PhotoInfo {
  const PhotoInfo({this.latitude, this.longitude, this.date, this.camera});
  final double? latitude, longitude;
  final String? date, camera;
  bool get hasLocation => latitude != null && longitude != null;
  bool get isEmpty => !hasLocation && date == null && camera == null;
}

/// Nhận diện chạy hoàn toàn trên máy (Apple Vision trên iOS). Ảnh không được gửi đi đâu.
class Vision {
  static Vision instance = Vision();
  static const _ch = MethodChannel('blur_pic_censor/vision');

  Future<List<Detection>> detect(Photo photo, Set<Target> targets) async {
    if (targets.isEmpty) return const [];
    final native = {
      for (final t in targets) switch (t) { Target.faces => 'faces', Target.codes => 'codes', _ => 'text' },
    };
    final img = await _scaled(photo, 2048);
    final List<Object?> raw;
    try {
      raw = await _call<List<Object?>>('detect', {...await _rgba(img), 'kinds': native.toList()}) ?? const [];
    } finally {
      img.dispose();
    }
    final out = <Detection>[];
    for (final e in raw.cast<Map<Object?, Object?>>()) {
      final pts = (e['points']! as List).cast<double>();
      final corners = [for (var i = 0; i < 8; i += 2) Offset(pts[i], pts[i + 1])];
      final text = e['text'] as String? ?? '';
      switch (e['kind']) {
        case 'faces':
          final e4 = (e['eyes'] as List?)?.cast<double>();
          out.add(Detection(Target.faces, corners,
              eyes: e4 == null ? null : (Offset(e4[0], e4[1]), Offset(e4[2], e4[3]))));
        case 'codes':
          out.add(Detection(Target.codes, corners));
        case 'text':
          if (targets.contains(Target.text)) {
            out.add(Detection(Target.text, corners, text: text));
          } else if (targets.contains(Target.plates) && isPlate(text)) {
            out.add(Detection(Target.plates, corners, text: text));
          } else if (targets.contains(Target.numbers) && isSensitive(text)) {
            out.add(Detection(Target.numbers, corners, text: text));
          }
      }
    }
    final faces = out.where((d) => d.target == Target.faces).toList();
    final keep = distinctFaces([for (final d in faces) Rect.fromPoints(d.corners[0], d.corners[2])]);
    return [for (final i in keep) faces[i], ...out.where((d) => d.target != Target.faces)];
  }

  /// Mặt nạ nền, hoặc null nếu không thấy người/vật nổi bật.
  Future<ui.Image?> backgroundMask(Photo photo) async {
    final img = await _scaled(photo, 1024);
    try {
      final r = await subjectAlpha(img);
      return r == null ? null : await imageFromRgba(maskToBackground(r.alpha), r.w, r.h);
    } finally {
      img.dispose();
    }
  }

  /// Mức thuộc về người (0..255) của từng điểm, hoặc null nếu không thấy ai.
  Future<({Uint8List alpha, int w, int h})?> subjectAlpha(ui.Image img) async {
    final r = await _call<Map<Object?, Object?>>('subjectMask', await _rgba(img));
    if (r == null) return null;
    return (alpha: r['bytes']! as Uint8List, w: r['width']! as int, h: r['height']! as int);
  }

  /// Lưới 468 điểm của từng khuôn mặt, tọa độ 0..1 theo ảnh.
  Future<List<List<Offset>>> meshes(Photo photo) async {
    final img = await _scaled(photo, 2048);
    try {
      final r = await _call<List<Object?>>('meshes', await _rgba(img)) ?? const [];
      final size = Size(img.width.toDouble(), img.height.toDouble());
      return [for (final f in r) ?meshFrom(f, size)];
    } finally {
      img.dispose();
    }
  }

  /// Vị trí, ngày chụp và máy ảnh ghi trong file.
  Future<PhotoInfo> metadata(String path) async {
    final r = await _call<Map<Object?, Object?>>('metadata', {'path': path});
    return PhotoInfo(
        latitude: r?['latitude'] as double?, longitude: r?['longitude'] as double?,
        date: r?['date'] as String?, camera: r?['camera'] as String?);
  }

  Future<bool> encodeJpeg(Uint8List rgba, int w, int h, String path) async {
    try {
      return await _ch.invokeMethod<bool>(
              'encodeJpeg', {'bytes': rgba, 'width': w, 'height': h, 'quality': 0.92, 'path': path}) ??
          false;
    } catch (_) {
      return false; // nơi gọi sẽ lưu PNG
    }
  }

  static Future<T?> _call<T>(String method, Object args) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      throw VisionUnsupported();
    } on PlatformException catch (e) {
      if (e.code == 'unsupported') throw VisionUnsupported();
      rethrow;
    }
  }

  static Future<ui.Image> _scaled(Photo p, double side) => renderDocument(p, const EditState(), maxSide: side);

  static Future<Map<String, Object>> _rgba(ui.Image i) async =>
      {'bytes': (await i.toByteData())!.buffer.asUint8List(), 'width': i.width, 'height': i.height};
}

/// Từ mặt nạ chủ thể (0..255) sang ảnh RGBA trắng có độ đục = phần nền (đã nhân alpha).
Uint8List maskToBackground(Uint8List mask) {
  final out = Uint32List(mask.length);
  for (var i = 0; i < mask.length; i++) {
    out[i] = (255 - mask[i]) * 0x01010101;
  }
  return out.buffer.asUint8List();
}

final _email = RegExp(r'\S+@\S+\.\S+');
final _link = RegExp(r'https?://|www\.|\b[a-z0-9-]+\.(com|net|org|io|app|vn)\b', caseSensitive: false);
final _date = RegExp(r'\b\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}\b|\b\d{4}[/.-]\d{1,2}[/.-]\d{1,2}\b');
int _digits(String t) => RegExp(r'\d').allMatches(t).length;

/// Có ít nhất 4 chữ số (điện thoại, thẻ, biển số, mã...), hoặc email/link.
bool isSensitive(String t) => _digits(t) >= 4 || _email.hasMatch(t) || _link.hasMatch(t);

/// Dòng chữ trông giống biển số xe: chữ HOA lẫn số, 5-9 ký tự, tối đa 3 cụm.
bool isPlate(String t) {
  final s = t.trim();
  if (!RegExp(r'^[A-Z0-9][A-Z0-9 .·\-]{3,11}[A-Z0-9]$').hasMatch(s) || _date.hasMatch(s)) return false;
  final c = s.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  final d = _digits(c);
  return c.length >= 5 && c.length <= 9 && d >= 2 && d <= 7 && d < c.length &&
      !RegExp(r'^[A-Z] \d{3,} \d').hasMatch(s) &&
      s.split(RegExp(r'[ .·\-]+')).length <= 3;
}

/// Loại thông tin riêng tư đọc được từ một dòng chữ.
enum InfoKind {
  card('Card number'), phone('Phone number'), email('Email address'), link('Web link'),
  plate('License plate'), date('Date'), number('ID or other number');

  const InfoKind(this.label);
  final String label;
}

InfoKind? infoKind(String t) {
  if (_email.hasMatch(t)) return InfoKind.email;
  final run = RegExp(r'\d(?:[ -]?\d){12,18}').firstMatch(t)?.group(0)?.replaceAll(RegExp(r'\D'), '');
  if (run != null && _luhn(run)) return InfoKind.card;
  if (_link.hasMatch(t)) return InfoKind.link;
  if (_date.hasMatch(t)) return InfoKind.date;
  final phone = RegExp(r'\+?\(?\d[\d ().-]{6,17}\d').firstMatch(t)?.group(0);
  // Chữ hoa đứng ngay trước số ("X 0482 7719") là số giấy tờ, không phải điện thoại.
  if (phone != null && !RegExp(r'^[A-Z]{1,3} ?\d').hasMatch(t.trim()) && (phone.startsWith('+') || phone.startsWith('0') || RegExp(r'[ ().-]').hasMatch(phone))) {
    final n = _digits(phone);
    if (n >= 7 && n <= 15) return InfoKind.phone;
  }
  if (isPlate(t)) return InfoKind.plate;
  return _digits(t) >= 4 ? InfoKind.number : null;
}

/// Phép kiểm tra mà mọi số thẻ thanh toán thật đều thỏa.
bool _luhn(String n) {
  var sum = 0;
  for (var i = 0; i < n.length; i++) {
    var d = int.parse(n[n.length - 1 - i]);
    if (i.isOdd) d = d > 4 ? d * 2 - 9 : d * 2;
    sum += d;
  }
  return sum % 10 == 0;
}

/// Biến vùng tìm được thành hình che, nới rộng một chút để không hở mép.
ShapeItem shapeFor(Detection d, EditState s, Size source, EffectSpec fx) {
  final c = [
    for (final p in d.corners) sourceToDoc(s, source, Offset(p.dx * source.width, p.dy * source.height)),
  ];
  final center = (c[0] + c[1] + c[2] + c[3]) / 4;
  final w = ((c[1] - c[0]).distance + (c[2] - c[3]).distance) / 2;
  final h = ((c[3] - c[0]).distance + (c[2] - c[1]).distance) / 2;
  if (d.target == Target.faces) {
    // Khung mặt của Vision chỉ từ lông mày tới cằm: nới và dịch lên để che cả trán và tóc.
    final level = math.max(fx.level, EffectBank.levelForFace(fx.kind, w * 1.3 / source.longestSide));
    final up = (c[0] + c[1]) / 2 - center;
    return ShapeItem(EditItem.newId(),
        center: center + up * 0.22, size: Size(w * 1.3, h * 1.5),
        angle: math.atan2((c[1] - c[0]).dy, (c[1] - c[0]).dx),
        kind: ShapeKind.oval, fx: fx.copyWith(level: level), softness: 0.4);
  }
  final pad = math.min(w, h) * 0.25;
  return ShapeItem(EditItem.newId(),
      center: center, size: Size(w + pad, h + pad),
      angle: math.atan2((c[1] - c[0]).dy, (c[1] - c[0]).dx),
      kind: ShapeKind.rect, fx: fx);
}

/// Emoji phủ kín khuôn mặt, nghiêng theo mặt.
StickerItem emojiFor(Detection d, EditState s, Size source, String emoji) {
  final a = shapeFor(d, s, source, const EffectSpec(EffectKind.solid));
  // Hình emoji tròn nên lấy cạnh lớn để che đủ cả trán lẫn cằm.
  return StickerItem(EditItem.newId(),
      center: a.center, size: stickerSize(emoji, StickerStyle.emoji, a.size.longestSide * 1.05),
      angle: a.angle, text: emoji, style: StickerStyle.emoji);
}

/// Dải đen ngang mắt.
ShapeItem eyeBarFor(Detection d, EditState s, Size source) {
  Offset doc(Offset p) => sourceToDoc(s, source, Offset(p.dx * source.width, p.dy * source.height));
  final c = d.corners.map(doc).toList();
  // Không thấy rõ mắt thì đoán: mắt nằm ở khoảng 1/3 trên của khung mặt.
  final (l, r) = d.eyes == null
      ? (Offset.lerp(Offset.lerp(c[0], c[3], 0.36), Offset.lerp(c[1], c[2], 0.36), 0.28)!,
          Offset.lerp(Offset.lerp(c[0], c[3], 0.36), Offset.lerp(c[1], c[2], 0.36), 0.72)!)
      : (doc(d.eyes!.$1), doc(d.eyes!.$2));
  final w = (c[1] - c[0]).distance;
  return ShapeItem(EditItem.newId(),
      center: (l + r) / 2, size: Size(w * 1.05, w * 0.3), angle: math.atan2((r - l).dy, (r - l).dx),
      kind: ShapeKind.rect, fx: const EffectSpec(EffectKind.solid));
}
