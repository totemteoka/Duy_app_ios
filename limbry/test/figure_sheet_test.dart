// Vẽ mọi động tác đúng và sai ra ảnh để soát bằng mắt:
//   flutter test --platform chrome test/figure_sheet_test.dart
// Thêm --dart-define=MUSCLES=true để vẽ cơ đang làm việc trên bản đúng.
// Thêm --dart-define=FROM=30 để chỉ vẽ từ động tác thứ 30.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limbry/models/exercises.dart';
import 'package:limbry/models/muscles.dart';
import 'package:limbry/models/pose.dart';
import 'package:limbry/widgets/figure.dart';

void main() {
  test('sheet', () async {
    const w = 210.0, h = 210.0;
    const muscles = bool.fromEnvironment('MUSCLES');
    final rows = <(String, Move, Spot?, List<Spot>, MuscleWork?)>[
      for (final e in exercises.skip(const int.fromEnvironment('FROM'))) ...[
        (e.name, e.move, null, muscles ? const [] : e.guide, muscles ? workOf(e.id) : null),
        if (!muscles)
          for (final m in e.mistakes) ('x ${m.title}', m.move, m.spot, const [], null),
      ]
    ];
    const perRow = 4; // mỗi động tác 2 khung hình
    for (var page = 0; page * 28 < rows.length; page++) {
      final part = rows.skip(page * 28).take(28).toList();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawColor(const Color(0xFFBFD8A0), BlendMode.src);
      for (final (i, r) in part.indexed) {
        for (var f = 0; f < 2; f++) {
          c.save();
          c.translate((i % perRow) * w * 2 + f * w, (i ~/ perRow) * h);
          FigurePainter(r.$2, ValueNotifier(r.$2.beat * f), mark: r.$3, guide: r.$4, work: r.$5, mood: r.$3 == null ? 0 : -1, look: Look(hair: i % 5, hairColor: i % 4, shirt: i % 6, skin: i % 5)).paint(c, const Size(w - 6, h - 22));
          c.restore();
        }
      }
      final img = await rec.endRecording().toImage((w * 2 * perRow).toInt(), (h * 7).toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final s = base64Encode(png!.buffer.asUint8List());
      // Chia nhỏ và nghỉ một nhịp vì cổng in của trình duyệt làm rơi chữ khi in quá nhanh.
      for (var k = 0; k * 8000 < s.length; k++) {
        // ignore: avoid_print
        print('PNG|$page|${s.substring(k * 8000, (k + 1) * 8000 > s.length ? s.length : (k + 1) * 8000)}|');
        await Future<void>.delayed(const Duration(milliseconds: 8));
      }
      // ignore: avoid_print
      print('NAMES|$page|${[for (final (i, r) in part.indexed) '$i ${r.$1}'].join('; ')}');
    }
  });
}
