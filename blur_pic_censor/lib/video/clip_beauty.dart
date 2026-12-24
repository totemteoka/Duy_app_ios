import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import '../beauty/beauty_engine.dart';
import '../beauty/beauty_state.dart';
import '../beauty/face_mesh.dart';
import '../beauty/face_outline.dart';
import '../camera/camera_feed.dart' show FaceSmoother;
import '../engine/effects.dart' show imageFromRgba;
import 'video_engine.dart';

/// Giữ lớp làm đẹp khỏi nháy: mặt mới thấy thì hiện dần, mất dấu hoặc quay nghiêng hẳn thì tan dần.
class FaceFader {
  static const _step = .25;
  final _smoother = FaceSmoother();
  var _all = <(BeautyFace, double)>[];
  bool _first = true;

  List<(BeautyFace, double)> call(List<BeautyFace> now) {
    final old = [..._all], out = <(BeautyFace, double)>[];
    for (final f in _smoother(now)) {
      final i = old.indexWhere((o) => (o.$1.points[4] - f.points[4]).distance < .12);
      final before = i < 0 ? (_first ? facing(f) : 0.0) : old.removeAt(i).$2;
      out.add((f, before + (facing(f) - before).clamp(-_step, _step)));
    }
    // Mặt vừa mất: để nguyên chỗ cũ thêm vài khung cho tan đi.
    for (final (f, k) in old) {
      if (k > _step) out.add((f, k - _step));
    }
    _first = false;
    return _all = out;
  }

  /// 1 = nhìn thẳng, về 0 khi quay nghiêng hẳn, lúc đó lưới mặt không còn đáng tin.
  static double facing(BeautyFace f) {
    final a = (f.points[1] - f.points[234]).distance, b = (f.points[1] - f.points[454]).distance;
    return ((math.min(a, b) / math.max(1e-6, math.max(a, b)) - .08) / .14).clamp(0, 1);
  }
}

/// Làm đẹp video: từng khung hình đi qua đúng các bước như ảnh.
class ClipBeauty {
  ClipBeauty(this.engine, this.path, this.info, {this.mirror = false});
  final BeautyEngine engine;
  final String path;
  final VideoInfo info;

  /// Video quay bằng camera trước: lật lại cho giống lúc ngắm.
  final bool mirror;

  /// Cỡ khung với cạnh ngắn không quá [short], số chẵn vì bộ nén cần vậy.
  ui.Size sizeFor(double short) {
    final k = math.min(1.0, short / info.size.shortestSide);
    int even(double v) => math.max(2, (v * k / 2).round() * 2);
    return ui.Size(even(info.size.width).toDouble(), even(info.size.height).toDouble());
  }

  static Future<(ui.Image, List<BeautyFace>)> _open(Map<String, Object?> r) async {
    final bytes = r['bytes']! as Uint8List, w = r['width']! as int, h = r['height']! as int;
    final size = ui.Size(w.toDouble(), h.toDouble());
    return (await imageFromRgba(bytes, w, h), [
      for (final f in r['faces']! as List)
        if (meshFrom(f, size) case final mesh?) BeautyFace.measure(mesh, bytes, w, h),
    ]);
  }

  /// Giải phóng [frame] và trả về ảnh mới.
  ui.Image _render(ui.Image frame, List<(BeautyFace, double)> faces, FaceEdit edit, PhotoLook grade) {
    try {
      return engine.render(frame, [for (final (f, _) in faces) f],
          BeautyState(faces: {for (final (i, (_, k)) in faces.indexed) i: edit.faded(k)}, photo: grade), null);
    } finally {
      frame.dispose();
    }
  }

  /// Phát thử đoạn [from]..[to]. [clock] cho biết đang phát tới ms nào (tính từ [from]), nhờ đó khung trễ được bỏ qua
  /// và khung sớm được chờ. [look] được hỏi lại ở từng khung, nên đổi kiểu khi đang phát là thấy ngay.
  Future<bool> play({required int from, required int to, required int Function() clock,
      required (FaceEdit, PhotoLook) Function() look, required void Function(ui.Image image, int t) show}) {
    final fader = FaceFader();
    return VideoEngine.instance.retouch(path, size: sizeFor(480), from: from, to: to, faces: true, mirror: mirror, mute: true, (r) async {
      final t = r['t']! as int;
      final (frame, faces) = await _open(r);
      final (edit, grade) = look();
      final out = _render(frame, fader(faces), edit, grade);
      final early = t - clock();
      if (early > 4) await Future<void>.delayed(Duration(milliseconds: math.min(early, 400)));
      show(out, t);
      return clock();
    });
  }

  /// Trả về đường dẫn file mới, null nếu bị hủy.
  Future<String?> export(FaceEdit edit, PhotoLook grade, {required int from, required int to, bool mute = false, double short = 1080,
      required void Function(double) onProgress}) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/export');
    await dir.create(recursive: true);
    final out = '${dir.path}/BeautyVideo_${DateTime.now().microsecondsSinceEpoch}.mp4';
    final fader = FaceFader();
    Object? problem;
    var done = 0;
    final ok = await VideoEngine.instance.retouch(path, out: out, size: sizeFor(short), from: from, to: to,
        faces: !edit.isEmpty || grade.value(PhotoTool.spotlight) > 0, mirror: mirror, mute: mute, (r) async {
      try {
        final (frame, faces) = await _open(r);
        final img = _render(frame, fader(faces), edit, grade);
        try {
          final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          onProgress(math.min(1, (r['t']! as int) / math.max(1, to - from)));
          done++;
          return data.buffer.asUint8List();
        } finally {
          img.dispose();
        }
      } catch (e) {
        problem ??= e;
        VideoEngine.instance.cancel();
        return null;
      }
    });
    // Không bao giờ đưa ra video có khung chưa được làm đẹp.
    if (problem != null) throw problem!;
    if (ok && done == 0) throw StateError('no frames');
    if (!ok) File(out).delete().ignore();
    return ok ? out : null;
  }
}
