import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/widgets.dart' show CustomPainter;

import '../beauty/beauty_state.dart';
import '../camera/booth.dart';
import '../motion/motion_look.dart';
import '../motion/particles.dart';
import '../scene/backdrops.dart';

/// Chân dung minh họa vẽ bằng nét, dùng cho trang chủ (không dùng ảnh của ai).
class PortraitArt {
  const PortraitArt({this.skin = const Color(0xFFF3C6A8), this.hair = const Color(0xFF3A2230), this.top = const Color(0xFFE9557B),
      this.lips = const Color(0xFFC98078), this.blush = const Color(0x00000000), this.lid = const Color(0x00000000), this.iris = const Color(0xFF5B3A28),
      this.liner = 0, this.shine = 0, this.tired = false, this.short = false});

  /// Phối màu theo một phong cách có thật trong app.
  factory PortraitArt.of(BeautyLook l) {
    Color pick(BeautyTool t, Color none, [double alpha = 1]) {
      final v = l.set[t];
      return v == null || v.$1 == 0 || t.colors.isEmpty ? none : t.colors[v.$2].withValues(alpha: alpha);
    }

    double k(BeautyTool t) => l.set[t]?.$1 ?? 0;
    final base = Color.lerp(const Color(0xFFF6D0B6), const Color(0xFFC98A5E), k(BeautyTool.tan))!;
    return PortraitArt(
        skin: Color.lerp(base, const Color(0xFFFFE9E2), k(BeautyTool.bright) * .8)!,
        lips: pick(BeautyTool.lipstick, const Color(0xFFD58C84)), blush: pick(BeautyTool.blush, const Color(0x33F08A8A), .2 + .4 * k(BeautyTool.blush)),
        lid: pick(BeautyTool.shadow, const Color(0x00000000), .75), iris: pick(BeautyTool.lens, const Color(0xFF5B3A28)),
        liner: math.max(k(BeautyTool.liner), k(BeautyTool.lashes) * .6), shine: math.max(k(BeautyTool.glow), k(BeautyTool.highlight)));
  }

  final Color skin, hair, top, lips, blush, lid, iris;
  final double liner, shine;
  final bool tired, short;

  /// Vẽ trong khung 100 x 120, đáy khung là ngang ngực.
  void paint(Canvas c) {
    Paint f(Color x) => Paint()..color = x;
    final shade = Color.lerp(skin, const Color(0xFF9A4A3A), .22)!, hairLight = Color.lerp(hair, const Color(0xFFFFB48A), .22)!;
    if (!short) {
      c.drawPath(
          Path()
            ..moveTo(50, 8)
            ..cubicTo(18, 6, 17, 40, 19, 62)
            ..cubicTo(20, 84, 10, 92, 14, 112)
            ..lineTo(86, 112)
            ..cubicTo(90, 92, 80, 84, 81, 62)
            ..cubicTo(83, 40, 82, 6, 50, 8),
          Paint()..shader = Gradient.linear(const Offset(20, 10), const Offset(80, 112), [hair, hairLight]));
    }
    // Vai và cổ.
    c.drawPath(
        Path()
          ..moveTo(4, 122)
          ..cubicTo(6, 102, 24, 98, 40, 94)
          ..lineTo(60, 94)
          ..cubicTo(76, 98, 94, 102, 96, 122)
          ..close(),
        f(top));
    c.drawPath(Path()..addPolygon(const [Offset(41, 72), Offset(59, 72), Offset(60, 93), Offset(50, 104), Offset(40, 93)], true), f(shade));
    // Tai, mặt.
    for (final x in const [26.5, 73.5]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 53), width: 7, height: 12), f(shade));
    }
    final face = Path()
      ..moveTo(27, 44)
      ..cubicTo(27, 14, 73, 14, 73, 44)
      ..cubicTo(73, 64, 65, 80, 50, 82)
      ..cubicTo(35, 80, 27, 64, 27, 44);
    c.drawPath(face, Paint()..shader = Gradient.linear(const Offset(36, 24), const Offset(68, 82), [skin, Color.lerp(skin, shade, .45)!]));
    c.save();
    c.clipPath(face);
    for (final x in const [36.0, 64.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 61), width: 15, height: 9), f(blush)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4));
      if (shine > 0) {
        c.drawOval(Rect.fromCenter(center: Offset(x + (x < 50 ? -1 : 1), 56), width: 8, height: 3), f(Color.fromRGBO(255, 255, 255, .5 * shine))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1));
      }
    }
    if (tired) {
      for (final x in const [38.5, 61.5]) {
        c.drawArc(Rect.fromCenter(center: Offset(x, 52), width: 12, height: 9), .3, 2.5, false, f(const Color(0x55704A58))..style = PaintingStyle.stroke..strokeWidth = 2);
      }
      for (final p in const [Offset(34, 66), Offset(41, 70), Offset(66, 64), Offset(58, 31), Offset(43, 28), Offset(62, 71)]) {
        c.drawCircle(p, 1.2, f(const Color(0xAAD0605A)));
      }
    }
    c.restore();
    // Mắt.
    for (final s in const [-1.0, 1.0]) {
      c.save();
      c.translate(50 + s * 11.5, 49);
      c.scale(s, 1);
      final eye = Path()
        ..moveTo(-6, 1)
        ..quadraticBezierTo(0, -5.4, 6.4, -.6)
        ..quadraticBezierTo(1, 4, -6, 1);
      c.drawPath(Path()..moveTo(-6.5, 1)..quadraticBezierTo(0, -11, 8.5, -2.5)..quadraticBezierTo(2, -4, -6.5, 1), f(lid));
      c.drawPath(eye, f(const Color(0xFFFFFFFF)));
      c.save();
      c.clipPath(eye);
      c.drawCircle(const Offset(.4, -.7), 3.1, f(iris));
      c.drawCircle(const Offset(.4, -.7), 1.5, f(const Color(0xFF17100F)));
      c.drawCircle(Offset(.4 - s * 1.1, -1.9), .85, f(const Color(0xFFFFFFFF)));
      c.restore();
      c.drawPath(
          Path()..moveTo(-6.2, 1)..quadraticBezierTo(0, -5.8, 6.6 + 1.8 * liner, -.8 - 1.8 * liner),
          f(const Color(0xFF24161A))..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = .9 + .8 * liner);
      if (liner > .3) {
        for (final (x, y) in const [(1.5, -3.4), (3.6, -2.7), (5.4, -1.7)]) {
          c.drawLine(Offset(x, y), Offset(x + 1.2, y - 2), f(const Color(0xFF24161A))..strokeWidth = .6..strokeCap = StrokeCap.round);
        }
      }
      c.drawPath(Path()..moveTo(-6, -7.6)..quadraticBezierTo(1, -11.4, 7.6, -7.8), f(hair)..style = PaintingStyle.stroke..strokeWidth = 1.7..strokeCap = StrokeCap.round);
      c.restore();
    }
    c.drawPath(Path()..moveTo(51, 51)..quadraticBezierTo(53.5, 60, 50.5, 62)..quadraticBezierTo(49, 62.6, 47.5, 61.6),
        f(shade)..style = PaintingStyle.stroke..strokeWidth = 1.1..strokeCap = StrokeCap.round);
    // Môi.
    c.drawPath(
        Path()
          ..moveTo(41.5, 69.6)
          ..quadraticBezierTo(46, 66.4, 50, 68.2)
          ..quadraticBezierTo(54, 66.4, 58.5, 69.6)
          ..quadraticBezierTo(50, 77, 41.5, 69.6),
        f(lips));
    c.drawPath(Path()..moveTo(42, 69.7)..quadraticBezierTo(50, 71.4, 58, 69.7), f(Color.lerp(lips, const Color(0xFF3A0A14), .5)!)..style = PaintingStyle.stroke..strokeWidth = .7);
    if (shine > 0) c.drawOval(const Rect.fromLTWH(47.5, 71.6, 5, 1.2), f(Color.fromRGBO(255, 255, 255, .55 * shine)));
    // Mái.
    c.drawPath(
        Path()
          ..moveTo(24, 50)
          ..cubicTo(20, 10, 44, 6, 52, 8)
          ..cubicTo(80, 8, 80, 34, 76, 50)
          ..cubicTo(74, 34, 66, 26, 58, 22)
          ..cubicTo(48, 32, 32, 34, 24, 50),
        Paint()..shader = Gradient.linear(const Offset(30, 8), const Offset(72, 46), [hairLight, hair]));
  }

  /// Đặt chân dung vào [box], đáy chạm đáy khung.
  void paintIn(Canvas c, Rect box, {double zoom = 1}) {
    final k = box.height / 120 * zoom;
    c.save();
    c.clipRect(box);
    c.translate(box.center.dx - 50 * k, box.bottom - 120 * k + (zoom - 1) * 34 * k);
    c.scale(k);
    paint(c);
    c.restore();
  }
}

class ArtPainter extends CustomPainter {
  const ArtPainter(this.draw);
  final void Function(Canvas c, Size s) draw;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    draw(canvas, size);
  }

  @override
  bool shouldRepaint(ArtPainter old) => false;
}

Backdrop _drop(String name) => backdrops.firstWhere((b) => b.name == name);
const _friend = PortraitArt(skin: Color(0xFFD9A27C), hair: Color(0xFF1D1A22), top: Color(0xFF3F8FD2), short: true);
const _plain = PortraitArt(skin: Color(0xFFE2B79C), tired: true, lips: Color(0xFFB98A82), top: Color(0xFF8D8796));

/// Trước / sau, chia chéo ở giữa.
void heroArt(Canvas c, Size s) {
  final all = Offset.zero & s;
  c.drawRect(all, Paint()..color = const Color(0xFFB9B4BE));
  _plain.paintIn(c, all);
  final cut = Path()..addPolygon([Offset(s.width * .56, 0), Offset(s.width, 0), Offset(s.width, s.height), Offset(s.width * .44, s.height)], true);
  c.save();
  c.clipPath(cut);
  _drop('Rose glow').paint(c, s);
  PortraitArt.of(beautyLooks.firstWhere((l) => l.name == 'Glam')).paintIn(c, all);
  c.restore();
  c.drawLine(Offset(s.width * .56, 0), Offset(s.width * .44, s.height), Paint()..color = const Color(0xFFFFFFFF)..strokeWidth = 2.5);
}

void lookArt(BeautyLook l, Canvas c, Size s) {
  c.drawRect(Offset.zero & s, Paint()..shader = Gradient.linear(Offset.zero, Offset(s.width, s.height), [l.swatch.$1.withValues(alpha: 1), l.swatch.$2.withValues(alpha: 1)]));
  PortraitArt.of(l).paintIn(c, Offset.zero & s, zoom: 1.12);
}

void swapArt(Canvas c, Size s) {
  _drop('Sunset').paint(c, s);
  c.save();
  c.clipPath(Path()..addPolygon([Offset(s.width * .5, 0), Offset(s.width, 0), Offset(s.width, s.height), Offset(s.width * .5, s.height)], true));
  _drop('Beach').paint(c, s);
  c.restore();
  const PortraitArt().paintIn(c, Offset(0, s.height * .1) & Size(s.width, s.height * .9));
}

void removeArt(Canvas c, Size s) {
  _drop('Sky').paint(c, s);
  final ghost = Rect.fromLTWH(s.width * .58, s.height * .3, s.width * .4, s.height * .7);
  c.saveLayer(null, Paint()..color = const Color(0x55000000));
  _friend.paintIn(c, ghost);
  c.restore();
  const PortraitArt().paintIn(c, Rect.fromLTWH(0, s.height * .1, s.width * .74, s.height * .9));
  final p = Paint()..color = const Color(0xFFFFFFFF)..strokeWidth = 2.5..strokeCap = StrokeCap.round, o = Offset(s.width * .84, s.height * .5), r = s.height * .055;
  c.drawCircle(o, r * 2, Paint()..color = const Color(0xFFFF4F7E));
  c.drawLine(o - Offset(r, r) * .8, o + Offset(r, r) * .8, p);
  c.drawLine(o + Offset(r, -r) * .8, o + Offset(-r, r) * .8, p);
}

void addArt(Canvas c, Size s) {
  _drop('Golden').paint(c, s);
  _friend.paintIn(c, Rect.fromLTWH(s.width * .4, s.height * .12, s.width * .62, s.height * .88));
  const PortraitArt().paintIn(c, Rect.fromLTWH(-s.width * .04, s.height * .16, s.width * .66, s.height * .84));
}

void studioArt(Canvas c, Size s) {
  _drop('Studio').paint(c, s);
  const PortraitArt(top: Color(0xFF2B3245)).paintIn(c, Offset(0, s.height * .08) & Size(s.width, s.height * .92));
}

/// Cảnh mẫu để hiện các bộ lọc.
void filterArt(Canvas c, Size s) {
  _drop('Beach').paint(c, s);
  const PortraitArt().paintIn(c, Offset(0, s.height * .12) & Size(s.width, s.height * .88));
}

/// Khung ghép 4 kiểu, thu nhỏ vừa ô.
void boothArt(BoothFrame b, Canvas c, Size s) {
  c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF54344F));
  final w = math.min(s.width * .8, s.height * .9 / b.layout.$2);
  c.translate((s.width - w) / 2, (s.height - b.layout.$2 * w) / 2);
  const tops = ['Blush', 'Sky', 'Rose glow', 'Golden'];
  b.paint(c, w, (i, box) {
    c.save();
    c.translate(box.left, box.top);
    _drop(tops[i]).paint(c, box.size);
    const PortraitArt().paintIn(c, Offset.zero & box.size, zoom: i.isEven ? 1.05 : 1.3);
    c.restore();
  });
}

/// Hiệu ứng hạt trên tranh mẫu.
void fxArt(MotionFx f, Canvas c, Size s) {
  _drop(switch (f) { MotionFx.bokeh => 'City lights', MotionFx.snow => 'Slate', MotionFx.petals => 'Sky', MotionFx.confetti => 'Slate', _ => 'Dream' }).paint(c, s);
  paintFx(c, s, f, .9, .3, front: false);
  const PortraitArt().paintIn(c, Offset(0, s.height * .1) & Size(s.width, s.height * .9));
  paintFx(c, s, f, .9, .3, front: true);
}

/// Ba nhịp của ảnh động: mặt nghiêng qua lại và tim bay.
/// Khung phim có người đã trang điểm; [rec]: đang quay, còn lại là nút phát.
void clipArt(String look, bool rec, Canvas c, Size s) {
  lookArt(beautyLooks.firstWhere((l) => l.name == look), c, s);
  final white = Paint()..color = const Color(0xFFFFFFFF), o = Offset(s.width - 24, 24);
  if (rec) {
    c.drawCircle(o, 11, white);
    c.drawCircle(o, 8, Paint()..color = const Color(0xFFFF3B4E));
    return;
  }
  c.drawCircle(o, 13, Paint()..color = const Color(0x88000000));
  c.drawPath(Path()..addPolygon([o + const Offset(-4, -6), o + const Offset(7, 0), o + const Offset(-4, 6)], true), white);
}

void motionArt(MotionFx f, double tilt, Canvas c, Size s) {
  _drop(switch (f) { MotionFx.hearts => 'Rose glow', MotionFx.petals => 'Sky', MotionFx.bokeh => 'City lights', MotionFx.snow => 'Slate', MotionFx.sparkles => 'Golden', _ => tilt > .07 ? 'Dream' : 'Ocean' }).paint(c, s);
  paintFx(c, s, f, .8, .35, front: false);
  final box = Offset(0, s.height * .08) & Size(s.width, s.height * .92);
  for (final (k, a) in const [(-1.0, .22), (-.5, .32), (1.0, 1.0)]) {
    c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, a));
    c.translate(s.width / 2, s.height);
    c.rotate(k * tilt);
    c.translate(-s.width / 2, -s.height);
    const PortraitArt().paintIn(c, box);
    c.restore();
  }
  paintFx(c, s, f, .8, .35, front: true);
}
