import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:blur_pic_censor/engine/effects.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/services/vision.dart';
import 'package:flutter/painting.dart';

/// Vị trí thật của các vật trong tool/sample_photo.png (1500x2000).
Detection box(Target t, double l, double top, double r, double b, [String text = '']) => Detection(
    t, [Offset(l / 1500, top / 2000), Offset(r / 1500, top / 2000), Offset(r / 1500, b / 2000), Offset(l / 1500, b / 2000)],
    text: text);

final sampleDetections = [
  box(Target.faces, 330, 740, 670, 1150),
  box(Target.faces, 840, 670, 1180, 1080),
  box(Target.numbers, 474, 1724, 790, 1762, '555-0142-8890'),
  box(Target.numbers, 474, 1786, 868, 1824, 'anna@example.com'),
];

/// Thay cho Apple Vision khi chạy trên Windows.
class FakeVision extends Vision {
  FakeVision([this.found]);
  final List<Detection>? found;
  @override
  Future<List<Detection>> detect(Photo photo, Set<Target> targets) async =>
      (found ?? sampleDetections).where((d) => targets.contains(d.target)).toList();
  @override
  Future<({Uint8List alpha, int w, int h})?> subjectAlpha(ui.Image img) async => null;
  @override
  Future<bool> encodeJpeg(Uint8List rgba, int w, int h, String path) async => false;
}

Future<Photo> samplePhoto() => Photo.open(File('tool/sample_photo.png').absolute.path);

/// Ảnh [w]x[h] mà màu cho biết tọa độ: đỏ = x, xanh lá = y.
Future<Photo> coordinatePhoto(int w, int h) async {
  final b = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      b[i] = x * 255 ~/ w;
      b[i + 1] = y * 255 ~/ h;
      b[i + 3] = 255;
    }
  }
  return Photo(await imageFromRgba(b, w, h));
}

class Pixels {
  Pixels(this.w, this.h, this._d);
  final int w, h;
  final Uint8List _d;
  static Future<Pixels> of(ui.Image i) async =>
      Pixels(i.width, i.height, (await i.toByteData())!.buffer.asUint8List());
  List<int> at(num x, num y) => _d.sublist((y.toInt() * w + x.toInt()) * 4, (y.toInt() * w + x.toInt()) * 4 + 3);
}
