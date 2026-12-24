// Test phần nhận diện và xuất video thật (ML Kit, Media3), chỉ chạy được trên thiết bị Android.
// Cần đẩy tool/sample_photo.png, tool/sample_privacy.jpg cùng sample_faces.jpg, sample_video.mp4, sample_plate.mp4
// (tạo bằng tool/make_test_media.py) vào thư mục files của app.
import 'dart:io';
import 'dart:ui';

import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/screens/check_screen.dart';
import 'package:blur_pic_censor/services/vision.dart';
import 'package:blur_pic_censor/video/tracks.dart';
import 'package:blur_pic_censor/video/video_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

const _dir = '/sdcard/Android/data/com.honghoa.blurcensor/files';

Rect _box(Detection d) => Rect.fromPoints(d.corners[0], d.corners[2]);

/// Chi tiết còn lại trong vùng [r] (0..1): mức chênh sáng lớn (bách phân vị 99) giữa hai điểm cách nhau 8px.
/// Mắt và miệng nhìn rõ thì số này cao; đã làm mờ thì thấp.
double _detail(Pixels p, Rect r) {
  final d = <int>[];
  for (var y = (r.top * p.h).round(); y < r.bottom * p.h; y += 2) {
    for (var x = (r.left * p.w).round(); x < r.right * p.w - 8; x += 2) {
      final a = p.at(x, y), b = p.at(x + 8, y);
      d.add((a[0] + a[1] + a[2] - b[0] - b[1] - b[2]).abs());
    }
  }
  d.sort();
  return d[d.length * 99 ~/ 100] + 1;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final v = Vision();

  test('native: tìm đúng hai mặt, có vị trí mắt', () async {
    final p = await Photo.open('$_dir/sample_faces.jpg');
    final f = await v.detect(p, {Target.faces});
    debugPrint('KQ mặt: ${f.map((d) => '${_box(d).left.toStringAsFixed(3)},${_box(d).top.toStringAsFixed(3)} ${_box(d).width.toStringAsFixed(3)}').toList()}');
    expect(f, hasLength(2));
    expect(f.every((d) => d.eyes != null && d.eyes!.$1.dx < d.eyes!.$2.dx), isTrue);
    for (final c in const [Offset(400 / 1500, 850 / 2000), Offset(1074 / 1500, 1180 / 2000)]) {
      expect(f.any((d) => _box(d).contains(c)), isTrue, reason: '$c');
    }
    p.dispose();
  });

  test('native: đọc giấy tờ, thẻ, điện thoại, email, biển số, QR', () async {
    final p = await Photo.open('$_dir/sample_privacy.jpg');
    final f = await v.detect(p, {Target.faces, Target.text, Target.codes});
    debugPrint('KQ chữ: ${f.map((d) => '${d.target.name}:${d.text}').toList()}');
    final kinds = f.map((d) => infoKind(d.text)).toSet();
    expect(kinds, containsAll([InfoKind.card, InfoKind.phone, InfoKind.email, InfoKind.plate, InfoKind.date]));
    expect(f.where((d) => d.target == Target.codes), hasLength(1));
    debugPrint('KQ nhóm: ${groupFindings(f).map((g) => g.title).toList()}');
    final plates = await v.detect(p, {Target.plates});
    expect(plates, hasLength(1));
    expect(_box(plates.single).contains(const Offset(470 / 1500, 1550 / 2000)), isTrue);
    p.dispose();
  });

  test('native: tách nền giữ người, bỏ nền', () async {
    final p = await Photo.open('$_dir/sample_photo.png');
    final m = await v.backgroundMask(p);
    expect(m, isNotNull);
    final a = (await m!.toByteData())!;
    int alpha(double x, double y) => a.getUint8(((y * m.height).toInt() * m.width + (x * m.width).toInt()) * 4 + 3);
    expect(alpha(0.33, 0.45), lessThan(60), reason: 'mặt người');
    expect(alpha(0.05, 0.1), greaterThan(200), reason: 'bầu trời');
    p.dispose();
  });

  test('native: đọc GPS trong ảnh gốc, ảnh lưu ra không còn', () async {
    final i = await v.metadata('$_dir/sample_privacy.jpg');
    expect(i.latitude, closeTo(10.7769, 0.001));
    expect(i.longitude, closeTo(106.7009, 0.001));
    expect(i.camera, 'Example Phone 1');
    expect((await v.metadata('$_dir/sample_photo.png')).isEmpty, isTrue);
  });

  test('native: video, bám mặt và xuất bốn kiểu che', () async {
    const path = '$_dir/sample_video.mp4';
    final e = VideoEngine();
    final info = await e.info(path);
    debugPrint('KQ video: ${info.size} ${info.durationMs}ms');
    expect(info.size, const Size(1280, 720));
    final sw = Stopwatch()..start();
    var last = 0.0;
    final t = await e.findFaces(path, info.durationMs, (v) => last = v);
    debugPrint('KQ quét: ${sw.elapsedMilliseconds}ms ${t.map((k) => '${k.start}-${k.end}').toList()}');
    expect(last, 1);
    expect(t, hasLength(2));
    // Người A đi từ trái sang phải suốt video; người B biến mất sau khoảng 3,3 giây.
    final a = t.firstWhere((k) => k.end > 5000), b = t.firstWhere((k) => k.end < 4500);
    expect(a.at(3000)!.contains(const Offset((40 + 90 * 5.2 + 144) / 1280, 520 / 720)), isTrue);
    expect(a.at(5000)!.contains(const Offset((40 + 150 * 5.2 + 144) / 1280, 520 / 720)), isTrue);

    final checks = <void Function()>[]; // xuất đủ bốn kiểu rồi mới xét, để luôn có file mà xem
    final before = await Pixels.of(await e.frame(path, 3000, maxSide: 1280));
    for (final fx in VideoFx.values) {
      sw.reset();
      b.hidden = fx != VideoFx.pixel; // kiểu này thử thêm việc để hiện một người
      final out = await e.export(path, [a, b],
          fx: fx, level: 7, color: const Color(0xFF00FF00), emoji: '😎', mute: fx == VideoFx.solid,
          durationMs: info.durationMs, onProgress: (_) {});
      debugPrint('KQ xuất ${fx.name}: ${sw.elapsedMilliseconds}ms $out');
      expect(out, isNotNull);
      await File(out!).copy('$_dir/out_${fx.name}.mp4'); // để kéo về xem và soi metadata
      expect(((await e.info(out)).durationMs - info.durationMs).abs(), lessThan(200));
      final after = await Pixels.of(await e.frame(out, 3000, maxSide: 1280));
      Rect core(CoverTrack k) => Rect.fromCenter(center: k.at(3000)!.center, width: k.at(3000)!.width * .55, height: k.at(3000)!.height * .55);
      final ra = _detail(after, core(a)) / _detail(before, core(a));
      final rb = _detail(after, core(b)) / _detail(before, core(b));
      final rest = _detail(after, const Rect.fromLTWH(.02, .02, .3, .3)) / _detail(before, const Rect.fromLTWH(.02, .02, .3, .3));
      debugPrint('KQ nét ${fx.name}: A $ra B $rb nền $rest');
      final mid = after.at(a.at(3000)!.center.dx * after.w, a.at(3000)!.center.dy * after.h);
      checks.add(() {
        if (fx == VideoFx.solid) expect(mid[1] - mid[0], greaterThan(120), reason: '$mid');
        if (fx == VideoFx.emoji) expect(mid[0] - mid[2], greaterThan(80), reason: 'emoji vàng: $mid');
        if (fx == VideoFx.blur || fx == VideoFx.solid) expect(ra, lessThan(0.35), reason: fx.name);
        if (fx == VideoFx.pixel) expect(rb, greaterThan(0.7), reason: 'người được để hiện vẫn rõ');
        expect(rest, inInclusiveRange(0.7, 1.4), reason: fx.name);
      });
    }
    for (final c in checks) {
      c();
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('native: video, che biển số đang chạy và cắt đoạn giữa', () async {
    const path = '$_dir/sample_plate.mp4';
    final e = VideoEngine();
    final info = await e.info(path);
    final sw = Stopwatch()..start();
    final all = await e.findText(path, info.durationMs, (_) {});
    debugPrint('KQ chữ: ${sw.elapsedMilliseconds}ms ${all.map((k) => '${k.kind.name} ${k.start}-${k.end}').toList()}');
    final plates = all.where((k) => k.kind == TrackKind.plate).toList();
    // Biển số giả chạy từ trái sang phải suốt video (tool/make_test_media.py).
    Offset real(int ms) => Offset((60 + ms * .12 + 150) / 1280, 500 / 720);
    for (var ms = 100; ms < info.durationMs - 200; ms += 100) {
      expect(plates.any((k) => k.at(ms)?.contains(real(ms)) ?? false), isTrue, reason: 'biển số lúc $ms ms');
    }
    expect(all.any((k) => k.kind == TrackKind.text), isTrue, reason: 'chữ trên biển hiệu');
    for (final fx in [VideoFx.blur, VideoFx.emoji]) {
      final out = await e.export(path, plates,
          fx: fx, level: 7, color: const Color(0xFF00FF00), emoji: '😎', mute: false,
          durationMs: info.durationMs, from: 2000, to: 5000, onProgress: (_) {});
      await File(out!).copy('$_dir/out_plate_${fx.name}.mp4');
      final cut = await e.info(out);
      debugPrint('KQ cắt: ${cut.durationMs}ms');
      expect((cut.durationMs - 3000).abs(), lessThan(150));
      for (final ms in [100, 1500, 2800]) {
        final p = await Pixels.of(await e.frame(out, ms, maxSide: 1280));
        final c = real(2000 + ms);
        for (final dx in [-110, 0, 110]) {
          final got = p.at(c.dx * p.w + dx, c.dy * p.h);
          expect(got[1] - got[0], greaterThan(120), reason: '${fx.name} $ms ms lệch $dx: $got');
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('native: hơn 64 vùng che cùng lúc vẫn che hết', () async {
    const path = '$_dir/sample_plate.mp4';
    final e = VideoEngine();
    final many = [
      for (var i = 0; i < 80; i++)
        CoverTrack(manual: true, oval: false, keys: [(0, Rect.fromLTWH(.02 + i % 10 * .09, .02 + i ~/ 10 * .11, .05, .06))]),
    ];
    final out = await e.export(path, many,
        fx: VideoFx.solid, level: 7, color: const Color(0xFF00FF00), emoji: '', mute: true,
        durationMs: 6000, to: 1000, onProgress: (_) {});
    final p = await Pixels.of(await e.frame(out!, 500, maxSide: 1280));
    for (final (i, t) in many.indexed) {
      final c = t.keys.first.$2.center, got = p.at(c.dx * p.w, c.dy * p.h);
      expect(got[1] - got[0], greaterThan(120), reason: 'vùng $i: $got');
    }
  });

  test('native: hủy xuất video', () async {
    final e = VideoEngine();
    final r = e.export('$_dir/sample_video.mp4', [CoverTrack(manual: true, keys: [(0, const Rect.fromLTWH(.2, .2, .3, .3))])],
        fx: VideoFx.blur, level: 7, color: const Color(0xFF000000), emoji: '', mute: false,
        durationMs: 6000, onProgress: (_) {});
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await e.cancel();
    expect(await r, isNull);
  });
}
