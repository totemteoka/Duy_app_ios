import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sunny_reel/camcorder.dart';
import 'package:sunny_reel/film.dart';
import 'package:sunny_reel/look.dart';
import 'package:sunny_reel/outfit.dart';
import 'package:sunny_reel/reel_store.dart';

void main() {
  test('iPhone cầm ngang bấm quay thì màn hình không lật ngược', () {
    expect(Film.screenTurn(DeviceOrientation.landscapeLeft), [DeviceOrientation.landscapeRight]);
    expect(Film.screenTurn(DeviceOrientation.landscapeRight), [DeviceOrientation.landscapeLeft]);
    expect(Film.screenTurn(DeviceOrientation.portraitUp), [DeviceOrientation.portraitUp]);
    expect(Film.screenTurn(DeviceOrientation.portraitDown), Film.turns);
    expect(Film.screenTurn(null), Film.turns);
  });

  test('chỉ giữ phần giữa 4:3', () {
    expect(Film.crop(const Size(1920, 1080)), const Rect.fromLTWH(240, 0, 1440, 1080));
    expect(Film.crop(const Size(1080, 1920)), const Rect.fromLTWH(0, 555, 1080, 810));
    expect(Film.crop(const Size(400, 300)), const Rect.fromLTWH(0, 0, 400, 300));
    expect(Camcorder.lcd.aspectRatio, closeTo(Film.aspect, 1e-9));
  });

  test('ngày chụp đọc từ tên file, không dính số 4 của mp4', () {
    final t = DateTime(2026, 12, 25, 9, 5);
    for (final n in ['${t.millisecondsSinceEpoch}.mp4', '${t.millisecondsSinceEpoch}.jpg', 'movie_${t.millisecondsSinceEpoch}.mp4']) {
      expect(Shot.timeOf(n), t);
    }
    expect(stampText(t), 'DEC 25 2026   09:05');
  });

  test('ma trận màu đủ 20 số và không làm mất độ đục', () {
    for (final l in Look.all) {
      expect(l.matrix.length, 20, reason: l.name);
      expect(l.matrix.sublist(15), [0, 0, 0, 1, 0]);
    }
  });

  test('nhãn dán đi theo bộ phận nó dính khi đổi dáng cầm', () {
    const p = Pose.upright;
    expect(Pose.wide.sticker(const Offset(900, 600)), const Offset(900, 600));
    // Trên tay cầm, thân máy, viền màn hình.
    expect(p.onGrip(const Rect.fromLTRB(1288, 179, 1426, 757)).contains(p.sticker(const Offset(1362, 700))), isTrue);
    expect(const Rect.fromLTRB(58, 608, 564, 906).contains(p.sticker(const Offset(1000, 640))), isTrue);
    for (final at in [const Offset(150, 300), const Offset(790, 300), const Offset(400, 625), const Offset(400, 130)]) {
      final o = p.sticker(at);
      expect((Offset.zero & p.size).contains(o), isTrue);
      expect(const Rect.fromLTRB(95, 65, 685, 505).contains(o), isFalse, reason: '$at che hình');
    }
  });

  for (final pose in [Pose.wide, Pose.upright]) {
  testWidgets('bấm nút nào chạy đúng việc đó, ${pose.isUpright ? 'cầm dọc' : 'cầm ngang'}', (tester) async {
    tester.view.physicalSize = pose.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final did = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Camcorder(
            pose: pose,
            outfit: Outfit(),
            screen: const SizedBox(), tape: 'Summer 88', recording: false,
            onBack: () => did.add('back'), onPlay: () => did.add('play'), onNext: () => did.add('next'),
            onFlip: () => did.add('flip'), onRec: () => did.add('rec'), onTape: () => did.add('tape'), onZoom: (d) => did.add(d > 0 ? 'in' : 'out'))));
    for (final p in [for (final x in [898.0, 961.0, 1024.0, 1087.0]) pose.key(x).center, pose.onGrip(const Rect.fromLTWH(1312, 255, 92, 100)).center]) {
      await tester.tapAt(p);
    }
    await tester.dragFrom(pose.zoom.center, const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(did.toSet().toList(), ['back', 'play', 'next', 'flip', 'rec', 'in']);
  });
  }
}
