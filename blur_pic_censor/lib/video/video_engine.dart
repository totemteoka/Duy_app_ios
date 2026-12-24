import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../engine/effects.dart';
import '../engine/renderer.dart';
import '../models/edit_state.dart';
import 'tracks.dart';

enum VideoFx {
  blur('Blur'),
  pixel('Pixelate'),
  solid('Solid'),
  emoji('Emoji', isPro: true);

  const VideoFx(this.label, {this.isPro = false});
  final String label;
  final bool isPro;
}

class VideoInfo {
  const VideoInfo(this.size, this.durationMs);
  final ui.Size size;
  final int durationMs;
}

/// Nhận một khung hình, trả về mảng RGBA cùng cỡ để thay, null để giữ nguyên, hoặc số ms để bỏ qua tới lúc đó.
typedef FrameWork = Future<Object?> Function(Map<String, Object?> frame);

/// Phần xử lý video chạy trên máy: AVFoundation (iOS), Media3 (Android).
class VideoEngine {
  static VideoEngine instance = VideoEngine();
  static const _ch = MethodChannel('blur_pic_censor/video');

  static void Function(double)? _onProgress;
  static FrameWork? _onFrame;

  Future<T> _run<T>(String method, Map<String, Object?> args, [void Function(double)? onProgress]) async {
    _ch.setMethodCallHandler((c) async => switch (c.method) {
          'progress' => _onProgress?.call((c.arguments as num).toDouble()),
          'frame' => _onFrame?.call((c.arguments as Map).cast<String, Object?>()),
          _ => null,
        });
    if (onProgress != null) _onProgress = onProgress;
    return (await _ch.invokeMethod<T>(method, args)) as T;
  }

  Future<VideoInfo> info(String path) async {
    final r = await _run<Map<Object?, Object?>>('info', {'path': path});
    return VideoInfo(
        ui.Size((r['width']! as int).toDouble(), (r['height']! as int).toDouble()), r['durationMs']! as int);
  }

  Future<ui.Image> frame(String path, int t, {int maxSide = 480}) async {
    final r = await _run<Map<Object?, Object?>>('frame', {'path': path, 't': t, 'maxSide': maxSide});
    return imageFromRgba(r['bytes']! as Uint8List, r['width']! as int, r['height']! as int);
  }

  /// Khoảng cách giữa hai lần tìm mặt. Video dài thì thưa hơn để không phải chờ quá lâu.
  static int stepFor(int durationMs) => (durationMs / 400).round().clamp(120, 400);

  Future<List<CoverTrack>> findFaces(String path, int durationMs, void Function(double) onProgress) async {
    final step = stepFor(durationMs);
    return buildTracks(await _scan(path, step, false, onProgress), step);
  }

  /// Mọi dòng chữ trong video; biển số được đánh dấu riêng.
  Future<List<CoverTrack>> findText(String path, int durationMs, void Function(double) onProgress) async {
    final step = stepFor(durationMs);
    return buildTextTracks(await _scan(path, step, true, onProgress), step);
  }

  Future<List<FaceSample>> _scan(String path, int step, bool text, void Function(double) onProgress) async {
    final r = await _run<List<Object?>>('scan', {'path': path, 'stepMs': step, 'text': text}, onProgress);
    return [
      for (final e in r.cast<Map<Object?, Object?>>())
        FaceSample(e['t']! as int, [
          for (var f = (e['faces']! as List).cast<double>(), i = 0; i + 3 < f.length; i += 4)
            ui.Rect.fromLTWH(f[i], f[i + 1], f[i + 2], f[i + 3]),
        ], (e['texts'] as List?)?.cast<String>() ?? const []),
    ];
  }

  /// Cho từng khung hình của đoạn [from]..[to] đi qua [work]. Có [out] thì ghi ra file, giữ nguyên tiếng;
  /// không có thì chỉ để xem thử. Trả về false nếu bị hủy.
  Future<bool> retouch(String path, FrameWork work,
      {String? out, required ui.Size size, required int from, required int to, required bool faces, bool mirror = false,
      bool mute = false, void Function(double)? onProgress}) async {
    _onFrame = work;
    try {
      return await _run<bool>('retouch', {
        'path': path, 'out': out, 'from': from, 'to': to, 'width': size.width.round(), 'height': size.height.round(),
        'faces': faces, 'mirror': mirror, 'mute': mute,
      }, onProgress ?? (_) {});
    } finally {
      if (_onFrame == work) _onFrame = null;
    }
  }

  Future<void> cancel() => _ch.invokeMethod('cancel');

  /// Độ mạnh so với bán kính vùng che, từ mức 1..10.
  static double strength(int level) => 0.25 + level * 0.075;

  /// Chỉ lấy đoạn từ [from] đến [to] (ms). Trả về đường dẫn file mới, null nếu bị hủy.
  Future<String?> export(String path, List<CoverTrack> tracks,
      {required VideoFx fx, required int level, required ui.Color color, required String emoji,
      required bool mute, required int durationMs, int from = 0, int? to, required void Function(double) onProgress}) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/export');
    await dir.create(recursive: true);
    final out = '${dir.path}/BlurVideo_${DateTime.now().microsecondsSinceEpoch}.mp4';
    final end = to ?? durationMs;
    final ok = await _run<bool>('export', {
      'from': from, 'to': end,
      'path': path, 'out': out, 'effect': fx.name, 'strength': strength(level), 'color': color.toARGB32(),
      'mute': mute, 'emoji': fx == VideoFx.emoji ? await emojiPng(emoji) : null,
      'tracks': [
        for (final t in tracks)
          if (t.hidden && t.visibleIn(from, end))
            // Chữ làm mờ vẫn có thể đoán ra, nên biển số và chữ luôn tô đặc.
            t.toNative(durationMs, from: from, solid: t.kind != TrackKind.face),
      ],
    }, onProgress);
    return ok ? out : null;
  }
}

Future<Uint8List> emojiPng(String emoji) async {
  const side = 320.0;
  final size = stickerSize(emoji, StickerStyle.emoji, side);
  final rec = ui.PictureRecorder();
  final h = size.height.ceil();
  paintSticker(ui.Canvas(rec),
      StickerItem(0, center: ui.Offset(side / 2, h / 2), size: size, text: emoji, style: StickerStyle.emoji));
  final img = await rec.endRecording().toImage(side.toInt(), h);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return png!.buffer.asUint8List();
}
