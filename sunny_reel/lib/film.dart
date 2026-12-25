import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart' show Canvas, ColorFilter, FilterQuality, Paint, Rect, Size, debugPrint;

import 'look.dart';
import 'painter.dart';
import 'soundtrack.dart';
import 'title_card.dart';
import 'week_store.dart';

/// Tráng ảnh và video: cắt đúng phần nằm trong màn hình lật rồi phủ màu.
/// Phần video chạy ở Film.kt (Android) và FilmChannel.swift (iOS).
class Film {
  static const _ch = MethodChannel('sunnyreel/film');
  static const aspect = 4 / 3, _videoW = 960, _videoH = 720;

  /// Phần giữa có tỉ lệ 4:3, giống BoxFit.cover của hình xem trước.
  static Rect crop(Size s) {
    final w = min(s.width, s.height * aspect), h = w / aspect;
    return Rect.fromLTWH((s.width - w) / 2, (s.height - h) / 2, w, h);
  }

  /// Đặt trọn hình [s] vào khung [box], thừa thì để đen. Dùng cho ảnh và video lấy từ album.
  static Rect whole(Size s, Size box) {
    final k = min(box.width / s.width, box.height / s.height);
    return Rect.fromCenter(center: Rect.fromLTWH(0, 0, box.width, box.height).center, width: s.width * k, height: s.height * k);
  }

  static Future<void> photo(String from, String to, Look look, String? stamp, {bool fit = false, bool paint = false}) async {
    final codec = await ui.instantiateImageCodec(await File(from).readAsBytes());
    final source = (await codec.getNextFrame()).image;
    codec.dispose();
    final full = Size(source.width.toDouble(), source.height.toDouble());
    final part = fit ? ui.Offset.zero & full : crop(full);
    // Tranh từ album giữ tỉ lệ gốc thay vì thêm viền đen.
    final ratio = paint && fit ? part.width / part.height : aspect, longest = min(paint ? 1600 : 2400, part.longestSide.round());
    final w = ratio >= 1 ? longest : (longest * ratio).round(), h = (w / ratio).round();
    final size = Size(w.toDouble(), h.toDouble());
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)
      ..drawColor(const ui.Color(0xFF000000), ui.BlendMode.src)
      ..drawImageRect(
          source,
          part,
          fit ? whole(full, size) : ui.Offset.zero & size,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = ColorFilter.matrix(look.matrix));
    if (!paint) {
      if (look != Look.plain) paintGrain(canvas, size);
      FilmOverlay(look, stamp).paint(canvas, size);
    }
    final pic = rec.endRecording();
    final out = await pic.toImage(w, h);
    final raw = (await out.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer;
    for (final d in [source, out]) {
      d.dispose();
    }
    pic.dispose();
    final jpg = await Isolate.run(() {
      if (paint) paintPicture(raw.asUint8List(), w, h);
      return img.encodeJpg(img.Image.fromBytes(width: w, height: h, bytes: raw, numChannels: 4), quality: 92);
    });
    await File(to).writeAsBytes(jpg, flush: true);
  }

  static Future<void> video(String from, String to, Look look, String? stamp, {bool fit = false}) async {
    const size = Size(_videoW + .0, _videoH + .0);
    final rec = ui.PictureRecorder();
    FilmOverlay(look, stamp).paint(Canvas(rec), size);
    final pic = rec.endRecording();
    final out = await pic.toImage(_videoW, _videoH);
    final png = (await out.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    out.dispose();
    pic.dispose();
    final cover = File('$to.png');
    try {
      await cover.writeAsBytes(png);
      await _ch.invokeMethod('render', {
        'inputs': [from], 'output': to, 'matrix': look.matrix, 'overlay': cover.path, 'width': _videoW, 'height': _videoH, 'fit': fit,
      });
    } finally {
      cover.delete().ignore();
    }
  }

  static const _still = 2600;

  /// Dựng phim: tấm tiêu đề, rồi lần lượt ảnh và đoạn phim, kèm nhạc và tiếng máy chiếu.
  static Future<void> movie(List<String> shots, String to, {required TitleCard card, required Tune tune, required bool projector}) async {
    final pic = File('$to.png'), wav = File('$to.wav');
    try {
      final rec = ui.PictureRecorder();
      card.paint(Canvas(rec), Size(_videoW + .0, _videoH + .0));
      final drawn = rec.endRecording(), out = await drawn.toImage(_videoW, _videoH);
      await pic.writeAsBytes((await out.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      out.dispose();
      drawn.dispose();
      final all = [pic.path, ...shots];
      final sound = tune.file != null || projector;
      if (sound) {
        var ms = 0;
        for (final s in all) {
          ms += s.endsWith('.mp4') ? await _ch.invokeMethod<int>('length', {'input': s}) ?? 0 : _still;
        }
        Future<Uint8List> load(String n) async => Uint8List.sublistView(await rootBundle.load('assets/audio/$n.wav'));
        final a = tune.file == null ? null : await load(tune.file!), b = projector ? await load('projector') : null;
        await wav.writeAsBytes(await Isolate.run(() => mixWav(a, b, ms)));
      }
      await _ch.invokeMethod('render', {
        'inputs': all, 'output': to, 'width': _videoW, 'height': _videoH, 'fit': true, 'still': _still, if (sound) 'music': wav.path,
      });
    } finally {
      pic.delete().ignore();
      wav.delete().ignore();
    }
  }

  /// Đo màu và độ sáng của ảnh hoặc hình đại diện video.
  static Future<Scene> scene(Uint8List file) async {
    final codec = await ui.instantiateImageCodec(file, targetWidth: 48);
    final im = (await codec.getNextFrame()).image;
    codec.dispose();
    final px = (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    im.dispose();
    return Scene.of(px);
  }

  /// Khóa hoặc thả chiều màn hình. Android tự theo cảm biến kể cả khi máy đang khóa xoay, như app camera.
  static Future<void> holdTurn(bool hold, [DeviceOrientation? now]) async {
    try {
      if (Platform.isAndroid) {
        await _ch.invokeMethod('hold', {'on': hold});
      } else {
        await SystemChrome.setPreferredOrientations(hold ? screenTurn(now) : turns);
      }
    } catch (e) {
      debugPrint('Turn: $e');
    }
  }

  /// iOS gọi chiều ngang của thân máy và của màn hình ngược nhau: máy xoay trái thì màn hình là ngang phải.
  /// Không rõ hoặc cầm lộn đầu thì không khóa.
  static List<DeviceOrientation> screenTurn(DeviceOrientation? device) => switch (device) {
        DeviceOrientation.portraitUp => const [DeviceOrientation.portraitUp],
        DeviceOrientation.landscapeLeft => const [DeviceOrientation.landscapeRight],
        DeviceOrientation.landscapeRight => const [DeviceOrientation.landscapeLeft],
        _ => turns,
      };

  static const turns = [DeviceOrientation.portraitUp, DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight];

  static Future<Uint8List?> thumb(String video) => _ch.invokeMethod('thumb', {'input': video});
}
