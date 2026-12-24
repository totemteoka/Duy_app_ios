// Test tách người, thay nền, xóa người, ghép người trên thiết bị thật; hình nằm trong files/scene.
//   --dart-define=NATIVE=scene
import 'dart:io';
import 'dart:ui';

import 'package:blur_pic_censor/beauty/beauty_engine.dart' show scaleImage;
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/scene/backdrops.dart';
import 'package:blur_pic_censor/scene/people.dart';
import 'package:blur_pic_censor/scene/scene.dart';
import 'package:blur_pic_censor/screens/scene_screen.dart';
import 'package:blur_pic_censor/services/premium_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Image;
import 'package:provider/provider.dart';

import '../test/helpers.dart';

const _dir = '/sdcard/Android/data/com.honghoa.blurcensor/files';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SceneEngine engine;
  late SceneBase group;
  late Pixels before, truth;

  Future<void> keep(Image i, String name) async {
    await Directory('$_dir/scene').create(recursive: true);
    final s = scaleImage(i, 900);
    await File('$_dir/scene/$name.png').writeAsBytes((await s.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
    s.dispose();
  }

  Future<SceneBase> open(String name) async {
    final p = await Photo.open('$_dir/$name.jpg');
    final sw = Stopwatch()..start();
    final b = await engine.open(p.image.clone());
    debugPrint('KQ $name: ${b.map.people.length} người, ${sw.elapsedMilliseconds}ms ${[for (final x in b.map.people) '${x.box} mặt=${x.face != null}']}');
    p.dispose();
    return b;
  }

  Future<Pixels> show(SceneState s, String name) async {
    final i = engine.render(s);
    await keep(i, name);
    final p = await Pixels.of(i);
    i.dispose();
    return p;
  }

  double diff(Pixels a, Pixels b, Rect r) {
    var s = 0.0, n = 0;
    for (var y = r.top; y < r.bottom; y += 6) {
      for (var x = r.left; x < r.right; x += 6) {
        final p = a.at(x, y), q = b.at(x, y);
        for (var i = 0; i < 3; i++) {
          s += (p[i] - q[i]).abs();
        }
        n += 3;
      }
    }
    return s / n;
  }

  /// Màu trung bình của một ô.
  List<double> mean(Pixels p, Rect r) {
    final s = [0.0, 0.0, 0.0];
    var n = 0;
    for (var y = r.top; y < r.bottom; y += 4) {
      for (var x = r.left; x < r.right; x += 4) {
        final c = p.at(x, y);
        for (var i = 0; i < 3; i++) {
          s[i] += c[i];
        }
        n++;
      }
    }
    return [for (final v in s) v / n];
  }

  Person at(PeopleMap m, double x, double y) => m.people.firstWhere((p) => p.id == m.labels[(y * m.h).floor() * m.w + (x * m.w).floor()]);

  setUpAll(() async {
    engine = await SceneEngine.load();
    group = await open('sample_group');
    before = await Pixels.of(group.image);
    final t = await Photo.open('$_dir/sample_group_bg.jpg');
    truth = await Pixels.of(t.image);
    t.dispose();
    await keep(engine.subjectCut(group, 0), '00_cut');
  });

  const face = Rect.fromLTRB(620, 800, 780, 1000), left = Rect.fromLTRB(250, 660, 420, 850), right = Rect.fromLTRB(1100, 660, 1400, 1480);

  test('ba người được tách riêng, người chính đứng đầu', () {
    final m = group.map;
    expect(m.people.length, 3);
    final main = at(m, 700 / 1500, .5), l = at(m, 330 / 1500, 750 / 2000), r = at(m, 1250 / 1500, .5);
    expect({main.id, l.id, r.id}.length, 3);
    expect(m.people.first.id, main.id);
    expect(at(m, 700 / 1500, .85).id, main.id, reason: 'thân và mặt cùng một người');
    expect(at(m, 200 / 1500, 1300 / 2000).id, l.id, reason: 'thân người bị che');
    expect(at(m, 1250 / 1500, 1300 / 2000).id, r.id);
    expect(at(m, 1250 / 1500, 1900 / 2000).id, r.id, reason: 'tận chân');
    expect(at(m, 230 / 1500, 1900 / 2000).id, l.id);
  });

  test('ảnh chưa sửa thì xuất ra y hệt', () async {
    final p = await show(SceneState(group), '01_none');
    expect(diff(p, before, const Rect.fromLTWH(0, 0, 1500, 2000)), lessThan(.5));
  });

  test('mọi phông nền: nền đổi, mặt giữ nguyên nét', () async {
    for (final b in backdrops) {
      var s = SceneState(group, back: BackKind.scene, scene: b, match: 0);
      s = s.copyWith(back: BackKind.scene, tone: await engine.measureBack(s));
      final p = await show(s, 'bg_${b.name.replaceAll(' ', '')}');
      expect(diff(p, before, face), lessThan(4), reason: b.name);
      expect(diff(p, before, const Rect.fromLTRB(900, 40, 1450, 500)), greaterThan(8), reason: b.name);
      if (b.name == 'Sunset' || b.name == 'Starry') {
        final m = await show(s.copyWith(match: 1), 'bg_${b.name}_match');
        final c = mean(m, face), o = mean(before, face);
        expect(diff(m, before, face), greaterThan(3), reason: 'phải ăn theo ánh sáng nền');
        expect(c[0] > c[1] * 1.1 && c[0] > c[2] * 1.1, isTrue, reason: 'da vẫn phải là màu da: $c từ $o');
      }
    }
  });

  test('mép người không còn viền nền cũ', () async {
    final s = SceneState(group, back: BackKind.color, color: const Color(0xFFFFFFFF), match: 0);
    final p = await show(s, '02_white');
    // Dọc mép áo xanh ngọc: không có vệt xanh lá của cỏ.
    var green = 0;
    for (var y = 1050; y < 1250; y += 5) {
      for (var x = 60; x < 175; x++) {
        final c = p.at(x, y);
        if (c[1] > c[0] + 14 && c[1] > c[2] + 14) green++;
      }
    }
    debugPrint('KQ viền xanh: $green / 4600');
    expect(green, lessThan(200));
  });

  test('làm mờ nền: nền nhòe, người nét, không có quầng', () async {
    final p = await show(SceneState(group, back: BackKind.blur, blur: .8), '03_blur');
    expect(diff(p, before, face), lessThan(4));
    double rough(Pixels p, Rect r) {
      var s = 0.0, n = 0;
      for (var y = r.top; y < r.bottom; y += 7) {
        for (var x = r.left; x < r.right; x += 7) {
          s += (p.at(x, y)[1] - p.at(x + 6, y)[1]).abs();
          n++;
        }
      }
      return s / n;
    }

    const grass = Rect.fromLTRB(4, 1100, 130, 1980);
    expect(rough(p, grass), lessThan(rough(before, grass) * .35));
    final halo = mean(p, const Rect.fromLTRB(100, 1300, 125, 1700));
    expect(halo[2], lessThan(halo[0]), reason: 'áo xanh ngọc không được loang ra cỏ: $halo');
  });

  test('nền trong suốt', () async {
    final i = engine.render(SceneState(group, back: BackKind.clear));
    await keep(i, '04_clear');
    final d = (await i.toByteData())!.buffer.asUint8List();
    expect(d[(200 * 1500 + 1000) * 4 + 3], 0);
    expect(d[(900 * 1500 + 700) * 4 + 3], 255);
    i.dispose();
  });

  test('xóa hai người phía sau: khớp với nền thật, người chính còn nguyên', () async {
    final sw = Stopwatch()..start();
    final main = group.map.people.first;
    final b = await engine.erase(group, {for (final p in group.map.people.skip(1)) p.id}, const []);
    debugPrint('KQ xóa người: ${sw.elapsedMilliseconds}ms');
    final p = await show(SceneState(b, erased: true), '05_erased');
    for (final r in [left, right]) {
      final a = mean(p, r), t = mean(truth, r);
      debugPrint('KQ lấp ${r.left}: lệch ${diff(p, truth, r).toStringAsFixed(1)} (có người: ${diff(before, truth, r).toStringAsFixed(1)}) $a / $t');
      for (var i = 0; i < 3; i++) {
        expect(a[i], closeTo(t[i], 16));
      }
      expect(diff(p, truth, r), lessThan(diff(before, truth, r) * .55));
    }
    expect(diff(p, before, face), lessThan(1));
    expect(b.map.people.map((x) => x.id), [main.id]);
    // Đổi nền sau khi xóa thì hai người kia không quay lại.
    final w = await show(SceneState(b, back: BackKind.color, match: 0), '06_erased_white');
    expect(mean(w, const Rect.fromLTRB(1200, 1100, 1300, 1300)).every((v) => v > 250), isTrue);
    b.dispose();
  });

  test('quét cọ để xóa vật bất kỳ và sửa viền', () async {
    // Coi người bên phải như một vật: quét dọc qua họ.
    final b = await engine.erase(group, const {}, [Stroke([const Offset(1250 / 1500, .44), const Offset(1250 / 1500, 1)], .12)]);
    final p = await show(SceneState(b, erased: true), '07_brush');
    expect(diff(p, truth, const Rect.fromLTRB(1180, 700, 1320, 1400)), lessThan(diff(before, truth, const Rect.fromLTRB(1180, 700, 1320, 1400)) * .6));
    b.dispose();
    final c = await engine.retouch(group, [Stroke([const Offset(1250 / 1500, .44), const Offset(1250 / 1500, 1)], .16)]);
    final w = await show(SceneState(c, back: BackKind.color, match: 0), '08_cutaway');
    expect(mean(w, const Rect.fromLTRB(1200, 1100, 1300, 1300)).every((v) => v > 250), isTrue);
    c.dispose();
  });

  test('ghép người từ ảnh khác: cỡ mặt tương đương, trước hoặc sau', () async {
    final solo = await open('sample_solo');
    expect(solo.hasPeople, isTrue);
    final cut = await engine.cutOut(solo, null);
    await keep(cut.image, '09_solo_cut');
    final clean = await engine.erase(group, {for (final p in group.map.people.skip(1)) p.id}, const []);
    final e = Extra(1, cut, placeExtra(cut, clean, 0));
    debugPrint('KQ ghép: tâm ${e.pose.center} cỡ ${e.pose.scale} mặt ${cut.faceHeight} đáy ${cut.touchesBottom}');
    final front = await show(SceneState(clean, extras: [e]), '10_added');
    final back = await show(SceneState(clean, extras: [e.copyWith(behind: true)]), '11_added_behind');
    final base = await Pixels.of(clean.image);
    final x = e.pose.center.dx > .5 ? 1300.0 : 60.0, spot = Rect.fromLTRB(x, 1500, x + 140, 1900);
    expect(diff(front, base, spot), greaterThan(25));
    expect(diff(back, base, spot), greaterThan(25));
    expect(diff(back, base, face), lessThan(4), reason: 'đứng sau thì không che mặt người chính');
    clean.dispose();
    solo.dispose();
    cut.image.dispose();
  });

  testWidgets('màn hình: xóa, đổi nền, hoàn tác nhiều lần mà ảnh đang hiện luôn còn', (t) async {
    await t.runAsync(() async {
      final photo = await Photo.open('$_dir/sample_group.jpg');
      final premium = PremiumService();
      await t.pumpWidget(ChangeNotifierProvider.value(value: premium, child: MaterialApp(home: SceneScreen(photo: photo, tab: SceneTab.remove))));
      final s = t.state<SceneScreenState>(find.byType(SceneScreen));
      for (var i = 0; i < 100 && s.state == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await t.pump();
      void alive() {
        expect(s.state!.base.image.debugDisposed, isFalse);
        expect(t.takeException(), isNull);
      }

      expect(s.state!.base.map.people.length, 3);
      await s.erase(ids: {for (final p in s.state!.base.map.people.skip(1)) p.id});
      await t.pump();
      alive();
      expect(s.state!.base.map.people.length, 1);
      s.change(s.state!.copyWith(back: BackKind.color, color: const Color(0xFF336699)));
      await t.pump();
      alive();
      // Nhiều lần xóa liên tiếp: ảnh cũ nhất được dọn, ảnh còn trong lịch sử thì không.
      for (var i = 0; i < 5; i++) {
        s.strokes.add(Stroke([Offset(.1 + i * .02, .1)], .02));
        await s.erase();
        await t.pump();
        alive();
      }
      var steps = 0;
      while (t.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.undo)).onPressed != null) {
        await t.tap(find.byIcon(Icons.undo));
        await t.pump();
        alive();
        steps++;
      }
      expect(steps, greaterThanOrEqualTo(4));
      await t.pumpWidget(const SizedBox());
    });
  });

  test('ảnh không có người: báo không có, vẫn xóa vật được', () async {
    final b = await open('sample_group_bg');
    expect(b.hasPeople, isFalse);
    final e = await engine.erase(b, const {}, [Stroke([const Offset(.5, .6)], .05)]);
    e.dispose();
    b.dispose();
  });
}
