import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:blur_pic_censor/engine/effects.dart';
import 'package:blur_pic_censor/engine/editor_controller.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/engine/renderer.dart';
import 'package:blur_pic_censor/models/edit_state.dart';
import 'package:blur_pic_censor/services/vision.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const red = EffectSpec(EffectKind.solid, color: Color(0xFFFF0000));

Matcher near(List<int> c, [int tol = 6]) => predicate<List<int>>(
    (v) => [0, 1, 2].every((i) => (v[i] - c[i]).abs() <= tol), 'gần $c');

/// Màu của ảnh tọa độ 200x100 tại điểm gốc (x, y).
List<int> src(num x, num y) => [x * 255 ~/ 200, y * 255 ~/ 100, 0];

Future<Pixels> render(Photo p, EditState s, {double maxSide = double.infinity}) async {
  final i = await renderDocument(p, s, maxSide: maxSide);
  final px = await Pixels.of(i);
  i.dispose();
  return px;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const size = Size(200, 100);
  late Photo photo;
  setUp(() async => photo = await coordinatePhoto(200, 100));
  tearDown(() => photo.dispose());

  test('xoay và lật: ảnh vẽ ra khớp với phép đổi tọa độ', () async {
    var s = const EditState();
    final steps = [
      (EditState e) => e.rotatedCw(size),
      (EditState e) => e.flippedH(size),
      (EditState e) => e.rotatedCw(size),
      (EditState e) => e.rotatedCw(size),
      (EditState e) => e.flippedH(size),
      (EditState e) => e.rotatedCw(size),
    ];
    // Một nét cọ đánh dấu điểm (30, 20) của ảnh gốc phải bám theo điểm đó qua mọi bước.
    s = s.add(const StrokeItem(1, points: [Offset(30, 20)], width: 1));
    for (final step in steps) {
      s = step(s);
      final p = (s.items.single as StrokeItem).points.single;
      expect((p - sourceToDoc(s, size, const Offset(30, 20))).distance, lessThan(1e-6));
      final px = await render(photo, s);
      expect(Size(px.w.toDouble(), px.h.toDouble()), s.docSize(size));
      for (final q in const [Offset(30, 20), Offset(170, 80), Offset(100, 10)]) {
        final d = sourceToDoc(s, size, q);
        expect(px.at(d.dx.clamp(0, px.w - 1), d.dy.clamp(0, px.h - 1)), near(src(q.dx, q.dy)));
      }
    }
    expect((s.turns, s.flip), (0, false));
  });

  test('hình che phủ kín vùng của nó và không đụng chỗ khác', () async {
    final s = const EditState()
        .add(const ShapeItem(1, center: Offset(60, 50), size: Size(40, 40), kind: ShapeKind.oval, fx: red));
    final px = await render(photo, s);
    expect(px.at(60, 50), near([255, 0, 0]));
    expect(px.at(60, 33), near([255, 0, 0]));
    expect(px.at(43, 33), near(src(43, 33))); // góc ngoài hình bầu dục
    expect(px.at(150, 50), near(src(150, 50)));
  });

  test('viền mềm vẫn che kín phần giữa', () async {
    final s = const EditState().add(const ShapeItem(1,
        center: Offset(100, 50), size: Size(80, 80), kind: ShapeKind.oval, fx: red, softness: 1));
    final px = await render(photo, s);
    expect(px.at(100, 50), near([255, 0, 0]));
    expect(px.at(5, 50), near(src(5, 50)));
  });

  test('tẩy trả lại ảnh gốc', () async {
    final s = const EditState()
        .withFocus(const FocusFx(kind: FocusKind.full, fx: red, center: Offset(100, 50), radius: 10))
        .add(const StrokeItem(1, points: [Offset(20, 50), Offset(180, 50)], width: 20));
    final px = await render(photo, s);
    expect(px.at(100, 50), near(src(100, 50)));
    expect(px.at(100, 90), near([255, 0, 0]));
  });

  test('focus tròn giữ phần giữa, che phần ngoài', () async {
    final s = const EditState()
        .withFocus(const FocusFx(kind: FocusKind.circle, fx: red, center: Offset(100, 50), radius: 30));
    final px = await render(photo, s);
    expect(px.at(100, 50), near(src(100, 50)));
    expect(px.at(5, 50), near([255, 0, 0]));
  });

  test('focus: mọi hiệu ứng đều giữ nguyên phần cần rõ', () async {
    // Ca-rô 1px: chỗ nào bị làm mờ sẽ mất hẳn đen/trắng.
    final b = Uint8List(400 * 400 * 4);
    for (var i = 0; i < 400 * 400; i++) {
      final v = ((i % 400) + i ~/ 400).isEven ? 255 : 0;
      b.setAll(i * 4, [v, v, v, 255]);
    }
    final p = Photo(await imageFromRgba(b, 400, 400));
    for (final kind in [FocusKind.circle, FocusKind.band]) {
      for (final k in [EffectKind.blur, EffectKind.pixel, EffectKind.crystal, EffectKind.glass]) {
        final px = await render(p, const EditState().withFocus(
            FocusFx(kind: kind, fx: EffectSpec(k), center: const Offset(200, 200), radius: 80)));
        expect(px.at(200, 200), near([255, 255, 255]), reason: '$kind $k giữa');
        expect(px.at(201, 200), near([0, 0, 0]), reason: '$kind $k giữa');
        expect(px.at(200, 6).first, inInclusiveRange(80, 175), reason: '$kind $k ngoài');
      }
    }
    p.dispose();
  });

  // Trên màn hình ảnh luôn bị co và lệch lẻ pixel, mép hình phải khử răng cưa: đường vẽ khác hẳn 1:1.
  test('tỉ lệ lẻ: mặt nạ vẫn chừa đúng chỗ', () async {
    final p = Photo(await imageFromRgba(
        Uint8List.fromList([for (var i = 0; i < 400 * 400; i++) ...((i % 400) ~/ 20).isOdd ? [255, 255, 0, 255] : [0, 0, 255, 255]]), 400, 400));
    Future<List<int>> at(EditState s, Offset o) async {
      await p.effects.ensure(s.effects);
      final rec = PictureRecorder();
      final c = Canvas(rec)
        ..translate(10.37, 7.61)
        ..scale(0.613);
      paintDocument(c, p, s);
      final img = await rec.endRecording().toImage(270, 270);
      final d = (await img.toByteData())!;
      final x = (o.dx * 0.613 + 10.37).floor(), y = (o.dy * 0.613 + 7.61).floor();
      img.dispose();
      return [for (var k = 0; k < 3; k++) d.getUint8((y * 270 + x) * 4 + k)];
    }

    // Sọc 20px: giữa sọc còn nguyên màu tức là chưa bị che; nhòe hoặc đỏ tức là đã che.
    const clean = [0, 0, 255];
    for (final fx in [red, const EffectSpec(EffectKind.blur, level: 8), const EffectSpec(EffectKind.pixel, level: 8)]) {
      Future<void> check(String name, EditState s, Offset hidden, Offset shown) async {
        expect(await at(s, shown), near(clean), reason: '$name ${fx.kind} chỗ để rõ');
        expect(await at(s, hidden), isNot(near(clean, 40)), reason: '$name ${fx.kind} chỗ phải che');
      }

      for (final kind in [FocusKind.circle, FocusKind.band]) {
        await check('$kind', const EditState().withFocus(
            FocusFx(kind: kind, fx: fx, center: const Offset(210, 200), radius: 80)), const Offset(210, 6), const Offset(210, 200));
      }
      await check('oval', const EditState().add(ShapeItem(EditItem.newId(),
          kind: ShapeKind.oval, center: const Offset(200, 200), size: const Size(200, 200), softness: 0.5, fx: fx)),
          const Offset(210, 200), const Offset(90, 90));
      await check('nét', const EditState().add(StrokeItem(EditItem.newId(),
          width: 80, softness: 0.5, fx: fx, points: const [Offset(120, 120), Offset(280, 280)])),
          const Offset(210, 200), const Offset(290, 120));
    }
    p.dispose();
  });

  test('mặt to thì tự che mạnh hơn', () {
    Detection face(double w) => Detection(Target.faces, [const Offset(.1, .1), Offset(.1 + w, .1), Offset(.1 + w, .5), const Offset(.1, .5)]);
    int level(double w) => EditorController.newShapes([face(w)], const EditState(), size, const EffectSpec(EffectKind.blur, level: 3)).single.fx.level;
    expect(level(.4), greaterThan(level(.05)));
    expect(level(.05), greaterThanOrEqualTo(3));
  });

  test('tách nền: chỉ che phần nền', () async {
    // Chủ thể là nửa trái.
    final mask = Uint8List.fromList([for (var i = 0; i < 20 * 10; i++) i % 20 < 10 ? 255 : 0]);
    photo.backgroundMask = await imageFromRgba(maskToBackground(mask), 20, 10);
    final s = const EditState()
        .withFocus(const FocusFx(kind: FocusKind.subject, fx: red, center: Offset.zero, radius: 1));
    final px = await render(photo, s);
    expect(px.at(40, 50), near(src(40, 50)));
    expect(px.at(160, 50), near([255, 0, 0]));
    final turned = await render(photo, s.rotatedCw(size).rotatedCw(size));
    expect(turned.at(160, 50), near(src(39, 49)));
    expect(turned.at(40, 50), near([255, 0, 0]));
  });

  test('cắt và thu nhỏ', () async {
    final s = const EditState().withCrop(const Rect.fromLTWH(100, 20, 80, 40));
    final px = await render(photo, s);
    expect((px.w, px.h), (80, 40));
    expect(px.at(10, 10), near(src(110, 30)));
    final small = await render(photo, s, maxSide: 40);
    expect((small.w, small.h), (40, 20));
  });

  test('ô vuông là màu trung bình, mọi kiểu che đều xóa chi tiết nhỏ', () async {
    // Ca-rô đen trắng 1px: hiệu ứng tốt phải ra màu xám gần như đều.
    final b = Uint8List(1024 * 1024 * 4);
    for (var i = 0; i < 1024 * 1024; i++) {
      final v = ((i % 1024) + i ~/ 1024).isEven ? 255 : 0;
      b.setAll(i * 4, [v, v, v, 255]);
    }
    final p = Photo(await imageFromRgba(b, 1024, 1024));
    for (final k in [EffectKind.blur, EffectKind.pixel, EffectKind.crystal, EffectKind.glass]) {
      final s = const EditState()
          .withFocus(FocusFx(kind: FocusKind.full, fx: EffectSpec(k), center: Offset.zero, radius: 1));
      final px = await render(p, s);
      for (final q in const [Offset(100, 100), Offset(511, 300), Offset(900, 777)]) {
        expect(px.at(q.dx, q.dy).first, inInclusiveRange(80, 175), reason: k.name);
      }
    }
    p.dispose();
  });

  test('nhiễu tivi không chứa thông tin ảnh gốc', () async {
    await photo.effects.ensure({const EffectSpec(EffectKind.noise)});
    final px = await render(photo, const EditState()
        .withFocus(const FocusFx(kind: FocusKind.full, fx: EffectSpec(EffectKind.noise), center: Offset.zero, radius: 1)));
    final c = px.at(10, 90);
    expect(c[0] == c[1] && c[1] == c[2], isTrue);
  });

  group('thao tác', () {
    late EditorController c;
    setUp(() => c = EditorController(photo, tool: Tool.shape));
    tearDown(() => c.dispose());

    test('kéo tạo hình, kéo tiếp để di chuyển, mỗi lần là một bước Undo', () {
      c.dragStart(const Offset(20, 20), 1);
      c.dragUpdate(const Offset(50, 40), 1);
      c.dragUpdate(const Offset(60, 60), 1);
      c.dragEnd(1);
      final s = c.selected! as ShapeItem;
      expect(s.size, const Size(40, 40));
      c.dragStart(const Offset(40, 40), 1);
      c.dragUpdate(const Offset(50, 40), 1);
      c.dragUpdate(const Offset(5000, 40), 1); // kéo quá mép: tâm vẫn nằm trong ảnh
      c.dragEnd(1);
      expect((c.selected! as ShapeItem).center, const Offset(200, 40));
      c.undo();
      expect((c.state.items.single as ShapeItem).center, const Offset(40, 40));
      c.undo();
      expect(c.state.items, isEmpty);
      expect(c.canUndo, isFalse);
      c.redo();
      expect(c.state.items, hasLength(1));
    });

    test('đổi cỡ hình đã xoay: góc đối diện đứng yên', () {
      final s = ShapeItem(99, center: const Offset(100, 50), size: const Size(60, 60),
          angle: math.pi / 6, kind: ShapeKind.rect, fx: red);
      c.apply(c.state.add(s));
      c.tap(const Offset(100, 50), 1);
      final anchor = s.corners[0], grip = s.corners[2];
      c.dragStart(grip, 1);
      c.dragUpdate(grip + const Offset(12, 9), 1);
      c.dragEnd(1);
      final n = c.selected! as ShapeItem;
      expect((n.corners[0] - anchor).distance, lessThan(1e-6));
      expect((n.corners[2] - grip - const Offset(12, 9)).distance, lessThan(1e-6));
    });

    test('ngón thứ hai chạm vào thì bỏ nét đang vẽ', () {
      c.tool = Tool.brush;
      c.dragStart(const Offset(10, 10), 1);
      c.dragUpdate(const Offset(30, 10), 1);
      c.dragCancel();
      expect(c.state.items, isEmpty);
      expect(c.canUndo, isFalse);
    });

    test('kéo thanh độ mạnh chỉ tạo một bước Undo', () {
      c.tap(const Offset(100, 50), 1);
      for (var l = 1; l <= 9; l++) {
        c.setFx(c.activeFx.copyWith(level: l), live: true);
      }
      c.endLive();
      expect((c.selected! as ShapeItem).fx.level, 9);
      c.undo();
      expect((c.state.items.single as ShapeItem).fx.level, 6);
    });

    test('tìm mặt lần hai không che chồng; ảnh đã xoay vẫn đúng chỗ', () {
      const face = Detection(Target.faces, [Offset(.2, .3), Offset(.3, .3), Offset(.3, .5), Offset(.2, .5)]);
      c.rotateCw();
      expect(c.addDetections([face]), 1);
      expect(c.addDetections([face]), 0);
      final want = sourceToDoc(c.state, size, const Offset(50, 40));
      expect((c.state.items.single as ShapeItem).hit(want), isTrue);
    });
  });

  test('nhận ra số và email', () {
    for (final t in ['555-0142', '4111 1111 1111 1111', 'a@b.co', '30A-123.45', 'www.x.io']) {
      expect(isSensitive(t), isTrue, reason: t);
    }
    for (final t in ['Hello', 'Room 12', '']) {
      expect(isSensitive(t), isFalse, reason: t);
    }
  });
}
