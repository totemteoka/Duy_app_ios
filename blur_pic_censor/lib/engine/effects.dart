import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../models/edit_state.dart';

/// Ảnh đã áp hiệu ứng cho toàn bộ khung hình. Vẽ một vùng che = tô vùng đó bằng ảnh này.
class EffectImage {
  EffectImage(this.image, this.scale, {this.smooth = true});
  final ui.Image image;

  /// Số điểm ảnh gốc ứng với một điểm ảnh của [image].
  final double scale;
  final bool smooth;
}

/// Tạo và giữ các ảnh hiệu ứng của một tấm ảnh.
///
/// Hiệu ứng tính trên bản thu nhỏ [_side] px: mờ/ô vuông không cần nhiều chi tiết hơn, và nhờ
/// dùng chung cho xem trước lẫn xuất file nên ảnh lưu ra giống hệt trên màn hình.
class EffectBank extends ChangeNotifier {
  EffectBank(this.source);
  final ui.Image source;

  static const _side = 1024;
  static const _capacity = 16;

  final _ready = <EffectSpec, EffectImage>{};
  final _running = <EffectSpec, Future<void>>{};
  Future<ui.Image>? _proxy;
  bool _disposed = false;

  /// Hiệu ứng đang dùng trong ảnh, không được xóa khỏi bộ nhớ.
  Set<EffectSpec> Function() inUse = () => const {};

  double get _proxyScale => math.max(1, math.max(source.width, source.height) / _side);

  /// Màu không ảnh hưởng tới ảnh hiệu ứng nên bỏ khỏi khóa.
  static EffectSpec _key(EffectSpec s) => EffectSpec(s.kind, level: s.level);

  /// Ảnh cho [spec]; chưa có thì tạo ở nền và tạm trả về mức gần nhất cùng kiểu.
  EffectImage? lookup(EffectSpec spec) {
    final k = _key(spec);
    final hit = _ready.remove(k);
    if (hit != null) return _ready[k] = hit; // đưa về cuối: mới dùng gần đây
    ensure({spec});
    EffectImage? best;
    var gap = 99;
    _ready.forEach((s, e) {
      final d = (s.level - k.level).abs();
      if (s.kind == k.kind && d < gap) {
        gap = d;
        best = e;
      }
    });
    return best;
  }

  Future<void> ensure(Iterable<EffectSpec> specs) => Future.wait([
        for (final k in specs.where((s) => s.kind != EffectKind.solid).map(_key).toSet())
          if (!_ready.containsKey(k)) _running[k] ??= _build(k),
      ]);

  Future<void> _build(EffectSpec k) async {
    try {
      final e = await _make(k);
      if (_disposed) {
        e.image.dispose();
        return;
      }
      _ready[k] = e;
      _evict(k);
      notifyListeners();
    } finally {
      _running.remove(k);
    }
  }

  void _evict(EffectSpec justAdded) {
    if (_ready.length <= _capacity) return;
    final keep = {justAdded, ...inUse().map(_key)};
    for (final k in _ready.keys.toList()) {
      if (_ready.length <= _capacity) break;
      if (!keep.contains(k)) _ready.remove(k)!.image.dispose();
    }
  }

  /// Độ nhòe (sigma) và cỡ ô vuông, tính theo ảnh cạnh dài 1024.
  static double sigma(int level) => 3 * math.pow(1.36, level - 1).toDouble();
  static double block(int level) => 8 * math.pow(1.3, level - 1).toDouble();

  /// Mức nhẹ nhất đủ để không nhận ra khuôn mặt rộng [width] (tính theo cạnh dài ảnh = 1).
  static int levelForFace(EffectKind kind, double width) {
    final need = width * _side / 9;
    for (var l = EffectSpec.minLevel; l < EffectSpec.maxLevel; l++) {
      if ((kind == EffectKind.blur ? sigma(l) : block(l)) >= need) return l;
    }
    return EffectSpec.maxLevel;
  }

  Future<EffectImage> _make(EffectSpec k) async {
    final proxy = await (_proxy ??= _shrink(source, 1 / _proxyScale));
    // Ảnh nhỏ hơn 1024 thì thu độ mạnh lại theo tỉ lệ.
    final unit = math.max(proxy.width, proxy.height) / _side;
    final cell = math.max(2.0, block(k.level) * unit);
    switch (k.kind) {
      case EffectKind.blur:
        return EffectImage(await _blur(proxy, sigma(k.level) * unit), _proxyScale);
      case EffectKind.pixel:
        return EffectImage(await _shrink(proxy, 1 / cell), _proxyScale * cell, smooth: false);
      case EffectKind.crystal:
        // Màu mỗi mảnh lấy từ ảnh đã làm nhòe để là màu trung bình, không lộ chi tiết.
        return _pixels(await _blur(proxy, cell / 3), (d, w, h) => crystalPixels(d, w, h, cell));
      case EffectKind.hex:
        return _pixels(await _blur(proxy, cell / 3), (d, w, h) => hexPixels(d, w, h, cell));
      case EffectKind.dots:
        return _pixels(await _blur(proxy, cell / 3), (d, w, h) => dotPixels(d, w, h, cell));
      case EffectKind.motion:
        return EffectImage(
            await _blur(proxy, sigma(k.level) * unit * 2.5, vertical: sigma(k.level) * unit * 0.6), _proxyScale);
      case EffectKind.glass:
        return _pixels(await _blur(proxy, cell / 4), (d, w, h) => glassPixels(d, w, h, cell * 1.6));
      case EffectKind.noise:
        return _pixels(proxy, (d, w, h) => noisePixels(w, h, math.max(2, (cell / 8).round())), dispose: false);
      case EffectKind.solid:
        throw StateError('solid has no image');
    }
  }

  static Future<ui.Image> _record(int w, int h, void Function(ui.Canvas) draw) async {
    final rec = ui.PictureRecorder();
    draw(ui.Canvas(rec));
    final pic = rec.endRecording();
    try {
      return await pic.toImage(w, h);
    } finally {
      pic.dispose();
    }
  }

  static Future<ui.Image> _shrink(ui.Image src, double scale) async {
    // Thu nhỏ nhiều lần, mỗi lần tối đa một nửa, để màu ô vuông là màu trung bình thật.
    var img = src;
    var left = scale;
    while (true) {
      final step = math.max(left, 0.5);
      final w = math.max(1, (img.width * step - 0.01).ceil()), h = math.max(1, (img.height * step - 0.01).ceil());
      final m = Float64List(16)..[0] = step..[5] = step..[10] = 1..[15] = 1;
      final next = await _record(w, h, (c) {
        c.drawRect(
            ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
            ui.Paint()
              ..shader = ui.ImageShader(img, ui.TileMode.clamp, ui.TileMode.clamp, m,
                  filterQuality: ui.FilterQuality.low));
      });
      if (!identical(img, src)) img.dispose();
      img = next;
      left /= step;
      if (left > 0.999) return img;
    }
  }

  static Future<ui.Image> _blur(ui.Image src, double sigma, {double? vertical}) => _record(src.width, src.height, (c) {
        final r = ui.Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble());
        c.clipRect(r);
        c.saveLayer(
            r,
            ui.Paint()
              ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: vertical ?? sigma, tileMode: ui.TileMode.clamp));
        c.drawImage(src, ui.Offset.zero, ui.Paint());
        c.restore();
      });

  Future<EffectImage> _pixels(ui.Image from, Uint8List Function(Uint8List, int, int) work, {bool dispose = true}) async {
    final w = from.width, h = from.height;
    final bytes = (await from.toByteData())!.buffer.asUint8List();
    if (dispose) from.dispose();
    final out = await _isolate(work, bytes, w, h);
    return EffectImage(await imageFromRgba(out, w, h), _proxyScale);
  }

  // Hàm static để closure gửi sang isolate không kéo theo `this`.
  static Future<Uint8List> _isolate(
          Uint8List Function(Uint8List, int, int) work, Uint8List d, int w, int h) =>
      Isolate.run(() => work(d, w, h));

  @override
  void dispose() {
    _disposed = true;
    for (final e in _ready.values) {
      e.image.dispose();
    }
    _ready.clear();
    _proxy?.then((i) => i.dispose());
    super.dispose();
  }
}

Future<ui.Image> imageFromRgba(Uint8List bytes, int w, int h) async {
  final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
  final desc = ui.ImageDescriptor.raw(buf, width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await desc.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  desc.dispose();
  buf.dispose();
  return frame.image;
}

/// Mảnh pha lê: mỗi điểm lấy màu của "hạt" gần nhất trên lưới xê dịch ngẫu nhiên.
Uint8List crystalPixels(Uint8List src, int w, int h, double cell) {
  final rnd = math.Random(7);
  final gw = (w / cell).ceil() + 2, gh = (h / cell).ceil() + 2;
  final sx = Float32List(gw * gh), sy = Float32List(gw * gh);
  final color = Uint32List(gw * gh);
  final s32 = src.buffer.asUint32List(src.offsetInBytes, w * h);
  for (var j = 0; j < gh; j++) {
    for (var i = 0; i < gw; i++) {
      final k = j * gw + i;
      sx[k] = (i - 1 + rnd.nextDouble()) * cell;
      sy[k] = (j - 1 + rnd.nextDouble()) * cell;
      color[k] = s32[sy[k].toInt().clamp(0, h - 1) * w + sx[k].toInt().clamp(0, w - 1)];
    }
  }
  final out = Uint32List(w * h);
  for (var y = 0; y < h; y++) {
    final cy = (y / cell).floor() + 1;
    for (var x = 0; x < w; x++) {
      final cx = (x / cell).floor() + 1;
      var best = double.infinity;
      var pick = 0;
      for (var j = math.max(0, cy - 1); j <= math.min(gh - 1, cy + 1); j++) {
        for (var i = math.max(0, cx - 1); i <= math.min(gw - 1, cx + 1); i++) {
          final k = j * gw + i;
          final dx = sx[k] - x, dy = sy[k] - y;
          final d = dx * dx + dy * dy;
          if (d < best) {
            best = d;
            pick = k;
          }
        }
      }
      out[y * w + x] = color[pick];
    }
  }
  return out.buffer.asUint8List();
}

/// Tổ ong: mỗi điểm lấy màu ở tâm ô lục giác chứa nó. [cell] = bề ngang ô.
Uint8List hexPixels(Uint8List src, int w, int h, double cell) {
  final s32 = src.buffer.asUint32List(src.offsetInBytes, w * h);
  final out = Uint32List(w * h);
  final rowH = cell * math.sqrt(3) / 2;
  for (var y = 0; y < h; y++) {
    final r0 = (y / rowH).floor();
    for (var x = 0; x < w; x++) {
      var best = double.infinity;
      var px = 0, py = 0;
      // Tâm các ô xếp so le; tâm gần nhất chính là ô lục giác chứa điểm này.
      for (var r = r0; r <= r0 + 1; r++) {
        final shift = r.isOdd ? cell / 2 : 0.0;
        final cx = ((x - shift) / cell).round() * cell + shift, cy = r * rowH;
        final d = (cx - x) * (cx - x) + (cy - y) * (cy - y);
        if (d < best) {
          best = d;
          px = cx.round();
          py = cy.round();
        }
      }
      out[y * w + x] = s32[py.clamp(0, h - 1) * w + px.clamp(0, w - 1)];
    }
  }
  return out.buffer.asUint8List();
}

/// Chấm tròn kiểu bảng đèn: mỗi ô một chấm mang màu trung bình, nền tối.
Uint8List dotPixels(Uint8List src, int w, int h, double cell) {
  final out = Uint8List(w * h * 4);
  final radius = cell * 0.46;
  for (var y = 0; y < h; y++) {
    final cy = ((y / cell).floor() + 0.5) * cell;
    for (var x = 0; x < w; x++) {
      final cx = ((x / cell).floor() + 0.5) * cell;
      final a = (cy.floor().clamp(0, h - 1) * w + cx.floor().clamp(0, w - 1)) * 4, b = (y * w + x) * 4;
      final d = math.sqrt((x + 0.5 - cx) * (x + 0.5 - cx) + (y + 0.5 - cy) * (y + 0.5 - cy));
      final k = (radius - d + 0.5).clamp(0.0, 1.0) * 0.82 + 0.18;
      for (var c = 0; c < 3; c++) {
        out[b + c] = (src[a + c] * k).round();
      }
      out[b + 3] = 255;
    }
  }
  return out;
}

/// Kính sọc: mỗi sọc là một thấu kính lật ngược hình phía sau, viền sọc hơi tối.
Uint8List glassPixels(Uint8List src, int w, int h, double rib) {
  final out = Uint8List(w * h * 4);
  for (var x = 0; x < w; x++) {
    final n = (x / rib).floor();
    final t = x / rib - n;
    final sx = ((n + 0.5 + (0.5 - t) * 2.4) * rib).round().clamp(0, w - 1);
    final shade = 1.08 - 0.3 * math.pow((t - 0.35).abs() * 1.5, 2);
    for (var y = 0; y < h; y++) {
      final a = (y * w + sx) * 4, b = (y * w + x) * 4;
      for (var c = 0; c < 3; c++) {
        out[b + c] = (src[a + c] * shade).round().clamp(0, 255);
      }
      out[b + 3] = 255;
    }
  }
  return out;
}

/// Nhiễu tivi: hoàn toàn ngẫu nhiên, không chứa thông tin của ảnh gốc.
Uint8List noisePixels(int w, int h, int grain) {
  final rnd = math.Random();
  final gw = w ~/ grain + 1;
  final row = Uint8List(gw);
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    if (y % grain == 0) {
      for (var i = 0; i < gw; i++) {
        row[i] = 30 + rnd.nextInt(200);
      }
    }
    for (var x = 0; x < w; x++) {
      final b = (y * w + x) * 4;
      out[b] = out[b + 1] = out[b + 2] = row[x ~/ grain];
      out[b + 3] = 255;
    }
  }
  return out;
}
