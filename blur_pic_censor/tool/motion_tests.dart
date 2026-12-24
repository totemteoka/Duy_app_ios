// Test ảnh động và camera trên thiết bị; khung hình nằm trong files/motion để kéo về xem.
//   --dart-define=NATIVE=motion
import 'dart:io';
import 'dart:ui';

import 'package:blur_pic_censor/widgets/art_picture.dart';
import 'package:blur_pic_censor/beauty/beauty_state.dart';
import 'package:blur_pic_censor/camera/booth.dart';
import 'package:blur_pic_censor/camera/camera_feed.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/motion/clip_writer.dart';
import 'package:blur_pic_censor/motion/motion_look.dart';
import 'package:blur_pic_censor/motion/motion_scene.dart';
import 'package:blur_pic_censor/screens/camera_screen.dart';
import 'package:blur_pic_censor/screens/clip_screen.dart';
import 'package:blur_pic_censor/screens/motion_screen.dart';
import 'package:blur_pic_censor/screens/paywall_screen.dart';
import 'package:blur_pic_censor/services/premium_service.dart';
import 'package:blur_pic_censor/video/video_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Image;
import 'package:provider/provider.dart';

import '../test/helpers.dart';


const _dir = '/sdcard/Android/data/com.honghoa.blurcensor/files';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> put(Image i, String name) async {
    final png = await i.toByteData(format: ImageByteFormat.png);
    Directory('$_dir/motion').createSync(recursive: true);
    File('$_dir/motion/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    i.dispose();
  }

  for (final name in const ['sample_solo', 'sample_portrait']) {
    test('animates $name', () async {
          final photo = await Photo.open('$_dir/$name.jpg');
          final w = Stopwatch()..start();
          final scene = await MotionScene.open(photo.image);
          debugPrint('TIME open $name ${w.elapsedMilliseconds}ms layered ${scene.layered} faces ${scene.hasFaces}');
          expect(scene.hasFaces, isTrue);
          expect(scene.photo.width.isEven && scene.photo.height.isEven, isTrue);
          for (var i = 0; i < 5; i++) {
            await put(scene.render(const MotionLook({MotionTool.blink: 1}), .12 - .025 * (4 - i) * .25), '${name}_lid_$i');
          }
          for (final m in moods) {
            for (final (i, at) in const [.0, .12, .3, .5, .85].indexed) {
              if (m.name != 'Wink' && m.name != 'Breeze' && m.name != 'Shy' && i.isEven) continue;
              await put(scene.render(m.look, at, scale: .5), '${name}_${m.name}_$i');
            }
          }
          scene.dispose();
          photo.dispose();
        });
  }

  testWidgets('tranh minh họa chỉ vẽ một lần', (t) async {
    var drawn = 0;
    Widget page(Key k) => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(key: k, child: SizedBox(width: 50, height: 60, child: ArtPicture('thử một lần', (c, s) {
          drawn++;
          c.drawPaint(Paint()..color = const Color(0xFF00FF00));
        }, radius: 8, shade: true))));
    await t.pumpWidget(page(const Key('a')));
    await t.pump();
    await t.pump();
    expect(t.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    await t.pumpWidget(page(const Key('b')));
    await t.pump();
    expect(t.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    expect(drawn, 1);
  });

  test('writes a looping video', () async {
        final photo = await Photo.open('$_dir/sample_solo.jpg');
        final small = Photo(await _scaled(photo.image));
        final scene = await MotionScene.open(small.image);
        final w = Stopwatch()..start();
        var p = 0.0;
        final path = await ClipWriter.instance.export(scene, moods.firstWhere((m) => m.name == 'Breeze').look,
            loops: 2, onProgress: (v) => p = v, cancelled: () => false);
        debugPrint('TIME video ${w.elapsedMilliseconds}ms ${File(path!).lengthSync()} bytes');
        expect(p, 1);
        final info = await VideoEngine().info(path);
        expect((info.size.width, info.size.height), (540, 720));
        expect(info.durationMs, closeTo(8000, 120));
        File(path).copySync('$_dir/motion/clip.mp4');
        scene.dispose();
        small.dispose();
        photo.dispose();
      }, timeout: const Timeout(Duration(minutes: 3)));

  test('the loop joins without a jump, and nothing moves when everything is off', () async {
    final photo = await Photo.open('$_dir/sample_solo.jpg');
    final scene = await MotionScene.open(photo.image);
    Future<Uint8List> at(MotionLook l, double t) async {
      final i = scene.render(l, t, scale: .25);
      final d = (await i.toByteData())!.buffer.asUint8List();
      i.dispose();
      return d;
    }

    double diff(Uint8List a, Uint8List b) {
      var s = 0;
      for (var i = 0; i < a.length; i++) {
        s += (a[i] - b[i]).abs();
      }
      return s / a.length;
    }

    for (final m in moods) {
      final start = await at(m.look, 0), step = diff(await at(m.look, 1 / 120), start), join = diff(await at(m.look, 119 / 120), start);
      expect(join, lessThan(step * 2 + .6), reason: m.name);
      expect(diff(await at(m.look, .5), start), greaterThan(.05), reason: '${m.name} moves');
    }
    expect(diff(await at(const MotionLook({}), .5), await at(const MotionLook({}), 0)), 0);
    scene.dispose();
    photo.dispose();
  });

  test('a photo without people still opens, with camera moves only', () async {
    final photo = await coordinatePhoto(900, 1200);
    final scene = await MotionScene.open(photo.image);
    expect(scene.hasFaces, isFalse);
    scene.render(moods.last.look, .3, scale: .3).dispose();
    scene.dispose();
    photo.dispose();
  });

  test('what is free and what is PRO', () {
    expect([for (final m in moods) if (m.free) m.name], ['Alive', 'Glitter']);
    expect(moods.first.look.put(MotionTool.smile, .5).usesPro, isTrue);
    expect(moods.first.look.put(MotionTool.smile, 0).usesPro, isFalse);
    expect(moods.first.look.withFx(MotionFx.hearts, 0).usesPro, isFalse);
  });

  test('booth frames: four cells inside the paper, never overlapping', () {
    for (final f in BoothFrame.values) {
      final (cells, h) = f.layout;
      expect(cells.length, 4);
      for (final (i, a) in cells.indexed) {
        expect(a.left > 0 && a.right < 1 && a.top > 0 && a.bottom < h, isTrue, reason: f.label);
        for (final b in cells.skip(i + 1)) {
          expect(a.overlaps(b), isFalse, reason: f.label);
        }
      }
    }
  });

  Future<void> wait(WidgetTester t, bool Function() ready) async {
    for (var i = 0; i < 100 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await t.pump();
    }
  }

  Widget app(Widget home) => ChangeNotifierProvider.value(value: PremiumService(), child: MaterialApp(home: home));

  testWidgets('saving a PRO mood opens the paywall; a free one opens the save sheet', (t) async {
    await t.runAsync(() async {
      await t.pumpWidget(app(MotionScreen(photo: await Photo.open('$_dir/sample_solo.jpg'), mood: moods[2])));
      final s = t.state<MotionScreenState>(find.byType(MotionScreen));
      await wait(t, () => s.scene != null);
      s.save().ignore();
      await wait(t, () => find.byType(PaywallScreen).evaluate().isNotEmpty);
      expect(find.byType(PaywallScreen), findsOneWidget);
      Navigator.of(t.element(find.byType(PaywallScreen))).pop();
      await wait(t, () => find.byType(PaywallScreen).evaluate().isEmpty);
      s.change(moods.first.look);
      s.save().ignore();
      await wait(t, () => find.text('Save live photo').evaluate().isNotEmpty);
      expect(find.text('Save live photo'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  for (final (ratio, taps) in const [(3 / 4, 0), (1.0, 1), (9 / 16, 2)]) {
    testWidgets('camera: the shot is cropped to ${ratio.toStringAsFixed(2)} and handed on', (t) async {
      await t.runAsync(() async {
        final feed = CameraFeed.instance = _FakeFeed();
        Photo? got;
        await t.pumpWidget(app(CameraScreen(plain: true, next: (p, _, _) {
          got = p;
          return const SizedBox();
        })));
        await wait(t, () => feed.frames > 3);
        for (var i = 0; i < taps; i++) {
          await t.tap(find.byTooltip('Photo shape'));
          await t.pump();
        }
        // ignore: avoid_dynamic_calls
        ((t.state(find.byType(CameraScreen)) as dynamic).shoot() as Future<void>).ignore();
        await wait(t, () => got != null);
        expect(got!.size.aspectRatio, closeTo(ratio, .01));
        // Sang màn khác thì camera phải tắt.
        await wait(t, () => !feed.on);
        expect(feed.on, isFalse);
        got!.dispose();
        await t.pumpWidget(const SizedBox());
        CameraFeed.instance = CameraFeed();
      });
    });
  }

  testWidgets('camera: a recorded video opens with the look that was on', (t) async {
    await t.runAsync(() async {
      final feed = CameraFeed.instance = _FakeFeed();
      final look = beautyLooks.firstWhere((l) => l.name == 'Seoul');
      await t.pumpWidget(app(CameraScreen(video: true, look: look)));
      await wait(t, () => feed.frames > 3);
      final s = t.state<CameraScreenState>(find.byType(CameraScreen));
      s.shoot().ignore();
      // Không vẽ lại trong lúc chờ: máy chậm vẽ một khung có khi hết cả 0,7 giây.
      for (var i = 0; i < 200 && feed.tape == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      s.shoot().ignore(); // quá sớm: bỏ qua, vẫn quay tiếp
      expect(feed.stops, 0);
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      await t.pump();
      s.shoot().ignore();
      await wait(t, () => find.byType(ClipScreen).evaluate().isNotEmpty);
      final clip = t.widget<ClipScreen>(find.byType(ClipScreen));
      expect((clip.mirror, clip.recorded, clip.edit!.look!.name), (true, true, 'Seoul'));
      final c = t.state<ClipScreenState>(find.byType(ClipScreen));
      await wait(t, () => c.clip != null);
      expect(c.clip!.mirror, isTrue);
      expect(feed.on, isFalse);
      // Chưa lưu thì phải hỏi trước khi bỏ.
      await t.tap(find.descendant(of: find.byType(ClipScreen), matching: find.byTooltip('Close')));
      await wait(t, () => find.text('Discard this video?').evaluate().isNotEmpty);
      await t.tap(find.text('Discard'));
      await wait(t, () => find.byType(ClipScreen).evaluate().isEmpty && !File(feed.tape!).existsSync());
      expect(File(feed.tape!).existsSync(), isFalse);
      await t.pumpWidget(const SizedBox());
      CameraFeed.instance = CameraFeed();
    });
  });

  testWidgets('camera: no permission shows how to allow it', (t) async {
    await t.runAsync(() async {
      CameraFeed.instance = _FakeFeed(fail: 'denied');
      await t.pumpWidget(app(const CameraScreen()));
      await wait(t, () => find.text('Open Settings').evaluate().isNotEmpty);
      expect(find.text('Open Settings'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      CameraFeed.instance = CameraFeed();
    });
  });

  test('cancelling leaves no file', () async {
        final photo = await Photo.open('$_dir/sample_solo.jpg');
        final scene = await MotionScene.open(photo.image);
        var n = 0;
        final path = await ClipWriter.instance.export(scene, moods.first.look, onProgress: (_) => n++, cancelled: () => n >= 3);
        expect(path, isNull);
        scene.dispose();
        photo.dispose();
      });
}

class _FakeFeed extends CameraFeed {
  _FakeFeed({this.fail});
  final String? fail;
  bool on = false;
  int frames = 0, stops = 0;
  String? tape;
  @override
  Future<CameraInfo> open({required bool front, bool video = false}) async {
    if (fail != null) throw CameraFailure(fail!);
    on = true;
    return CameraInfo(front: front);
  }

  @override
  Future<CameraFrame?> next({required bool faces}) async {
    if (!on) return null;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    frames++;
    final p = await coordinatePhoto(300, 400);
    final i = p.image.clone();
    p.dispose();
    return CameraFrame(i, const []);
  }

  @override
  Future<void> shoot(String path, {String flash = 'off'}) async => File('$_dir/sample_solo.jpg').copySync(path);
  @override
  Future<bool> record(String path) async {
    File('$_dir/sample_clip.mp4').copySync(tape = path);
    return true;
  }

  @override
  Future<bool?> stopRecording() async {
    stops++;
    return true;
  }

  @override
  Future<void> close() async => on = false;
}

Future<Image> _scaled(Image i) async {
  final rec = PictureRecorder();
  Canvas(rec).drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), const Rect.fromLTWH(0, 0, 540, 720), Paint());
  final pic = rec.endRecording();
  try {
    return await pic.toImage(540, 720);
  } finally {
    pic.dispose();
  }
}
