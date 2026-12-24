import 'dart:math' as math;
import 'dart:ui';

import 'motion_look.dart';

/// Hạt bay quanh người. Mỗi hạt lặp lại đúng một số nguyên lần trong vòng, nên hết vòng là nối liền.
/// [front]: lớp trước mặt người hay lớp phía sau.
void paintFx(Canvas c, Size s, MotionFx fx, double amount, double t, {required bool front}) {
  if (fx == MotionFx.none || amount <= 0) return;
  final n = (amount * switch (fx) {
    MotionFx.sparkles => 46, MotionFx.bokeh => 26, MotionFx.snow => 150, MotionFx.petals => 44, //
    MotionFx.confetti => 110, MotionFx.bubbles => 34, _ => 38,
  }).ceil();
  final m = s.shortestSide;
  for (var i = 0; i < n; i++) {
    final r = math.Random(i * 7919 + fx.index * 101);
    // Một phần ba bay trước mặt, còn lại ở sau lưng.
    if ((i % 3 == 0) != front) continue;
    final x = r.nextDouble(), y = r.nextDouble(), z = r.nextDouble(), hue = r.nextDouble(), turns = 1 + r.nextInt(2);
    final near = front ? 1.35 : .85, phase = (t * turns + y) % 1.0, wave = math.sin(2 * math.pi * (t * turns + z));
    double edge(double p) => (math.min(p, 1 - p) * 8).clamp(0.0, 1.0);
    c.save();
    switch (fx) {
      case MotionFx.sparkles:
        final glow = math.pow(math.max(0, math.sin(2 * math.pi * (t * (1 + turns) + z))), 3).toDouble();
        c.translate(x * s.width, y * s.height);
        c.rotate(z);
        _star(c, m * (.012 + .03 * z * z) * near * (.5 + .5 * glow), glow, Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFE7A8), hue)!);
      case MotionFx.hearts:
        final up = phase, size = m * (.022 + .035 * z) * near * (.6 + .4 * edge(up));
        c.translate((x + wave * .03) * s.width, (1.08 - up * 1.2) * s.height);
        c.rotate(wave * .25);
        _heart(c, size, Color.lerp(const Color(0xFFFF3D6E), const Color(0xFFFF9EBB), hue)!.withValues(alpha: .92 * edge(up)));
      case MotionFx.petals:
        c.translate((x + wave * .06 + phase * .12) * s.width, (-.06 + phase * 1.12) * s.height);
        c.rotate(z * 6 + 2 * math.pi * t * turns);
        c.scale(1, .45 + .4 * math.sin(2 * math.pi * (t * turns + hue)).abs());
        final p = m * (.014 + .016 * z) * near;
        c.drawPath(Path()..moveTo(0, -p)..quadraticBezierTo(p * 1.1, -p * .2, 0, p)..quadraticBezierTo(-p * 1.1, -p * .2, 0, -p),
            Paint()..color = Color.lerp(const Color(0xFFFFC4D6), const Color(0xFFFF8FB1), hue)!.withValues(alpha: .9));
      case MotionFx.bokeh:
        final pulse = .55 + .45 * math.sin(2 * math.pi * (t * turns + hue)), big = m * (.03 + .07 * z) * near;
        final color = Color.lerp(const Color(0xFFFFC46B), hue > .6 ? const Color(0xFF9AC4FF) : const Color(0xFFFF8FA8), z)!;
        c.translate((x + math.sin(2 * math.pi * (t + z)) * .02) * s.width, (y + math.cos(2 * math.pi * (t + z)) * .015) * s.height);
        c.drawCircle(Offset.zero, big, Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(Offset.zero, big, [color.withValues(alpha: .20 * pulse), color.withValues(alpha: .30 * pulse), color.withValues(alpha: 0)], const [0, .86, 1]));
      case MotionFx.snow:
        final p = m * (.003 + .007 * z) * near;
        c.drawCircle(Offset((x + wave * .025) * s.width, (-.03 + phase * 1.06) * s.height), p,
            Paint()..color = Color.fromRGBO(255, 255, 255, .55 + .4 * z)..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(.3, p * .35)));
      case MotionFx.bubbles:
        final p = m * (.014 + .035 * z) * near;
        c.translate((x + wave * .03) * s.width, (1.08 - phase * 1.18) * s.height);
        c.drawCircle(Offset.zero, p, Paint()..shader = Gradient.radial(Offset.zero, p, [
          const Color(0x08FFFFFF), const Color(0x22CDE8FF), Color.lerp(const Color(0xB0FFD0EA), const Color(0xB0BDEBFF), hue)!, const Color(0x00FFFFFF),
        ], const [0, .7, .94, 1]));
        c.drawOval(Rect.fromCenter(center: Offset(-p * .35, -p * .42), width: p * .42, height: p * .24), Paint()..color = const Color(0xC8FFFFFF));
      case MotionFx.confetti:
        const colors = [Color(0xFFFF4F7E), Color(0xFFFFC93C), Color(0xFF3EC1D3), Color(0xFF9B5DE5), Color(0xFF6BCB77)];
        final p = m * (.009 + .009 * z) * near;
        c.translate((x + wave * .03) * s.width, (-.04 + phase * 1.08) * s.height);
        c.rotate(z * 6 + 2 * math.pi * t * turns);
        c.scale(1, math.cos(2 * math.pi * (t * turns * 2 + hue)).abs() * .85 + .15);
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: p * 1.7, height: p), Paint()..color = colors[i % colors.length]);
      case MotionFx.none:
    }
    c.restore();
  }
}

void _star(Canvas c, double r, double glow, Color color) {
  if (glow < .02) return;
  c.drawCircle(Offset.zero, r * .9, Paint()
    ..blendMode = BlendMode.plus
    ..shader = Gradient.radial(Offset.zero, r * .9, [color.withValues(alpha: .55 * glow), color.withValues(alpha: 0)]));
  final p = Path()..moveTo(0, -r);
  for (var i = 1; i <= 4; i++) {
    final a = -math.pi / 2 + i * math.pi / 2;
    p.quadraticBezierTo(0, 0, math.cos(a) * r, math.sin(a) * r);
  }
  c.drawPath(p, Paint()..color = color.withValues(alpha: glow));
}

void _heart(Canvas c, double r, Color color) {
  final p = Path()
    ..moveTo(0, r * .9)
    ..cubicTo(-r * 1.5, -r * .1, -r * .8, -r * 1.1, 0, -r * .35)
    ..cubicTo(r * .8, -r * 1.1, r * 1.5, -r * .1, 0, r * .9);
  c.drawPath(p, Paint()..color = color);
  c.drawOval(Rect.fromCenter(center: Offset(-r * .45, -r * .32), width: r * .32, height: r * .2), Paint()..color = Color.fromRGBO(255, 255, 255, .55 * color.a));
}
