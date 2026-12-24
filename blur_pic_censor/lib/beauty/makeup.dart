import 'dart:math' as math;
import 'dart:ui';

import 'beauty_state.dart';
import 'face_mesh.dart';

bool hasMakeup(FaceEdit e) => const [
      BeautyTool.freckles, BeautyTool.contour, BeautyTool.blush, BeautyTool.highlight, BeautyTool.brows, BeautyTool.shadow, //
      BeautyTool.shimmer, BeautyTool.lens, BeautyTool.liner, BeautyTool.lashes, BeautyTool.lipstick, BeautyTool.gloss,
    ].any((t) => e.value(t) > 0);

/// Vẽ trang điểm lên một khuôn mặt, trước khi nắn dáng để màu đi theo da.
void paintMakeup(Canvas canvas, FaceGeo g, FaceEdit e) {
  final m = _Makeup(canvas, g, e);
  double k(BeautyTool t) => e.value(t);
  if (k(BeautyTool.freckles) > 0) m.freckles(k(BeautyTool.freckles));
  if (k(BeautyTool.contour) > 0) m.contour(k(BeautyTool.contour));
  if (k(BeautyTool.blush) > 0) m.blush(k(BeautyTool.blush), e.paint(BeautyTool.blush));
  if (k(BeautyTool.highlight) > 0) m.highlight(k(BeautyTool.highlight));
  if (k(BeautyTool.brows) > 0) m.brows(k(BeautyTool.brows), e.paint(BeautyTool.brows));
  if (k(BeautyTool.shadow) > 0) m.shadow(k(BeautyTool.shadow), e.paint(BeautyTool.shadow));
  if (k(BeautyTool.shimmer) > 0) m.shimmer(k(BeautyTool.shimmer));
  if (k(BeautyTool.lens) > 0) m.lens(k(BeautyTool.lens), e.paint(BeautyTool.lens));
  if (k(BeautyTool.liner) > 0) m.liner(k(BeautyTool.liner));
  if (k(BeautyTool.lashes) > 0) m.lashes(k(BeautyTool.lashes));
  if (k(BeautyTool.lipstick) > 0) m.lips(k(BeautyTool.lipstick), e.paint(BeautyTool.lipstick));
  if (k(BeautyTool.gloss) > 0) m.gloss(k(BeautyTool.gloss));
}

class _Makeup {
  _Makeup(this.c, this.g, this.e);
  final Canvas c;
  final FaceGeo g;
  final FaceEdit e;
  double get n => g.unit;
  late final Rect _box = Rect.fromCenter(center: g.center, width: n * 2.2, height: n * 2.4);

  /// Vẽ một lớp rồi hòa vào ảnh theo [mode].
  void _layer(BlendMode mode, double alpha, void Function() draw) {
    c.saveLayer(_box, Paint()
      ..blendMode = mode
      ..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0, 1)));
    draw();
    c.restore();
  }

  /// Vẽ một lần rồi hòa vào ảnh nhiều lượt [passes], cho các lớp dùng chung một hình.
  void _stamp(Rect area, List<(BlendMode, double)> passes, void Function(Canvas c) draw) {
    final r = Rect.fromLTRB(area.left.floorToDouble(), area.top.floorToDouble(), area.right.ceilToDouble(), area.bottom.ceilToDouble());
    if (r.isEmpty) return;
    final rec = PictureRecorder();
    draw(Canvas(rec)..translate(-r.left, -r.top));
    final pic = rec.endRecording();
    final img = pic.toImageSync(r.width.round(), r.height.round());
    pic.dispose();
    for (final (mode, alpha) in passes) {
      c.drawImage(img, r.topLeft, Paint()
        ..blendMode = mode
        ..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0, 1)));
    }
    img.dispose();
  }

  Paint _fill(Color color, [double blur = 0]) => Paint()
    ..color = color
    ..isAntiAlias = true
    ..maskFilter = blur * n > .4 ? MaskFilter.blur(BlurStyle.normal, blur * n) : null;

  /// Vệt tròn mềm, dẹt theo hướng [angle] so với trục mặt.
  void _soft(Offset at, double rx, double ry, double angle, Color color, [Canvas? on]) {
    final c = on ?? this.c;
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(g.u.direction + angle);
    c.scale(1, ry / rx);
    final r = rx * n;
    c.drawCircle(Offset.zero, r, Paint()
      ..shader = Gradient.radial(Offset.zero, r, [
        color, color.withValues(alpha: color.a * .72), color.withValues(alpha: color.a * .25), color.withValues(alpha: 0),
      ], const [0, .35, .7, 1]));
    c.restore();
  }

  void _offEyes(void Function() draw) {
    c.save();
    c.clipPath(Path.combine(PathOperation.difference, Path()..addRect(_box), g.eyes));
    draw();
    c.restore();
  }

  void _onFace(void Function() draw) {
    c.save();
    c.clipPath(g.oval);
    draw();
    c.restore();
  }

  void lips(double a, Color color) {
    _stamp(g.lips.getBounds().inflate(n * .03), [
      (BlendMode.color, a * .74),
      // Son đậm hơn môi thì cần tối đi, son sáng thì tươi lên.
      (BlendMode.multiply, a * (1 - color.computeLuminance()) * .42),
      (BlendMode.softLight, a * .35),
    ], (c) => c.drawPath(g.lips, _fill(color, .006)));
  }

  void gloss(double a) {
    c.save();
    c.clipPath(g.lips);
    final w = (g.p[61] - g.p[291]).distance / n;
    final low = Offset.lerp(g.p[14], g.p[17], .42)!, up = Offset.lerp(g.p[13], g.p[0], .55)!;
    _layer(BlendMode.softLight, a * .8, () {
      _soft(low, w * .34, .035, 0, const Color(0xFFFFFFFF));
      _soft(up, w * .2, .018, 0, const Color(0xFFFFFFFF));
    });
    _layer(BlendMode.screen, a * .5, () => _soft(low - g.u * (n * w * .06), w * .17, .013, 0, const Color(0xFFFFF4F0)));
    c.restore();
  }

  void blush(double a, Color color) => _onFace(() {
        void both() {
          for (final (i, j, s) in const [(205, 117, -1.0), (425, 346, 1.0)]) {
            _soft(g.move(Offset.lerp(g.p[i], g.p[j], .45)!, .035 * s, 0), .20, .125, .42 * -s, color);
          }
        }
        _layer(BlendMode.multiply, a * .45, both);
        _layer(BlendMode.color, a * .28, both);
      });

  void contour(double a) => _onFace(() {
        const brown = Color(0xFF7A4A36);
        _layer(BlendMode.multiply, a * .62, () {
          for (final (ear, mouth, s) in const [(132, 61, -1.0), (361, 291, 1.0)]) {
            final from = g.p[ear], to = g.p[mouth];
            for (var i = 0; i < 5; i++) {
              _soft(Offset.lerp(from, to, .12 + i * .09)!, .13 - i * .012, .055, .5 * -s, brown.withValues(alpha: .5 - i * .08));
            }
            _soft(g.p[s < 0 ? 54 : 284], .16, .12, .6 * s, brown.withValues(alpha: .45));
          }
          // Hai cạnh sống mũi.
          c.drawPath(
              join([for (final k in const [[55, 193, 122, 198], [285, 417, 351, 420]]) smooth(g.all(k), close: false)]),
              _fill(brown.withValues(alpha: .5), .014)
                ..style = PaintingStyle.stroke
                ..strokeWidth = n * .022
                ..strokeCap = StrokeCap.round);
          _soft(g.move(g.p[17], 0, .045), .09, .025, 0, brown.withValues(alpha: .4));
        });
      });

  void highlight(double a) => _onFace(() {
        const light = Color(0xFFFFF3E4);
        void spots(Canvas c) {
          c.drawPath(smooth(g.all(const [168, 6, 197, 195, 5]), close: false),
              _fill(light, .010)
                ..style = PaintingStyle.stroke
                ..strokeWidth = n * .014
                ..strokeCap = StrokeCap.round);
          _soft(g.p[4], .035, .03, 0, light, c);
          _soft(g.p[151], .16, .09, 0, light.withValues(alpha: .6), c);
          _soft(g.p[199], .08, .05, 0, light.withValues(alpha: .4), c);
          _soft(g.p[0], .035, .012, 0, light, c);
          _soft(Offset.lerp(g.p[117], g.p[123], .3)!, .13, .055, .5, light.withValues(alpha: .55), c);
          _soft(Offset.lerp(g.p[346], g.p[352], .3)!, .13, .055, -.5, light.withValues(alpha: .55), c);
          for (final i in const [133, 362]) {
            _soft(g.p[i], .03, .025, 0, light, c);
          }
        }
        _stamp(g.oval.getBounds().inflate(1), [(BlendMode.softLight, a * .62), (BlendMode.screen, a * .10)], spots);
      });

  void brows(double a, Color color) {
    final both = join([g.brow(browTopL, browLowL), g.brow(browTopR, browLowR)]);
    _stamp(both.getBounds().inflate(n * .04), [(BlendMode.multiply, a * .6), (BlendMode.color, a * .35)],
        (c) => c.drawPath(both, _fill(color, .010)));
  }

  /// Vùng mí: từ mi mắt lên [height] quãng đường tới chân mày.
  Path _lid(List<int> up, List<int> brow, double height, double side) {
    final lid = g.all(up);
    final top = <Offset>[];
    for (var i = 0; i < lid.length; i++) {
      final t = i / (lid.length - 1);
      final b = _along(g.all(brow), t);
      top.add(Offset.lerp(lid[i], b, height * (i == 0 ? .75 : 1))! + g.u * (side * n * .03 * (1 - t)));
    }
    return smooth([...lid, ...top.reversed]);
  }

  static Offset _along(List<Offset> k, double t) {
    final x = t * (k.length - 1), i = x.floor().clamp(0, k.length - 2);
    return Offset.lerp(k[i], k[i + 1], x - i)!;
  }

  void shadow(double a, Color color) => _offEyes(() {
        void both(double h, double blur, double alpha) {
          c.drawPath(join([_lid(upperL, browLowL, h, -1), _lid(upperR, browLowR, h, 1)]), _fill(color.withValues(alpha: alpha), blur));
        }
        _layer(BlendMode.multiply, a * .85, () {
          both(.62, .022, .55);
          both(.34, .012, .75);
        });
        _layer(BlendMode.color, a * .45, () => both(.55, .02, .8));
        // Bóng nhẹ dưới mi dưới.
        _layer(BlendMode.multiply, a * .4, () {
          c.drawPath(
              join([
                for (final l in const [lowerL, lowerR])
                  smooth([for (final q in g.all(l).take(6)) q + g.v * (n * .006)], close: false),
              ]),
              _fill(color, .007)
                ..style = PaintingStyle.stroke
                ..strokeWidth = n * .012);
        });
      });

  void shimmer(double a) => _offEyes(() {
        final spots = [for (final (i, j) in const [(159, 52), (386, 282)]) Offset.lerp(g.p[i], g.p[j], .22)!];
        _layer(BlendMode.softLight, a * .7, () {
          for (final s in spots) {
            _soft(s, .075, .032, 0, const Color(0xFFFFF0DC));
          }
        });
        final r = math.Random(7);
        _layer(BlendMode.screen, a * .8, () {
          for (final s in spots) {
            for (var i = 0; i < 26; i++) {
              final q = g.move(s, (r.nextDouble() - .5) * .14, (r.nextDouble() - .5) * .045);
              c.drawCircle(q, n * (.0012 + r.nextDouble() * .002),
                  _fill(const Color(0xFFFFF1DE).withValues(alpha: .25 + r.nextDouble() * .6)));
            }
          }
        });
      });

  void liner(double a) {
    final both = Path();
    for (final (up, s) in const [(upperL, -1.0), (upperR, 1.0)]) {
      final lid = g.all(up);
      final len = .01 + a * .075;
      final tip = g.move(lid[0], s * len, -len * .55);
      final thick = n * (.006 + a * .012);
      final top = [
        for (var i = 0; i < lid.length; i++) lid[i] - g.v * (thick * (1 - .85 * i / (lid.length - 1))),
      ];
      final path = Path()..moveTo(tip.dx, tip.dy);
      path.quadraticBezierTo(top[0].dx + g.u.dx * s * n * .012, top[0].dy, top[1].dx, top[1].dy);
      for (final q in top.skip(2)) {
        path.lineTo(q.dx, q.dy);
      }
      for (final q in lid.reversed) {
        path.lineTo(q.dx, q.dy);
      }
      path.close();
      both.addPath(path, Offset.zero);
    }
    c.drawPath(both, _fill(const Color(0xFF17100F).withValues(alpha: math.min(1, .45 + a * .5)), .0022));
  }

  void lashes(double a) {
    final r = math.Random(3);
    for (final (up, s) in const [(upperL, -1.0), (upperR, 1.0)]) {
      final lid = g.all(up);
      const count = 26;
      final path = Path();
      for (var i = 0; i < count; i++) {
        final t = i / (count - 1) * .92; // 0 = đuôi mắt
        final base = _along(lid, t);
        final out = s * (.95 - 1.35 * t); // xòe ra ngoài ở đuôi, dựng thẳng ở giữa
        final len = n * (.026 + a * .034) * (1 - .45 * t) * (.8 + r.nextDouble() * .3);
        final end = base + (g.u * out - g.v) * (len * .8);
        final mid = base + (g.u * (out * .75) - g.v * .35) * (len * .8);
        final w = n * (.0016 + a * .0014);
        path
          ..moveTo(base.dx - w, base.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy)
          ..quadraticBezierTo(mid.dx + w, mid.dy, base.dx + w, base.dy)
          ..close();
      }
      c.drawPath(path, _fill(const Color(0xFF120C0B).withValues(alpha: math.min(1, .5 + a * .45)), .0008));
    }
  }

  void lens(double a, Color color) {
    if (g.irises.length < 2) return;
    for (final (i, up, eye) in [(0, upperL, g.eyeL), (1, upperR, g.eyeR)]) {
      final at = g.irises[i], r = g.irisRadius(up) * 1.04;
      c.save();
      c.clipPath(eye);
      void ring(BlendMode mode, double alpha, List<Color> k, List<double> stops) => _layer(mode, alpha,
          () => c.drawCircle(at, r, Paint()..shader = Gradient.radial(at, r, k, stops)));
      final none = color.withValues(alpha: 0);
      ring(BlendMode.color, a * .9, [none, none, color, color, none], const [0, .3, .45, .9, 1]);
      ring(BlendMode.screen, a * .55, [none, none, color, color.withValues(alpha: .35), none], const [0, .32, .5, .86, 1]);
      const edge = Color(0xFF1A1412);
      ring(BlendMode.multiply, a * .6,
          [edge.withValues(alpha: 0), edge.withValues(alpha: 0), edge, edge.withValues(alpha: 0)], const [0, .76, .92, 1]);
      c.restore();
    }
  }

  void freckles(double a) => _onFace(() {
        final r = math.Random(11);
        _layer(BlendMode.multiply, a * .75, () {
          for (var i = 0; i < 95; i++) {
            // Dày ở sống mũi và gò má, thưa dần ra ngoài.
            final x = (r.nextDouble() + r.nextDouble() - 1) * .36, y = (r.nextDouble() + r.nextDouble() - 1) * .13;
            final q = g.move(g.p[195], x, y + .03 + x.abs() * .1);
            c.drawCircle(q, n * (.0022 + r.nextDouble() * .0038),
                _fill(const Color(0xFF9A5B3C).withValues(alpha: .3 + r.nextDouble() * .5), .0012));
          }
        });
      });
}
