// Chụp ảnh App Store từ giao diện thật, đúng cỡ từng loại máy, không phụ thuộc màn hình thiết bị.
// Cách chạy: docs/APP_STORE_SUBMISSION.md, mục "Chụp lại ảnh". Không nằm trong bản phát hành.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:blur_pic_censor/engine/editor_controller.dart';
import 'package:blur_pic_censor/engine/photo.dart';
import 'package:blur_pic_censor/models/edit_state.dart';
import 'package:blur_pic_censor/screens/batch_screen.dart';
import 'package:blur_pic_censor/screens/check_screen.dart';
import 'package:blur_pic_censor/screens/crop_screen.dart';
import 'package:blur_pic_censor/screens/editor_screen.dart';
import 'package:blur_pic_censor/screens/export_sheet.dart';
import 'package:blur_pic_censor/screens/home_screen.dart';
import 'package:blur_pic_censor/screens/paywall_screen.dart';
import 'package:blur_pic_censor/services/premium_service.dart';
import 'package:blur_pic_censor/services/vision.dart';
import 'package:blur_pic_censor/screens/video_screen.dart';
import 'package:blur_pic_censor/theme.dart';
import 'package:blur_pic_censor/video/tracks.dart';
import 'package:blur_pic_censor/video/video_engine.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../test/helpers.dart';

class Frame {
  const Frame(this.dir, this.size, this.ratio, this.insets);
  final String dir;
  final Size size;
  final double ratio;
  final EdgeInsets insets;
}

const phone = Frame('iphone_1290x2796', Size(430, 932), 3, EdgeInsets.only(top: 54, bottom: 30));
const pad = Frame('ipad_2048x2732', Size(1024, 1366), 2, EdgeInsets.only(top: 24, bottom: 20));

final _key = GlobalKey();
final _stage = ValueNotifier<(Frame, Widget, bool)>((phone, const SizedBox(), true));

class _Pro extends PremiumService {
  _Pro(bool v) {
    isPremium = v;
  }
}

/// Video mẫu là tranh vẽ nên máy không coi là mặt người; báo sẵn vị trí, còn lại đọc file thật.
class _DrawnVideo extends VideoEngine {
  @override
  Future<List<CoverTrack>> findFaces(String path, int durationMs, void Function(double) onProgress) async => [
        for (final r in [const Rect.fromLTRB(330, 740, 670, 1150), const Rect.fromLTRB(840, 670, 1180, 1080)])
          CoverTrack(keys: [
            for (final t in [0, durationMs])
              (t, padFace(Rect.fromLTRB(r.left / 1500, r.top / 2000, r.right / 1500, r.bottom / 2000))),
          ]),
      ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Vision.instance = FakeVision();
  VideoEngine.instance = _DrawnVideo();
  runApp(ValueListenableBuilder(
    valueListenable: _stage,
    builder: (context, v, _) => Directionality(
      textDirection: TextDirection.ltr,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        maxWidth: v.$1.size.width, minWidth: v.$1.size.width,
        maxHeight: v.$1.size.height, minHeight: v.$1.size.height,
        child: RepaintBoundary(
          key: _key,
          child: MediaQuery(
            data: MediaQueryData(size: v.$1.size, padding: v.$1.insets, viewPadding: v.$1.insets, devicePixelRatio: v.$1.ratio),
            child: ChangeNotifierProvider<PremiumService>(
              key: ValueKey(v.$2),
              create: (_) => _Pro(v.$3),
              child: MaterialApp(
                  debugShowCheckedModeBanner: false, theme: buildTheme(), home: v.$2),
            ),
          ),
        ),
      ),
    ),
  ));

  final root = (await getExternalStorageDirectory())!.path;
  final sample = '$root/sample_photo.png';
  Future<void> shot(Frame f, String name, Widget w, {bool pro = true, Future<void> Function()? act, int wait = 900}) async {
    _stage.value = (f, w, pro);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await act?.call();
    await Future<void>.delayed(Duration(milliseconds: wait));
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: f.ratio);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$root/shots/${f.dir}/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
    debugPrint('SHOT ${f.dir}/$name ${img.width}x${img.height}');
    img.dispose();
  }

  try {
    for (final f in [phone, pad]) {
      Future<void> edit(String name, Tool tool, void Function(EditorController c) act) async {
        final key = GlobalKey<EditorScreenState>();
        await shot(f, name, EditorScreen(key: key, photo: await Photo.open(sample), tool: tool),
            act: () async => act(key.currentState!.controller));
      }

      List<Detection> found(Target t) => sampleDetections.where((d) => d.target == t).toList();
      await shot(f, '1_home', const HomeScreen(), pro: false);
      // Màn này dùng bộ nhận diện thật trên giấy tờ mẫu (tool/make_privacy_sample.py).
      final paper = '$root/sample_privacy.jpg';
      Vision.instance = Vision();
      await shot(f, '2_check', CheckScreen(photo: await Photo.open(paper), path: paper), wait: 5000);
      final secrets = (await Vision.instance.detect(await Photo.open(paper), {Target.text, Target.codes}))
          .where((d) => d.target == Target.codes || isSensitive(d.text)).toList();
      Vision.instance = FakeVision();
      await edit('3_faces', Tool.auto, (c) {
        c.addDetections(found(Target.faces));
        c.setFaceCover(FaceCover.emoji);
      });
      final video = GlobalKey<VideoScreenState>();
      await shot(f, '4_video', VideoScreen(key: video, path: '$root/sample_drawn.mp4'),
          wait: 4000, act: () => Future.delayed(const Duration(seconds: 2)));
      {
        final key = GlobalKey<EditorScreenState>();
        await shot(f, '5_id', EditorScreen(key: key, photo: await Photo.open(paper), tool: Tool.watermark), act: () async {
          final c = key.currentState!.controller;
          c.setFx(const EffectSpec(EffectKind.solid));
          c.addDetections(secrets);
          c.setMark(const Watermark('Rental application only'));
        });
      }
      await edit('6_focus', Tool.background, (c) {
        c.setFocus(FocusKind.circle);
        c.apply(c.state.withFocus(c.state.focus!.copyWith(center: const Offset(500, 940), radius: 330)));
      });
      await edit('7_brush', Tool.brush, (c) {
        c.setFx(const EffectSpec(EffectKind.crystal, level: 5));
        c.apply(c.state.add(StrokeItem(EditItem.newId(), width: 190, softness: 0.2, fx: c.fx, points: [
          for (var i = 0; i <= 12; i++) Offset(860 + i * 25, i.isEven ? 740 : 1010),
        ])));
      });
      await edit('8_stamp', Tool.sticker, (c) {
        c.addDetections(found(Target.faces));
        c.addSticker('CENSORED', StickerStyle.stamp, const Color(0xFFFFFFFF));
        final s = c.selected! as StickerItem;
        c.apply(c.state.replace(s.withBox(angle: -0.2, center: const Offset(750, 1330))));
      });
      await shot(f, 'x_batch', BatchScreen(paths: [for (var i = 0; i < 4; i++) sample]), wait: 6000);
      final p = await Photo.open(sample);
      await shot(f, 'x_crop', CropScreen(photo: p, state: const EditState(crop: Rect.fromLTWH(200, 400, 1100, 1100))));
      await shot(f, 'x_export', Scaffold(body: Align(
          alignment: Alignment.bottomCenter, child: ExportSheet(photo: p, state: const EditState()))));
      for (final plan in ['weekly', 'monthly', 'yearly']) {
        await shot(f, 'review_$plan', PaywallScreen(initialPlan: plan), pro: false);
      }
    }
    debugPrint('SHOTS DONE');
  } catch (e, s) {
    debugPrint('SHOTS FAILED $e\n$s');
  }
}
