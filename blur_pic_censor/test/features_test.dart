import 'dart:typed_data';
import 'dart:ui';

import 'package:blur_pic_censor/engine/editor_controller.dart';
import 'package:blur_pic_censor/engine/effects.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/engine/renderer.dart';
import 'package:blur_pic_censor/models/edit_state.dart';
import 'package:blur_pic_censor/screens/check_screen.dart';
import 'package:blur_pic_censor/services/vision.dart';
import 'package:blur_pic_censor/beauty/beauty_state.dart';
import 'package:blur_pic_censor/scene/backdrops.dart';
import 'package:blur_pic_censor/scene/inpaint.dart';
import 'package:blur_pic_censor/scene/people.dart';
import 'package:blur_pic_censor/scene/scene.dart';
import 'package:blur_pic_censor/video/tracks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Detection _at(Target t, double l, double top, double w, double h, [String text = '']) => Detection(
    t, [Offset(l, top), Offset(l + w, top), Offset(l + w, top + h), Offset(l, top + h)], text: text);

/// Khung mặt to 0.1 có góc trên-trái tại (x, y).
Rect _f(double x, [double y = 0.4]) => Rect.fromLTWH(x, y, 0.1, 0.14);

Future<SceneBase> _emptyBase() async {
  final p = await coordinatePhoto(40, 60), real = Vision.instance;
  addTearDown(() => Vision.instance = real);
  Vision.instance = FakeVision(const []);
  return (await SceneEngine.load()).open(p.image);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('phân loại chữ', () {
    test('từng loại thông tin', () {
      const want = {
        '4111 1111 1111 1111': InfoKind.card,
        '4111 1111 1111 1112': InfoKind.number, // sai số kiểm tra nên không phải thẻ
        '+1 555 014 2889': InfoKind.phone,
        '090 123 45 67': InfoKind.phone,
        'Mail: anna@example.com': InfoKind.email,
        'www.example.com': InfoKind.link,
        'KLM 4827': InfoKind.plate,
        '14/05/1994': InfoKind.date,
        'X 0482 7719': InfoKind.number,
        'Order 88421': InfoKind.number,
        'IDENTITY CARD': null,
        'Room 12': null,
      };
      want.forEach((t, k) => expect(infoKind(t), k, reason: t));
    });

    test('biển số', () {
      for (final t in ['KLM 4827', '30A-123.45', 'AB12 CDE', '7ABC123']) {
        expect(isPlate(t), isTrue, reason: t);
      }
      for (final t in ['HELLO', '12345678', '2026', 'Room 1204', '14/05/1994', 'SALE UP TO 50', 'X 0482 7719']) {
        expect(isPlate(t), isFalse, reason: t);
      }
    });

    test('Privacy Check gom theo loại; chữ thường không tính là rủi ro', () {
      final g = groupFindings([
        _at(Target.faces, .1, .1, .1, .1),
        _at(Target.text, .1, .3, .3, .05, 'Hello there'),
        _at(Target.text, .1, .4, .3, .05, 'a@b.com'),
        _at(Target.text, .1, .5, .3, .05, 'c@d.com'),
        _at(Target.text, .1, .6, .3, .05, 'ID 778812 or other'),
        _at(Target.codes, .1, .7, .1, .1),
      ]);
      expect(g.map((f) => f.title), [
        '1 face', 'Email address × 2', 'ID or other number', '1 QR code or barcode', '1 other line of text',
      ]);
      expect(g.map((f) => f.on), [true, true, true, true, false]);
      expect(g.where((f) => !f.isPro).single.title, '1 face');
    });
  });

  group('hiệu ứng', () {
    test('tổ ong, chấm tròn, nhòe ngang: mọi kiểu đều xóa chi tiết nhỏ', () async {
      final b = Uint8List(1024 * 1024 * 4);
      for (var i = 0; i < 1024 * 1024; i++) {
        final v = ((i % 1024) + i ~/ 1024).isEven ? 255 : 0;
        b.setAll(i * 4, [v, v, v, 255]);
      }
      final p = Photo(await imageFromRgba(b, 1024, 1024));
      for (final k in [EffectKind.hex, EffectKind.dots, EffectKind.motion]) {
        final img = await renderDocument(p,
            const EditState().withFocus(FocusFx(kind: FocusKind.full, fx: EffectSpec(k), center: Offset.zero, radius: 1)));
        final px = await Pixels.of(img);
        img.dispose();
        // Ảnh gốc chỉ có 0 và 255; sau khi che không còn điểm nào gần 255.
        for (var i = 0; i < 40; i++) {
          expect(px.at(100 + i * 17, 500 + i).first, lessThan(180), reason: k.name);
        }
      }
      p.dispose();
    });

    test('tổ ong: trong một ô chỉ có một màu, lấy từ gần đó', () {
      const w = 120, h = 120;
      final s = Uint8List(w * h * 4);
      for (var i = 0; i < w * h; i++) {
        s.setAll(i * 4, [i % w * 2, i ~/ w * 2, 0, 255]);
      }
      final o = hexPixels(s, w, h, 20);
      final colors = <int>{};
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          colors.add(o[i] << 8 | o[i + 1]);
          expect((o[i] / 2 - x).abs(), lessThan(14));
          expect((o[i + 1] / 2 - y).abs(), lessThan(14));
        }
      }
      expect(colors.length, lessThan(80));
    });
  });

  group('dấu mờ', () {
    test('phủ khắp ảnh, kể cả bốn góc, và giữ khi xoay/cắt', () async {
      final b = Uint8List(900 * 600 * 4)..fillRange(0, 900 * 600 * 4, 255);
      final p = Photo(await imageFromRgba(b, 900, 600));
      const m = Watermark('COPY', size: 0.06, opacity: 0.8, color: Color(0xFFFF0000));
      Future<void> check(EditState s) async {
        final img = await renderDocument(p, s);
        final px = await Pixels.of(img);
        img.dispose();
        final cw = px.w ~/ 3, ch = px.h ~/ 3;
        for (var gy = 0; gy < 3; gy++) {
          for (var gx = 0; gx < 3; gx++) {
            var red = 0;
            for (var y = 0; y < ch; y += 2) {
              for (var x = 0; x < cw; x += 2) {
                final c = px.at(gx * cw + x, gy * ch + y);
                if (c[0] > 200 && c[1] < 120) red++;
              }
            }
            expect(red, greaterThan(20), reason: 'ô $gx,$gy của ${px.w}x${px.h}');
          }
        }
      }

      final s = const EditState().withMark(m);
      await check(s);
      await check(s.rotatedCw(p.size));
      await check(s.withCrop(const Rect.fromLTWH(100, 100, 600, 300)));
      expect(s.isUntouched, isFalse);
      p.dispose();
    });
  });

  group('kiểu che mặt', () {
    late Photo photo;
    late EditorController c;
    final faces = [_at(Target.faces, .1, .2, .1, .2), _at(Target.faces, .6, .2, .2, .4)];
    setUp(() async {
      photo = await coordinatePhoto(400, 200);
      c = EditorController(photo);
    });
    tearDown(() {
      c.dispose();
      photo.dispose();
    });

    test('đổi qua lại Effect, Emoji, Eye bar; mỗi mặt một emoji; Undo được', () {
      expect(c.addDetections(faces), 2);
      expect(c.state.items.whereType<ShapeItem>(), hasLength(2));
      c.setFaceCover(FaceCover.emoji);
      final e = c.state.items.cast<StickerItem>();
      expect(e.map((s) => s.text).toSet(), hasLength(2));
      // Emoji phải phủ kín khung mặt.
      expect(e[1].size.shortestSide, greaterThan(80));
      expect((e[1].center - const Offset(280, 80)).distance, lessThan(20));
      c.setFaceCover(FaceCover.eyes);
      final bars = c.state.items.cast<ShapeItem>();
      expect(bars.every((b) => b.fx.kind == EffectKind.solid && b.size.width > b.size.height * 3), isTrue);
      c.undo();
      expect(c.state.items.whereType<StickerItem>(), hasLength(2));
      // Sau Undo vẫn biết đang che mặt nào.
      expect(c.faceCount, 2);
      expect(c.addDetections(faces), 0);
    });

    test('dải mắt theo đúng vị trí mắt', () {
      final f = Detection(Target.faces, faces.first.corners, eyes: (const Offset(.12, .28), const Offset(.18, .32)));
      final bar = eyeBarFor(f, const EditState(), photo.size);
      expect((bar.center - const Offset(60, 60)).distance, lessThan(1e-6));
      expect(bar.angle, greaterThan(0));
    });

    test('Show main person bỏ che đúng người to nhất', () {
      c.addDetections(faces);
      c.showMainFace();
      expect(c.state.items, hasLength(1));
      expect((c.state.items.single as ShapeItem).center.dx, lessThan(100));
      c.showMainFace(); // chỉ còn một người thì giữ nguyên
      expect(c.state.items, hasLength(1));
    });

    test('Privacy Check: chữ che màu đặc, mặt làm mờ', () {
      c.coverAll([...faces, _at(Target.text, .1, .8, .3, .1, 'a@b.com')]);
      final s = c.state.items.cast<ShapeItem>();
      expect(s.map((i) => i.fx.kind).toList(), [EffectKind.solid, EffectKind.blur, EffectKind.blur]);
      expect(c.fx.kind, EffectKind.blur);
    });
  });

  group('bám mặt trong video', () {
    const step = 200;
    List<FaceSample> line(int n, List<Rect> Function(int i) f) => [for (var i = 0; i < n; i++) FaceSample(i * step, f(i))];

    test('hai người đi ngang qua nhau không bị tráo', () {
      final t = buildTracks(line(21, (i) => [_f(.1 + i * .03, .3), _f(.7 - i * .03, .5)]), step);
      expect(t, hasLength(2));
      expect(t[0].at(4000)!.center.dx, closeTo(.75, .01));
      expect(t[1].at(4000)!.center.dx, closeTo(.15, .01));
    });

    test('mất dấu ngắn thì vẫn là một người và vẫn che; mất lâu thì tách', () {
      final short = buildTracks(line(20, (i) => i >= 8 && i < 12 ? [] : [_f(.3)]), step);
      expect(short, hasLength(1));
      expect(short.single.at(9 * step + 50), isNotNull);
      final long = buildTracks(line(40, (i) => i >= 8 && i < 25 ? [] : [_f(.3)]), step);
      expect(long, hasLength(2));
      expect(long[0].at(15 * step), isNull);
    });

    test('che sớm hơn và lâu hơn một nhịp so với lúc thấy mặt', () {
      final t = buildTracks(line(20, (i) => i < 5 || i > 10 ? [] : [_f(.3)]), step).single;
      expect(t.at(4 * step + 1), isNotNull);
      expect(t.at(11 * step - 1), isNotNull);
      expect(t.at(3 * step), isNull);
    });

    test('mặt ở giữa hai lần kiểm tra vẫn nằm trong vùng che', () {
      final t = buildTracks(line(20, (i) => [_f(.05 + i * .04)]), step).single;
      for (var ms = 0; ms < 19 * step; ms += 33) {
        final real = _f(.05 + ms / step * .04), got = t.at(ms)!;
        expect(got.expandToInclude(real), got, reason: '$ms ms');
      }
    });

    test('hai khung chồng nhau của một mặt chỉ tính là một; hai người sát nhau vẫn là hai', () {
      expect(distinctFaces([_f(.30), const Rect.fromLTWH(.31, .42, .07, .09)]), [0]);
      expect(distinctFaces([_f(.30), _f(.37)]), [0, 1]);
      expect(buildTracks(line(5, (i) => [_f(.3), if (i.isEven) const Rect.fromLTWH(.31, .42, .07, .09)]), step), hasLength(1));
    });

    test('hai mặt ở hai đầu khung hình không bị nối làm một', () {
      expect(buildTracks([FaceSample(0, [_f(.05)]), FaceSample(step, [_f(.8)])], step), hasLength(2));
    });

    test('vùng tự đặt có mặt suốt video và đi qua các mốc', () {
      final t = CoverTrack(manual: true, oval: false, keys: [(1000, _f(.2))]);
      t.put(3000, _f(.6));
      expect(t.at(0)!.left, closeTo(.2, 1e-9));
      expect(t.at(2000)!.left, closeTo(.4, 1e-9));
      expect(t.at(9000)!.left, closeTo(.6, 1e-9));
      t.put(3050, _f(.7)); // gần mốc cũ thì thay
      expect(t.keys, hasLength(2));
      final k = t.toNative(5000)['keys']! as List<double>;
      expect(k.length, 20);
      expect([k[0], k[5], k[10], k[15]], [0, 1000, 3050, 6000]);
    });

    test('biển số đọc sai vài khung vẫn là biển số; hai dòng sát nhau không bị tráo', () {
      const plate = Rect.fromLTWH(.2, .5, .2, .06), sign = Rect.fromLTWH(.2, .57, .2, .05);
      final t = buildTextTracks([
        for (var i = 0; i < 10; i++)
          FaceSample(i * step, i.isEven ? [plate, sign] : [sign, plate],
              i.isEven ? [i % 4 == 0 ? 'KLM 4827' : 'KLM 48Z?', 'Coffee shop'] : ['Coffee shop', 'KLM 4B27']),
      ], step);
      expect(t.map((k) => k.kind).toList(), [TrackKind.plate, TrackKind.text]);
      expect(t.every((k) => !k.oval), isTrue);
      for (var ms = 0; ms < 9 * step; ms += 50) {
        final a = t[0].at(ms)!, b = t[1].at(ms)!;
        expect(a.expandToInclude(plate), a);
        expect(b.expandToInclude(sign), b);
      }
    });

    test('cắt đầu video thì mốc dời theo; vùng nằm ngoài đoạn giữ lại thì bỏ', () {
      final t = CoverTrack(keys: [(2000, _f(.2)), (4000, _f(.6))]);
      final k = t.toNative(9000, from: 3000)['keys']! as List<double>;
      expect([k[0], k[5]], [-1000, 1000]);
      expect(t.visibleIn(4000, 6000), isFalse);
      expect(t.visibleIn(0, 2000), isFalse);
      expect(t.visibleIn(3900, 6000), isTrue);
    });
  });

  group('nền và người', () {
    test('hai người dính nhau được chia theo mặt, đốm vụn bị bỏ', () {
      const w = 100, h = 100;
      final a = Uint8List(w * h);
      void fill(int l, int t, int r, int b) {
        for (var y = t; y < b; y++) {
          for (var x = l; x < r; x++) {
            a[y * w + x] = 255;
          }
        }
      }

      // Áo hai người khác màu, ranh ở x = 38 (lệch khỏi chính giữa).
      final rgba = Uint8List.fromList([for (var i = 0; i < w * h; i++) ...[i % w < 38 ? 200 : 40, 90, i % w < 38 ? 60 : 180, 255]]);
      fill(10, 20, 80, 100);
      fill(90, 5, 93, 8);
      final m = splitPeople(rgba, a, w, h, const [Rect.fromLTRB(.18, .25, .32, .45), Rect.fromLTRB(.55, .25, .73, .45)]);
      expect(m.people.length, 2);
      expect(m.labels[90 * w + 20], isNot(m.labels[90 * w + 70]));
      expect(m.labels[90 * w + 20], m.labels[35 * w + 25]);
      expect(m.labels[90 * w + 35], m.labels[90 * w + 20], reason: 'ranh theo màu áo');
      expect(m.labels[90 * w + 42], m.labels[90 * w + 70]);
      expect(m.alpha[6 * w + 91], 0);
    });

    test('vùng cần lấp nới ra quanh người bị xóa nhưng không ăn vào người giữ lại', () {
      const w = 60, h = 60;
      final alpha = Uint8List(w * h), labels = Uint8List(w * h);
      for (var y = 20; y < 40; y++) {
        for (var x = 10; x < 50; x++) {
          alpha[y * w + x] = 255;
          labels[y * w + x] = x < 30 ? 1 : 2;
        }
      }
      final k = holeMap(PeopleMap(w, h, alpha, labels, const []), {1}, const []);
      expect(k[30 * w + 20], kHole);
      expect(k[30 * w + 8], kHole);
      expect(k[30 * w + 33], kSubject);
      expect(k[5 * w + 5], kKeep);
    });

    test('lấp nền: chỗ trống lấy lại đúng màu dải nền, phần còn lại không đổi', () {
      const w = 160, h = 200;
      final p = Uint8List(w * h * 4), k = Uint8List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4, hole = x > 60 && x < 100 && y > 60 && y < 150;
          p[i] = hole ? 255 : y < 100 ? 90 : 60;
          p[i + 1] = hole ? 0 : y < 100 ? 150 : 140;
          p[i + 2] = hole ? 255 : y < 100 ? 230 : 50;
          p[i + 3] = 255;
          if (hole) k[y * w + x] = kHole;
        }
      }
      final o = fillHoles(p, w, h, k, w, h);
      List<int> at(int x, int y) => o.sublist((y * w + x) * 4, (y * w + x) * 4 + 3);
      for (var i = 0; i < 3; i++) {
        expect(at(80, 75)[i], closeTo([90, 150, 230][i], 12));
        expect(at(80, 135)[i], closeTo([60, 140, 50][i], 12));
        expect(at(20, 75)[i], [90, 150, 230][i]);
      }
    });

    test('chỉ phông đơn giản, màu và làm mờ là miễn phí', () async {
      final base = SceneState(await _emptyBase());
      expect(base.isEmpty, isTrue);
      expect(base.copyWith(back: BackKind.blur).usesPro, isFalse);
      expect(base.copyWith(back: BackKind.color).usesPro, isFalse);
      for (final b in backdrops) {
        expect(base.copyWith(back: BackKind.scene, scene: b).usesPro, !b.free);
      }
      expect(base.copyWith(back: BackKind.clear).usesPro, isTrue);
      expect(base.copyWith(erased: true).usesPro, isTrue);
      expect(base.copyWith(erased: true).isEmpty, isFalse);
      // Đổi nền thì màu đo của nền trước không được giữ lại.
      expect(base.copyWith(tone: (.1, .2, .3)).copyWith(back: BackKind.blur).tone, isNull);
    });
  });

  group('làm đẹp', () {
    test('phong cách làm nền, tự kéo thì đè lên', () {
      final glam = beautyLooks.firstWhere((l) => l.name == 'Glam');
      final e = FaceEdit(look: glam).withAmount(.5).put(BeautyTool.smooth, value: .1);
      expect(e.value(BeautyTool.liner), closeTo(.4, 1e-9));
      expect(e.value(BeautyTool.smooth), .1);
      expect(e.color(BeautyTool.lipstick), 2);
      expect(e.withLook(null).isEmpty, isTrue);
    });

    test('chỉ đòi PRO khi thực sự dùng phần PRO', () {
      const none = FaceEdit();
      expect(none.usesPro, isFalse);
      expect(FaceEdit(look: beautyLooks.firstWhere((l) => l.free)).usesPro, isFalse);
      expect(FaceEdit(look: beautyLooks.firstWhere((l) => !l.free)).usesPro, isTrue);
      expect(none.put(BeautyTool.smooth, value: .5).usesPro, isFalse);
      expect(none.put(BeautyTool.slim, value: .5).usesPro, isTrue);
      expect(none.put(BeautyTool.slim, value: .5).put(BeautyTool.slim, value: 0).usesPro, isFalse, reason: 'kéo về 0');
      expect(none.put(BeautyTool.lipstick, value: .5, color: freeColors - 1).usesPro, isFalse);
      expect(none.put(BeautyTool.lipstick, value: .5, color: freeColors).usesPro, isTrue);
      expect(const PhotoLook().put(PhotoTool.light, .3).usesPro, isFalse);
      expect(const PhotoLook().put(PhotoTool.grain, .3).usesPro, isTrue);
      expect(const PhotoLook().withFilter(photoFilters.last).usesPro, isTrue);
    });

    test('lưu style riêng rồi đọc lại giống hệt; dữ liệu hỏng thì bỏ qua', () {
      final set = FaceEdit(look: beautyLooks[3]).put(BeautyTool.jaw, value: -.25).flatten();
      final l = BeautyLook.decode(BeautyLook('Của tôi "1"', BeautyLook.mineSwatch(set), set, mine: true).encode())!;
      expect(l.name, 'Của tôi "1"');
      expect(l.set, set);
      expect(l.mine, isTrue);
      expect(BeautyLook.decode('hỏng'), isNull);
      expect(BeautyLook.decode('{"n":"a","s":[["không_có",1,0],["smooth",9,0]]}')!.set, {BeautyTool.smooth: (1.0, 0)});
    });

    test('đổi bộ lọc không mất phần tự chỉnh; tổng không vượt mức', () {
      final p = const PhotoLook().put(PhotoTool.contrast, .9).withFilter(photoFilters.last);
      expect(p.value(PhotoTool.contrast), 1);
      expect(p.withFilter(null).value(PhotoTool.contrast), .9);
      expect({for (final l in beautyLooks) l.name}, hasLength(beautyLooks.length));
      for (final l in beautyLooks) {
        l.set.forEach((t, v) {
          expect(v.$1, inInclusiveRange(t.signed ? -1 : 0, 1), reason: '${l.name} ${t.name}');
          expect(v.$2, lessThan(t.colors.isEmpty ? 1 : t.colors.length), reason: '${l.name} ${t.name}');
        });
      }
    });
  });
}
