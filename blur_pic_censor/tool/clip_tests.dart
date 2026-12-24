// Test làm đẹp video trên thiết bị; khung hình nằm trong files/clip để kéo về xem.
//   --dart-define=NATIVE=clip
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:blur_pic_censor/beauty/beauty_engine.dart';
import 'package:blur_pic_censor/beauty/beauty_state.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/screens/clip_screen.dart';
import 'package:blur_pic_censor/screens/paywall_screen.dart';
import 'package:blur_pic_censor/services/premium_service.dart';
import 'package:blur_pic_censor/video/clip_beauty.dart';
import 'package:blur_pic_censor/video/video_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Image;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

const _dir = '/sdcard/Android/data/com.honghoa.blurcensor/files';

/// So trung bình từng ô 8x8: Android cũ trả khung hình 16 bit lấm tấm, so từng điểm thì đo phải nhiễu đó.
Future<double> gap(Image a, Image b, [bool flip = false]) async {
  final p = (await a.toByteData())!, q = (await b.toByteData())!;
  expect((a.width, a.height), (b.width, b.height));
  double cell(ByteData d, int x, int y, int c) {
    var s = 0;
    for (var j = 0; j < 8; j++) {
      for (var i = 0; i < 8; i++) {
        s += d.getUint8(((y + j) * a.width + x + i) * 4 + c);
      }
    }
    return s / 64;
  }

  var sum = 0.0, n = 0;
  for (var y = 0; y + 8 <= a.height; y += 8) {
    for (var x = 0; x + 8 <= a.width; x += 8) {
      for (var c = 0; c < 3; c++) {
        sum += (cell(p, x, y, c) - cell(q, flip ? a.width - 8 - x : x, y, c)).abs();
        n++;
      }
    }
  }
  return sum / n;
}

bool hasSound(String path) => String.fromCharCodes(File(path).readAsBytesSync()).contains('soun');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const clip = '$_dir/sample_clip.mp4', plain = '$_dir/sample_video.mp4';
  final v = VideoEngine.instance;
  late BeautyEngine engine;
  setUpAll(() async {
    Directory('$_dir/clip').createSync(recursive: true);
    engine = await BeautyEngine.load();
  });
  Future<void> put(Image i, String name) async =>
      File('$_dir/clip/$name.png').writeAsBytesSync((await i.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());

  test('dò mặt trong ảnh không bị ảnh hưởng bởi video vừa phát', () async {
    Future<List<Offset>> look() async {
      final p = Photo(await v.frame(clip, 200, maxSide: 1280));
      try {
        final f = await BeautyEngine.findFaces(p);
        expect(f, hasLength(1));
        return f.first.points;
      } finally {
        p.dispose();
      }
    }

    final fresh = await look();
    final info = await v.info(clip);
    await ClipBeauty(engine, clip, info).play(from: 1500, to: 2800, clock: () => 0, look: () => (const FaceEdit(), const PhotoLook()), show: (i, _) => i.dispose());
    for (var n = 0; n < 2; n++) {
      final after = await look();
      expect([for (var i = 0; i < 468; i++) (after[i] - fresh[i]).distance].reduce(math.max), lessThan(.002));
    }
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('khung hình đi vòng qua Dart vẫn đúng màu, đúng chiều, đủ tiếng và độ dài', () async {
    const size = Size(1280, 720);
    final was = await v.frame(plain, 1500, maxSide: 1280);
    for (final (name, back, mirror) in const [('giữ', false, false), ('trả lại', true, false), ('soi gương', true, true)]) {
      final out = '$_dir/clip/$name.mp4', times = <int>[];
      expect(await v.retouch(plain, (r) async {
        times.add(r['t']! as int);
        return back ? r['bytes'] : null;
      }, out: out, size: size, from: 1000, to: 3000, faces: false, mirror: mirror), isTrue);
      expect(times.first, lessThan(40));
      expect(times.length, inInclusiveRange(58, 62));
      final info = await v.info(out);
      expect(info.size, size);
      expect(info.durationMs, closeTo(2000, 100));
      expect(hasSound(plain), isTrue);
      expect(hasSound(out), isTrue);
      final now = await v.frame(out, 500, maxSide: 1280);
      final d = await gap(now, was, mirror);
      debugPrint('KQ $name: lệch ${d.toStringAsFixed(2)}');
      expect(d, lessThan(4));
      now.dispose();
    }
    was.dispose();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('trang điểm bám theo mặt, giống hệt khi làm trên ảnh', () async {
    final info = await v.info(clip), c = ClipBeauty(engine, clip, info);
    final edit = FaceEdit(look: beautyLooks.firstWhere((l) => l.name == 'Glam'));
    for (final short in const [720.0, 1080.0]) {
      final w = Stopwatch()..start();
      final out = (await c.export(edit, const PhotoLook(), from: 0, to: info.durationMs, short: short, onProgress: (_) {}))!;
      debugPrint('KQ xuất ${short.round()}p: ${w.elapsedMilliseconds}ms cho ${info.durationMs}ms');
      expect((await v.info(out)).size, c.sizeFor(short));
      expect((await v.info(out)).durationMs, closeTo(info.durationMs, 100));
      if (short == 720) {
        for (final t in const [200, 700, 1200, 1700, 1900, 2000, 2150, 2400, 2500, 2800]) {
          final now = await v.frame(out, t, maxSide: 1280), was = await v.frame(clip, t, maxSide: 1280);
          await put(now, 'glam_$t');
          final p = Photo(was), faces = await BeautyEngine.findFaces(p);
          if (faces.isNotEmpty && (t < 1800 || t > 2500)) {
            final still = engine.render(was, faces, BeautyState(faces: {0: edit}), null);
            final d = await gap(now, still), moved = await gap(still, was);
            debugPrint('KQ $t: lệch ${d.toStringAsFixed(2)}, mức thay đổi ${moved.toStringAsFixed(2)}');
            expect(d, lessThan(3));
            // Phải gần ảnh đã trang điểm hơn ảnh gốc, không thì coi như chưa trang điểm gì.
            expect(d, lessThan(await gap(now, was)));
            still.dispose();
          }
          now.dispose();
          p.dispose();
        }
      }
      File(out).deleteSync();
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('phát thử theo kịp đồng hồ, đổi kiểu giữa chừng, dừng được', () async {
    final info = await v.info(clip), c = ClipBeauty(engine, clip, info);
    final w = Stopwatch();
    var look = beautyLooks.first;
    final late = <int>[];
    final done = await c.play(from: 0, to: info.durationMs, clock: () => w.elapsedMilliseconds,
        look: () => (FaceEdit(look: look), const PhotoLook()),
        show: (i, t) {
          w.start();
          late.add(w.elapsedMilliseconds - t);
          if (late.length == 10) look = beautyLooks[4];
          i.dispose();
        });
    debugPrint('KQ phát: ${late.length} khung, trễ $late');
    expect(done, isTrue);
    expect(w.elapsedMilliseconds, closeTo(info.durationMs, 900));
    late.sort();
    expect(late[late.length ~/ 2], lessThan(200));

    var n = 0;
    final stopped = await c.play(from: 0, to: info.durationMs, clock: () => n * 33, look: () => (const FaceEdit(), const PhotoLook()),
        show: (i, _) {
          i.dispose();
          if (++n == 5) v.cancel();
        });
    expect(stopped, isFalse);
    // Dừng xong đọc khung khác được ngay.
    (await v.frame(clip, 100)).dispose();
    expect(await c.export(const FaceEdit(), PhotoLook(filter: photoFilters.last), from: 0, to: 900, short: 480, onProgress: (_) {}), isNotNull);
  });

  testWidgets('màn làm đẹp video: phát, dừng, cắt, lưu, PRO', (t) async {
    await t.runAsync(() async {
      Future<void> wait(bool Function() ready) async {
        for (var i = 0; i < 300 && !ready(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await t.pump();
        }
        expect(ready(), isTrue);
      }

      bool has(Finder f) => f.evaluate().isNotEmpty;
      await t.pumpWidget(ChangeNotifierProvider.value(
          value: PremiumService(), child: MaterialApp(theme: ThemeData.dark(), home: ClipScreen(path: clip, look: beautyLooks.firstWhere((l) => l.name == 'Glam')))));
      final s = t.state<ClipScreenState>(find.byType(ClipScreen));
      await wait(() => s.clip != null);
      s.play().ignore();
      await wait(() => s.playing);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      await s.pause();
      await t.pump();
      expect(s.playing, isFalse);
      // Phát hết thì tự dừng.
      s.play().ignore();
      await wait(() => s.playing);
      await wait(() => !s.playing);
      s.save().ignore();
      await wait(() => has(find.byType(PaywallScreen)));
      Navigator.of(t.element(find.byType(PaywallScreen))).pop();
      await wait(() => !has(find.byType(PaywallScreen)));
      s.edit = FaceEdit(look: beautyLooks.first);
      s.to = 1000;
      s.save().ignore();
      await wait(() => has(find.text('Fast · 720p')));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Fast · 720p'));
      await wait(() => has(find.textContaining('Making your video')));
      await wait(() => has(find.text('Your video is ready')));
      final made = Directory('${(await getTemporaryDirectory()).path}/export').listSync().whereType<File>().where((f) => f.path.contains('BeautyVideo_')).toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect((await v.info(made.last.path)).size.shortestSide, 720);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('đoán thời gian còn lại', () {
    expect(timeLeft(.01, const Duration(seconds: 9)), '');
    expect(timeLeft(.5, const Duration(seconds: 21)), 'About 25 sec left');
    expect(timeLeft(.25, const Duration(seconds: 40)), 'About 2 min left');
  });

  test('lỗi giữa chừng thì báo lỗi, không đưa ra video dở', () async {
    final info = await v.info(clip);
    expect(await v.retouch(clip, (r) async => throw StateError('x'), size: const Size(270, 480), from: 0, to: 300, faces: false), isTrue);
    await expectLater(v.retouch('$_dir/none.mp4', (r) async => null, size: info.size, from: 0, to: 300, faces: false), throwsA(anything));
    await expectLater(v.info('$_dir/none.mp4'), throwsA(anything));
  });
}
