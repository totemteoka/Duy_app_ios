// Test làm đẹp trên thiết bị thật; hình kết quả nằm trong thư mục files/beauty để kéo về xem.
//   --dart-define=NATIVE=beauty
import 'dart:io';
import 'dart:ui';

import 'package:blur_pic_censor/beauty/beauty_engine.dart';
import 'package:blur_pic_censor/beauty/beauty_state.dart';
import 'package:blur_pic_censor/beauty/face_mesh.dart';
import 'package:blur_pic_censor/beauty/face_outline.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/services/vision.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

const _dir = '/sdcard/Android/data/com.honghoa.blurcensor/files';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeautyEngine engine;
  late Photo photo;
  late Image small, people;
  late List<BeautyFace> faces;
  late FaceGeo g;
  late Pixels before;

  Future<void> keep(Image i, String name) async {
    await Directory('$_dir/beauty').create(recursive: true);
    final s = scaleImage(i, 900);
    await File('$_dir/beauty/$name.png').writeAsBytes((await s.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
    s.dispose();
  }

  Image make(Map<BeautyTool, Setting> own) =>
      engine.render(small, faces, BeautyState(faces: {0: FaceEdit(own: own)}), people);
  double lum(List<int> c) => c[0] * .3 + c[1] * .59 + c[2] * .11;

  /// Độ gợn: chênh sáng trung bình so với điểm cách [d] px.
  double rough(Pixels p, Offset at, double r, int d) {
    var s = 0.0, n = 0;
    for (var y = at.dy - r; y < at.dy + r; y += 2) {
      for (var x = at.dx - r; x < at.dx + r; x += 2) {
        s += (lum(p.at(x, y)) - lum(p.at(x + d, y))).abs();
        n++;
      }
    }
    return s / n;
  }

  setUpAll(() async {
    engine = await BeautyEngine.load();
    photo = await Photo.open('$_dir/sample_portrait.jpg');
    final sw = Stopwatch()..start();
    faces = await BeautyEngine.findFaces(photo);
    debugPrint('KQ lưới: ${faces.length} mặt, ${sw.elapsedMilliseconds}ms');
    people = (await Vision.instance.backgroundMask(photo))!;
    small = scaleImage(photo.image, 1440);
    before = await Pixels.of(small);
    g = faces.first.at(Size(small.width.toDouble(), small.height.toDouble()));
    final mark = drawImage(Size(small.width.toDouble(), small.height.toDouble()), (c) {
      c.drawImage(small, Offset.zero, Paint());
      final p = Paint()..color = const Color(0xFF00FF66)..style = PaintingStyle.stroke..strokeWidth = 2;
      for (final path in [g.oval, g.lips, g.eyes, g.brow(browTopL, browLowL), g.brow(browTopR, browLowR)]) {
        c.drawPath(path, p);
      }
      for (final (i, q) in g.irises.indexed) {
        c.drawCircle(q, g.irisRadius(i == 0 ? upperL : upperR), p..color = const Color(0xFFFF0000));
      }
    });
    await keep(mark, '00_mesh');
  });

  test('làm đẹp: lưới đúng chỗ', () {
    expect(faces, hasLength(1));
    expect(g.p, hasLength(greaterThanOrEqualTo(468)));
    expect(g.p[4].dx, closeTo(small.width * .425, small.width * .03));
    expect(FaceGeo.dot(g.p[152] - g.p[10], g.v), greaterThan(0));
    debugPrint('KQ da ${faces.first.skin}');
  });

  /// Trả lời giống phía iOS, lấy từ lưới thật: ít điểm, không có trán và má, tên trái/phải theo người trong ảnh.
  Map<String, List<double>> outline(List<Offset> m, {bool turn = false}) {
    List<Offset> along(List<int> ids, int n) {
      final line = smooth([for (final i in ids) m[i] * 1000], close: false).computeMetrics().single;
      return [for (var i = 0; i < n; i++) line.getTangentForOffset(line.length * i / (n - 1))!.position / 1000];
    }

    List<double> flat(List<Offset> l) => [
          for (final p in l) ...turn ? [1 - p.dx, 1 - p.dy] : [p.dx, p.dy],
        ];
    List<Offset> ring(List<int> up, List<int> low, int a, int b) =>
        [...along(up, a), ...along(low, b).reversed.skip(1).take(b - 2)];
    List<Offset> brow(List<int> top, List<int> low) {
      final a = along(top, 6), b = along(low, 6);
      return [for (var i = 0; i < 6; i++) (a[i] + b[i]) / 2];
    }

    return {
      'leftEye': flat(ring(upperR, lowerR, 4, 4)), 'rightEye': flat(ring(upperL, lowerL, 4, 4)),
      'leftBrow': flat(brow(browTopR, browLowR)), 'rightBrow': flat(brow(browTopL, browLowL)),
      'nose': flat([for (final i in const [196, 129, 98, 2, 327, 358, 419]) m[i]]),
      'outerLips': flat(ring(lipsOut.sublist(0, 11), [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291], 9, 7)),
      'innerLips': flat(ring(lipsIn.sublist(0, 11), [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308], 4, 4)),
      'contour': flat(along(const [
        234, 93, 132, 58, 172, 136, 150, 149, 176, 148, 152, 377, 400, 378, 379, 365, 397, 288, 361, 323, 454, //
      ], 17)),
    };
  }

  /// Lệch trung bình của các điểm [ids], tính theo phần trăm bề ngang mặt.
  double off(List<Offset> a, List<Offset> b, List<int> ids, Size s) {
    double far(Offset p, Offset q) => Offset((p.dx - q.dx) * s.width, (p.dy - q.dy) * s.height).distance;
    return ids.fold(0.0, (t, i) => t + far(a[i], b[i])) / ids.length / far(b[234], b[454]) * 100;
  }

  test('làm đẹp: lưới dựng từ đường nét của iPhone khớp lưới thật', () async {
    final group = await Photo.open('$_dir/sample_group.jpg');
    final many = await BeautyEngine.findFaces(group);
    expect(many.length, greaterThan(1));
    for (final (name, face, size) in [
      ('chân dung', faces.first, photo.size),
      for (final (i, f) in many.indexed) ('nhóm $i', f, group.size),
    ]) {
      final real = face.points, sw = Stopwatch()..start();
      final made = meshFrom(outline(real), size)!;
      final ms = sw.elapsedMicroseconds / 1000;
      final got = {
        'mắt': off(made, real, [...upperL, ...lowerL, ...upperR, ...lowerR], size),
        'môi': off(made, real, [...lipsOut, ...lipsIn], size),
        'mày': off(made, real, [...browTopL, ...browLowL, ...browTopR, ...browLowR], size),
        'hàm': off(made, real, const [132, 58, 172, 136, 150, 152, 379, 365, 397, 288, 361], size),
        'trán': off(made, real, const [10, 109, 338, 67, 297, 103, 332], size),
        'má mũi': off(made, real, const [50, 280, 205, 425, 117, 346, 4, 168, 195, 151, 9], size),
      };
      debugPrint('KQ nét $name ${ms.toStringAsFixed(1)}ms ${got.map((k, v) => MapEntry(k, v.toStringAsFixed(1)))}');
      for (final e in got.entries) {
        expect(e.value, lessThan(e.key == 'mắt' || e.key == 'môi' ? 1.5 : 3.5), reason: '$name ${e.key}');
      }
      // Người nằm ngược trong ảnh.
      final back = meshFrom(outline(real, turn: true), size)!;
      expect(off([for (final p in back) Offset(1 - p.dx, 1 - p.dy)], made, ovalIdx, size), lessThan(.1));
    }
    group.dispose();
  });

  test('làm đẹp: há miệng thì hai môi tách nhau; nét thiếu thì bỏ qua', () {
    final size = photo.size, real = faces.first.points;
    final f = outline(real), wide = (real[454] - real[234]).dx;
    // Kéo môi dưới và cằm xuống.
    for (final k in const ['outerLips', 'innerLips']) {
      final l = f[k]!, half = k == 'outerLips' ? 9 : 4;
      for (var i = half * 2 + 1; i < l.length; i += 2) {
        l[i] += wide * .15 * size.width / size.height;
      }
    }
    final made = meshFrom(f, size)!;
    expect((made[14] - made[13]).dy - (real[14] - real[13]).dy, closeTo(wide * .15 * size.width / size.height, wide * .03));
    expect(off(made, real, [...upperL, ...upperR], size), lessThan(1.5));
    expect(meshFrom({...outline(real)}..remove('nose'), size), isNull);
    expect(meshFrom({...outline(real), 'leftEye': [double.nan, 0, 0, 0, 0, 0]}, size), isNull);
    expect(meshFrom(<double>[1, 2, 3], size), isNull);
  });

  test('làm đẹp: ảnh ra từ trả lời kiểu iPhone giống bản Android', () async {
    const ch = MethodChannel('blur_pic_censor/vision');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ch, (call) async => call.method == 'meshes' ? [outline(faces.first.points)] : null);
    final List<BeautyFace> made;
    try {
      made = await BeautyEngine.findFaces(photo);
    } finally {
      messenger.setMockMethodCallHandler(ch, null);
    }
    expect(made, hasLength(1));
    for (final look in beautyLooks.take(4)) {
      final state = BeautyState(faces: {0: FaceEdit(look: look)});
      final a = engine.render(small, faces, state, people), b = engine.render(small, made, state, people);
      final pa = await Pixels.of(a), pb = await Pixels.of(b);
      var sum = 0.0, n = 0;
      final box = g.oval.getBounds();
      for (var y = box.top; y < box.bottom; y += 4) {
        for (var x = box.left; x < box.right; x += 4) {
          sum += (lum(pa.at(x, y)) - lum(pb.at(x, y))).abs();
          n++;
        }
      }
      debugPrint('KQ ${look.name}: lệch ${(sum / n).toStringAsFixed(2)}/255');
      expect(sum / n, lessThan(6));
      await keep(a, 'ios_${look.name}_android');
      await keep(b, 'ios_${look.name}_iphone');
      a.dispose();
      b.dispose();
    }
  });

  test('làm đẹp: không chỉnh gì thì ảnh không đổi', () async {
    final p = await Pixels.of(make({}));
    for (var y = 5; y < p.h; y += 37) {
      for (var x = 5; x < p.w; x += 31) {
        expect((lum(p.at(x, y)) - lum(before.at(x, y))).abs(), lessThan(3), reason: '$x,$y');
      }
    }
  });

  test('làm đẹp: mịn da mà vẫn còn vân da; nền không đổi', () async {
    final cheek = g.move(g.p[205], 0, .02);
    final p = await Pixels.of(make({BeautyTool.smooth: (1, 0), BeautyTool.spots: (1, 0)}));
    final fine = rough(p, cheek, 40, 2) / rough(before, cheek, 40, 2);
    final wide = rough(p, cheek, 60, 14) / rough(before, cheek, 60, 14);
    debugPrint('KQ mịn: vân nhỏ $fine, vết loang $wide');
    expect(wide, lessThan(.8));
    expect(fine, greaterThan(.2));
    expect((lum(p.at(20, 20)) - lum(before.at(20, 20))).abs(), lessThan(3));
  });

  test('làm đẹp: từng công cụ đều có tác dụng', () async {
    for (final t in BeautyTool.values.where((t) => t != BeautyTool.teeth)) {
      final img = make({t: (1, 0)});
      final p = await Pixels.of(img);
      var most = 0.0, changed = 0, n = 0;
      for (var y = g.center.dy - g.unit; y < g.center.dy + g.unit; y += 5) {
        for (var x = g.center.dx - g.unit * .8; x < g.center.dx + g.unit * .8; x += 5) {
          final a = p.at(x, y), b = before.at(x, y);
          final d = ((a[0] - b[0]).abs() + (a[1] - b[1]).abs() + (a[2] - b[2]).abs()).toDouble();
          if (d > most) most = d;
          if (d > 12) changed++;
          n++;
        }
      }
      debugPrint('KQ ${t.name}: tối đa ${most.round()}, đổi ${(changed / n * 100).toStringAsFixed(1)}%');
      expect(most, greaterThan(20), reason: t.name);
      expect((lum(p.at(8, 8)) - lum(before.at(8, 8))).abs(), lessThan(3), reason: '${t.name}: góc ảnh');
      await keep(img, 'tool_${t.group.index}_${t.name}');
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('làm đẹp: xóa mụn, da quanh mụn không đổi', () async {
    final p = await Pixels.of(make({BeautyTool.spots: (1, 0)}));
    // Vị trí mụn trong tool/make_test_media.py, đổi ra tọa độ ảnh.
    for (final (x, y) in const [(-.35, .1), (-.42, .3), (.3, .28), (-.1, .72), (-.2, -.42)]) {
      final at = Offset(200 + (x + 1) / 2 * 880, 330 + (y + 1.25) / 2.5 * 1100) * (small.width / 1500);
      final ring = at + Offset(small.width * .022, 0);
      final was = before.at(ring.dx, ring.dy)[1] - before.at(at.dx, at.dy)[1];
      final now = p.at(ring.dx, ring.dy)[1] - p.at(at.dx, at.dy)[1];
      debugPrint('KQ mụn $x,$y: $was -> $now');
      expect(now, lessThan(was * .35), reason: '$x,$y');
      expect((lum(p.at(ring.dx, ring.dy)) - lum(before.at(ring.dx, ring.dy))).abs(), lessThan(12));
    }
  });

  test('làm đẹp: trắng răng chỉ đổi răng, không đổi môi', () async {
    // Ảnh thử ngậm miệng nên hé miệng giả: hạ môi trong và vẽ răng ngà.
    final f = faces.first;
    final pts = [...f.points];
    for (final i in lipsIn.skip(11)) {
      pts[i] += Offset(0, .02);
    }
    final open = BeautyFace(pts, irises: f.irises, skin: f.skin);
    final size = Size(small.width.toDouble(), small.height.toDouble()), og = open.at(size);
    final src = drawImage(size, (c) {
      c.drawImage(small, Offset.zero, Paint());
      c.drawPath(og.mouth, Paint()..color = const Color(0xFFCDB98A));
    });
    final a = await Pixels.of(src);
    final b = await Pixels.of(engine.render(src, [open], const BeautyState(faces: {0: FaceEdit(own: {BeautyTool.teeth: (1, 0)})}), null));
    final at = (og.p[13] + og.p[14]) / 2, lip = (og.p[0] + og.p[13]) / 2;
    final x = a.at(at.dx, at.dy), y = b.at(at.dx, at.dy);
    debugPrint('KQ răng $x -> $y');
    expect(y[2] - y[0], greaterThan(x[2] - x[0] + 25), reason: 'bớt vàng');
    expect(lum(y), greaterThan(lum(x)));
    expect((lum(b.at(lip.dx, lip.dy)) - lum(a.at(lip.dx, lip.dy))).abs(), lessThan(10));
  });

  test('làm đẹp: các phong cách và bộ lọc', () async {
    final sw = Stopwatch()..start();
    for (final (i, l) in beautyLooks.indexed) {
      await keep(engine.render(small, faces, BeautyState(faces: {0: FaceEdit(look: l)}), people), 'look_${i.toString().padLeft(2, '0')}_${l.name}');
    }
    debugPrint('KQ ${beautyLooks.length} phong cách: ${sw.elapsedMilliseconds}ms');
    for (final (i, f) in photoFilters.indexed) {
      await keep(engine.render(small, faces, BeautyState(photo: PhotoLook(filter: f)), people), 'filter_${i.toString().padLeft(2, '0')}_${f.name}');
    }
    for (final t in PhotoTool.values) {
      await keep(engine.render(small, faces, BeautyState(photo: PhotoLook(own: {t: 1})), people), 'photo_${t.index.toString().padLeft(2, '0')}_${t.name}');
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('làm đẹp: bản lưu cỡ lớn giống bản xem thử', () async {
    final s = BeautyState(faces: {0: FaceEdit(look: beautyLooks[4])}, photo: PhotoLook(filter: photoFilters[4]));
    final sw = Stopwatch()..start();
    final big = engine.render(photo.image, faces, s, people);
    final a = await Pixels.of(scaleImage(big, 1440)), b = await Pixels.of(engine.render(small, faces, s, people));
    debugPrint('KQ lưu ${big.width}x${big.height}: ${sw.elapsedMilliseconds}ms');
    var sum = 0.0, n = 0;
    for (var y = 10; y < a.h - 10; y += 9) {
      for (var x = 10; x < a.w - 10; x += 9) {
        sum += (lum(a.at(x, y)) - lum(b.at(x, y))).abs();
        n++;
      }
    }
    debugPrint('KQ lệch trung bình ${sum / n}');
    expect(sum / n, lessThan(4));
  });

  test('làm đẹp: nhiều người, mỗi người một kiểu', () async {
    final p = await Photo.open('$_dir/sample_faces.jpg');
    final f = await BeautyEngine.findFaces(p);
    expect(f, hasLength(2));
    // Mở xen kẽ hai ảnh: lưới của ảnh trước không được dính sang ảnh sau.
    for (var i = 0; i < 4; i++) {
      final many = i == 0 ? f : await BeautyEngine.findFaces(p);
      final left = [...many]..sort((a, b) => a.points[4].dx.compareTo(b.points[4].dx));
      final one = await BeautyEngine.findFaces(photo);
      debugPrint('KQ lần $i: miệng ${left.map((e) => e.points[13].dx.toStringAsFixed(3))}');
      for (final (k, nose, mouth) in const [(0, Offset(.266, .432), Offset(.266, .487)), (1, Offset(.715, .597), Offset(.715, .641))]) {
        expect((left[k].points[4] - nose).distance, lessThan(.03), reason: 'lần $i, mũi người $k');
        expect((left[k].points[13] - mouth).distance, lessThan(.03), reason: 'lần $i, miệng người $k');
      }
      expect((one.single.points[13] - faces.single.points[13]).distance, lessThan(.01), reason: 'lần $i, ảnh đơn');
    }
    final img = engine.render(p.image, f, BeautyState(faces: {0: FaceEdit(look: beautyLooks[4]), 1: FaceEdit(look: beautyLooks[3])}), null);
    await keep(img, 'two');
    p.dispose();
  });
}
