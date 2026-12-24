import 'dart:typed_data';
import 'dart:ui';

import 'beauty_state.dart';
import 'face_mesh.dart';

typedef WarpField = Offset Function(Offset);

double warpFall(double d, double r) {
  if (d >= r) return 0;
  final k = 1 - d * d / (r * r);
  return k * k;
}

/// Kéo các điểm [at] theo [by]; chỗ gần nhiều điểm thì lấy trung bình nên không bị kéo chồng.
WarpField warpPull(List<Offset> at, List<Offset> by, double r) => (q) {
      var sum = Offset.zero, w = 0.0;
      for (var i = 0; i < at.length; i++) {
        final f = warpFall((q - at[i]).distance, r);
        if (f == 0) continue;
        sum += by[i] * f;
        w += f;
      }
      return w <= 1 ? sum : sum / w;
    };

/// Phóng to hoặc thu nhỏ quanh [c], riêng theo chiều ngang và dọc của mặt.
WarpField _scale(FaceGeo g, Offset c, double r, double ku, double kv) => (q) {
      final d = q - c, f = warpFall(d.distance, r);
      return f == 0 ? Offset.zero : g.u * (FaceGeo.dot(d, g.u) * ku * f) + g.v * (FaceGeo.dot(d, g.v) * kv * f);
    };

/// Nắn dáng một khuôn mặt.
class FaceWarp {
  FaceWarp(this.g, this.look) {
    final n = g.unit;
    double k(BeautyTool t) => look.value(t);
    void add(BeautyTool t, WarpField Function(double k) f) {
      if (k(t) != 0) _fields.add(f(k(t)));
    }

    WarpField contour(Map<int, double> left, double k, {double up = 0}) {
      final at = <Offset>[], by = <Offset>[];
      left.forEach((i, w) {
        at.addAll([g.p[i], g.p[_mirror[i]!]]);
        by.addAll([g.u * (n * w * k) - g.v * (n * w * up * k), -g.u * (n * w * k) - g.v * (n * w * up * k)]);
      });
      // Chừa miệng và mũi: chỉ gò má và hàm được kéo vào.
      final pull = warpPull(at, by, n * .30), keep = g.move(g.p[13], 0, -.03);
      return (q) => pull(q) * (1 - warpFall((q - keep).distance, n * .42) * .92);
    }

    add(BeautyTool.slim, (k) => contour(const {93: .025, 132: .045, 58: .06, 172: .07, 136: .07, 150: .06, 149: .045, 176: .025}, k));
    add(BeautyTool.jaw, (k) => contour(const {58: .03, 172: .055, 136: .07, 150: .065, 149: .04}, k, up: .45));
    add(BeautyTool.cheekbones, (k) => contour(const {127: .03, 234: .055, 93: .05, 132: .025}, k));
    add(BeautyTool.smallFace, (k) => _scale(g, g.center, n * 1.25, -.16 * k, -.16 * k));
    add(BeautyTool.chin, (k) {
      final at = g.all(const [152, 148, 377, 176, 400]);
      return warpPull(at, [for (final _ in at) g.v * (n * .075 * k)], n * .30);
    });
    add(BeautyTool.forehead, (k) {
      final at = g.all(const [10, 109, 338, 67, 297, 103, 332]);
      return warpPull(at, [for (final _ in at) -g.v * (n * .08 * k)], n * .28);
    });
    final eL = g.mean(const [33, 133, 159, 145]), eR = g.mean(const [263, 362, 386, 374]);
    add(BeautyTool.eyeSize, (k) => _sum([for (final c in [eL, eR]) _scale(g, c, n * .23, .30 * k, .34 * k)]));
    add(BeautyTool.eyeGap, (k) => warpPull([eL, eR], [-g.u * (n * .03 * k), g.u * (n * .03 * k)], n * .24));
    add(BeautyTool.eyeLift, (k) => warpPull([g.p[33], g.p[263]], [for (var i = 0; i < 2; i++) -g.v * (n * .03 * k)], n * .13));
    final wings = g.mean(const [129, 358]);
    add(BeautyTool.noseSlim, (k) => _scale(g, wings, n * .26, -.34 * k, 0));
    add(BeautyTool.noseLength, (k) {
      final at = g.all(const [2, 4, 98, 327]);
      return warpPull(at, [for (final _ in at) g.v * (n * .04 * k)], n * .17);
    });
    add(BeautyTool.noseTip, (k) => _scale(g, g.p[4], n * .13, -.3 * k, -.3 * k));
    final mouth = g.mean(const [61, 291, 0, 17]);
    final mw = (g.p[61] - g.p[291]).distance;
    add(BeautyTool.lipFull, (k) => _scale(g, mouth, mw * .85, .06 * k, .42 * k));
    add(BeautyTool.lipWidth, (k) => _scale(g, mouth, mw * .95, .22 * k, 0));
    add(BeautyTool.smile, (k) => _sum([
          warpPull([g.p[61], g.p[291]],
              [(-g.v * .042 - g.u * .02) * (n * k), (-g.v * .042 + g.u * .02) * (n * k)], n * .17),
          warpPull([g.p[205], g.p[425]], [for (var i = 0; i < 2; i++) -g.v * (n * .012 * k)], n * .2),
        ]));
    add(BeautyTool.browLift, (k) {
      final at = [...g.all(browTopL), ...g.all(browTopR)];
      return warpPull(at, [for (final _ in at) -g.v * (n * .035 * k)], n * .13);
    });
  }

  static const _mirror = {
    93: 323, 132: 361, 58: 288, 172: 397, 136: 365, 150: 379, 149: 378, 176: 400, 127: 356, 234: 454,
  };
  final FaceGeo g;
  final FaceEdit look;
  final _fields = <WarpField>[];
  bool get isEmpty => _fields.isEmpty;

  static WarpField _sum(List<WarpField> f) => (q) => f.fold(Offset.zero, (s, e) => s + e(q));

  Offset move(Offset q) => _fields.fold(Offset.zero, (s, f) => s + f(q));
  Rect get bounds => Rect.fromCenter(center: g.center, width: g.unit * 2.8, height: g.unit * 3.1);
}

/// Vẽ [img] đã nắn dáng. Vùng ngoài các khuôn mặt giữ nguyên.
void paintWarped(Canvas canvas, Image img, List<FaceWarp> warps) {
  canvas.drawImage(img, Offset.zero, Paint());
  final frame = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  final shader = ImageShader(img, TileMode.clamp, TileMode.clamp,
      Matrix4Identity.storage, filterQuality: FilterQuality.medium);
  const n = 64;
  for (final w in warps) {
    if (w.isEmpty) continue;
    final box = w.bounds.intersect(frame);
    if (box.width <= 0 || box.height <= 0) continue;
    final to = Float32List((n + 1) * (n + 1) * 2), from = Float32List(to.length);
    var o = 0;
    for (var y = 0; y <= n; y++) {
      for (var x = 0; x <= n; x++) {
        final q = Offset(box.left + box.width * x / n, box.top + box.height * y / n);
        // Hai mặt sát nhau: cộng cả hai để vùng chung không bị rách.
        final d = warps.fold(Offset.zero, (s, e) => s + e.move(q));
        from[o] = q.dx;
        from[o + 1] = q.dy;
        // Mép ảnh chỉ được trượt dọc theo mép.
        to[o] = q.dx <= 0 || q.dx >= frame.right ? q.dx : q.dx + d.dx;
        to[o + 1] = q.dy <= 0 || q.dy >= frame.bottom ? q.dy : q.dy + d.dy;
        o += 2;
      }
    }
    final idx = Uint16List(n * n * 6);
    o = 0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final a = y * (n + 1) + x;
        idx.setAll(o, [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]);
        o += 6;
      }
    }
    canvas.save();
    canvas.clipRect(frame);
    canvas.drawVertices(Vertices.raw(VertexMode.triangles, to, textureCoordinates: from, indices: idx),
        BlendMode.srcOver, Paint()..shader = shader);
    canvas.restore();
  }
}

class Matrix4Identity {
  static final storage = Float64List.fromList([for (var i = 0; i < 16; i++) i % 5 == 0 ? 1.0 : 0.0]);
}

