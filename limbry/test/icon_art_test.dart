// Vẽ nhân vật nền trong cho icon. Chạy qua tool/art/icon.py.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:limbry/models/pose.dart';
import 'package:limbry/widgets/figure.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('icon', () async {
    const pose = Pose(hip: Offset(0, 1.0), handN: Offset(.5, 1.9), handF: Offset(-.46, 1.94), footN: Offset(.34, .2), footF: Offset(-.26, .34), kneeF: Offset(-.3, .72));
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)
      ..scale(620, -620)
      ..translate(.826, -2.12);
    paintFigure(c, jointsOf(pose, pose, 0, front: true), const Look(hair: 0, hairColor: 1, shirt: 1, build: .5), front: true, mood: 1);
    final img = await rec.endRecording().toImage(1024, 1024);
    final s = base64Encode((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    for (var k = 0; k * 8000 < s.length; k++) {
      // ignore: avoid_print
      print('PNG|0|${s.substring(k * 8000, (k + 1) * 8000 > s.length ? s.length : (k + 1) * 8000)}|');
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  });
}
