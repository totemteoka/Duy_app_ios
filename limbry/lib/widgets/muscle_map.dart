import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/muscles.dart';
import '../models/pose.dart';

const muscleMain = Color(0xFFFFC72E), muscleHelp = Color(0xFFFFEDB0), muscleStretch = Color(0xFF7CC4EA), muscleStretchHelp = Color(0xFFD3ECF8);
const _ink = Color(0xFF2A1420), _body = Color(0xFFEBD9C3);

(Color, Color) muscleColors(bool stretch) => stretch ? (muscleStretch, muscleStretchHelp) : (muscleMain, muscleHelp);

typedef Blob = (Offset, Offset, double);

void _blob(Canvas c, Blob b, Color color, {double line = .014}) {
  Paint p(double w, Color x) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = w
    ..color = x;
  // Hai đầu trùng nhau thì nới một chút để vẫn vẽ ra chấm tròn.
  final to = (b.$2 - b.$1).distance < .002 ? b.$2 + const Offset(.002, 0) : b.$2;
  c.drawLine(b.$1, to, p(b.$3 + line * 2, _ink));
  c.drawLine(b.$1, to, p(b.$3, color));
}

void _heartShape(Canvas c, Offset o, double r, Color color, {double flip = 1}) {
  Offset at(double x, double y) => o + Offset(x * r, y * r * flip);
  final p = Path()..moveTo(at(0, -.9).dx, at(0, -.9).dy);
  void curve(Offset a, Offset b, Offset d) => p.cubicTo(a.dx, a.dy, b.dx, b.dy, d.dx, d.dy);
  curve(at(-1.5, .2), at(-.8, 1.2), at(0, .5));
  curve(at(.8, 1.2), at(1.5, .2), at(0, -.9));
  p.close();
  c.drawPath(p, Paint()..color = color);
  c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .28
        ..strokeJoin = StrokeJoin.round
        ..color = _ink);
}

/// Sáng các nhóm cơ ngay trên nhân vật đang chuyển động. Đốt nào quay thì cơ quay theo đốt đó.
void paintMuscles(Canvas c, Joints j, MuscleWork w, {required bool front, double time = 0}) {
  final (main, help) = muscleColors(w.stretch);
  for (final m in w.help) {
    _paintOne(c, j, m, help, front, time, w.far);
  }
  for (final m in w.main) {
    _paintOne(c, j, m, Color.lerp(main, Colors.white, .22 + .22 * math.sin(time * 4))!, front, time, w.far);
  }
}

/// Đoạn cơ nằm dọc một chi, [side] lệch về mặt trước (dương) hay mặt sau (âm).
Blob _along(Offset a, Offset b, double from, double to, double side, double w) {
  final d = b - a, n = Offset(-d.dy, d.dx) / math.max(d.distance, .001) * side;
  return (Offset.lerp(a, b, from)! + n, Offset.lerp(a, b, to)! + n, w);
}

/// Các mảng của một cơ trên nhân vật. Rỗng nghĩa là góc nhìn này không thấy được cơ đó.
List<Blob> muscleBlobs(Joints j, Muscle m, bool front, {bool far = false}) {
  final f = Offset(j.up.dy, -j.up.dx);
  // Điểm trên thân: t từ hông lên cổ, s lệch về phía mặt.
  Offset body(double t, double s) => Offset.lerp(j.hip, j.neck, t)! - f * (j.bend * 4 * t * (1 - t)) + f * s;
  final hipL = far ? j.hipF : j.hipN, kneeL = far ? j.kneeF : j.kneeN, footL = far ? j.footF : j.footN;
  if (front) {
    List<Blob> two(Blob Function(bool near, double s) make) => [make(true, 1), make(false, -1)];
    Offset hip(bool n) => n ? j.hipN : j.hipF;
    Offset knee(bool n) => n ? j.kneeN : j.kneeF;
    Offset shoulder(bool n) => n ? j.shoulderN : j.shoulderF;
    Offset elbow(bool n) => n ? j.elbowN : j.elbowF;
    return switch (m) {
      Muscle.neck => [(body(1.02, 0), body(1.1, 0), .05)],
      Muscle.shoulders => two((n, s) => _along(shoulder(n), elbow(n), 0, .22, 0, .075)),
      Muscle.chest => two((n, s) => (body(.78, .05 * s), body(.8, .11 * s), .085)),
      Muscle.biceps || Muscle.triceps => two((n, s) => _along(shoulder(n), elbow(n), .5, .82, 0, .05)),
      Muscle.grip => two((n, s) => _along(elbow(n), n ? j.handN : j.handF, .25, .7, 0, .045)),
      Muscle.upperBack => two((n, s) => (body(.72, .15 * s), body(.58, .13 * s), .035)),
      Muscle.belly => [(body(.28, 0), body(.56, 0), .09)],
      Muscle.sides => two((n, s) => (body(.28, .115 * s), body(.5, .12 * s), .035)),
      Muscle.deepCore => [(body(.2, -.08), body(.2, .08), .05)],
      Muscle.pelvicFloor => [(body(-.05, 0), body(-.05, 0), .06)],
      Muscle.hipFront => two((n, s) => _along(hip(n), knee(n), -.02, .12, 0, .05)),
      Muscle.hipSide => two((n, s) => (hip(n) + Offset(.055 * s, .05), hip(n) + Offset(.06 * s, -.02), .045)),
      Muscle.innerThigh => two((n, s) => _along(hip(n), knee(n), .3, .7, -.035 * s, .04)),
      Muscle.quads => two((n, s) => _along(hip(n), knee(n), .3, .78, .012 * s, .075)),
      Muscle.calves => two((n, s) => _along(knee(n), n ? j.footN : j.footF, .2, .48, .015 * s, .06)),
      Muscle.shins => two((n, s) => _along(knee(n), n ? j.footN : j.footF, .2, .72, .012 * s, .05)),
      Muscle.lowerBack || Muscle.glutes || Muscle.hamstrings || Muscle.heart => const [],
    };
  }
  return switch (m) {
    Muscle.neck => [(Offset.lerp(j.neck, j.head, .1)!, Offset.lerp(j.neck, j.head, .4)!, .05)],
    Muscle.shoulders => [_along(j.shoulderN, j.elbowN, 0, .22, 0, .085)],
    Muscle.chest => [(body(.72, .06), body(.82, .055), .07)],
    Muscle.biceps => [_along(j.shoulderN, j.elbowN, .45, .8, .015, .045)],
    Muscle.triceps => [_along(j.shoulderN, j.elbowN, .42, .82, -.018, .045)],
    Muscle.grip => [_along(j.elbowN, j.handN, .2, .65, 0, .045)],
    Muscle.upperBack => [(body(.62, -.06), body(.86, -.055), .055)],
    Muscle.lowerBack => [(body(.16, -.055), body(.46, -.06), .05)],
    Muscle.belly => [(body(.24, .06), body(.56, .065), .045)],
    Muscle.sides => [(body(.28, 0), body(.5, .015), .06)],
    Muscle.deepCore => [(body(.2, -.03), body(.18, .035), .05)],
    Muscle.pelvicFloor => [(body(-.06, 0), body(-.06, .02), .055)],
    Muscle.hipFront => [(body(.06, .06), _along(hipL, kneeL, .16, .16, .05, 0).$1, .045)],
    Muscle.hipSide => [(body(.1, -.005), body(-.02, 0), .06)],
    Muscle.glutes => [(body(.04, -.06), body(-.06, -.055), .085)],
    Muscle.innerThigh => [_along(hipL, kneeL, .3, .65, 0, .045)],
    Muscle.quads => [_along(hipL, kneeL, .25, .8, .035, .055)],
    Muscle.hamstrings => [_along(hipL, kneeL, .3, .82, -.04, .05)],
    Muscle.calves => [_along(kneeL, footL, .18, .5, -.025, .055)],
    Muscle.shins => [_along(kneeL, footL, .2, .7, .028, .04)],
    Muscle.heart => const [],
  };
}

void _paintOne(Canvas c, Joints j, Muscle m, Color color, bool front, double time, bool far) {
  if (m == Muscle.heart) {
    final f = Offset(j.up.dy, -j.up.dx), beat = 1 + .12 * math.max(0, math.sin(time * 7));
    final at = Offset.lerp(j.hip, j.neck, .76)! + (front ? const Offset(.035, 0) : f * .015);
    c.save();
    c.translate(at.dx, at.dy);
    // Tim đứng thẳng theo thân dù người đang nằm.
    c.rotate(-math.atan2(j.up.dx, j.up.dy));
    _heartShape(c, Offset.zero, .042 * beat, color);
    c.restore();
    return;
  }
  for (final b in muscleBlobs(j, m, front, far: far)) {
    _blob(c, b, color);
  }
}

// ---- Bản đồ cơ thể trước và sau. Hệ tọa độ: x = 0 ở giữa người, y từ đỉnh đầu xuống, cao 1,75.

const _front = <Muscle, List<Blob>>{
  Muscle.neck: [(Offset(.022, .25), Offset(.026, .29), .034)],
  Muscle.chest: [(Offset(.06, .42), Offset(.115, .405), .1)],
  Muscle.shoulders: [(Offset(.205, .355), Offset(.225, .41), .085)],
  Muscle.biceps: [(Offset(.238, .49), Offset(.255, .58), .056)],
  Muscle.grip: [(Offset(.278, .69), Offset(.3, .8), .052)],
  Muscle.sides: [(Offset(.12, .55), Offset(.118, .7), .042)],
  Muscle.belly: [(Offset(.034, .54), Offset(.034, .68), .056)],
  Muscle.deepCore: [(Offset(0, .765), Offset(.085, .765), .044)],
  Muscle.hipFront: [(Offset(.1, .83), Offset(.085, .88), .046)],
  Muscle.pelvicFloor: [(Offset(0, .885), Offset(.012, .885), .05)],
  Muscle.innerThigh: [(Offset(.045, .97), Offset(.062, 1.12), .042)],
  Muscle.quads: [(Offset(.115, .97), Offset(.122, 1.19), .076)],
  Muscle.shins: [(Offset(.118, 1.34), Offset(.112, 1.52), .046)],
};
const _back = <Muscle, List<Blob>>{
  Muscle.shoulders: [(Offset(.205, .355), Offset(.225, .41), .085)],
  Muscle.upperBack: [(Offset(.05, .37), Offset(.115, .5), .1)],
  Muscle.triceps: [(Offset(.238, .49), Offset(.255, .59), .058)],
  Muscle.lowerBack: [(Offset(.034, .6), Offset(.034, .75), .052)],
  Muscle.hipSide: [(Offset(.142, .77), Offset(.156, .83), .042)],
  Muscle.glutes: [(Offset(.075, .86), Offset(.082, .9), .12)],
  Muscle.hamstrings: [(Offset(.098, 1.03), Offset(.108, 1.2), .076)],
  Muscle.calves: [(Offset(.115, 1.34), Offset(.113, 1.45), .076)],
};

/// Bốn bậc sáng, để nhìn là phân biệt được.
Color litColor(double v) => v >= 1 ? const Color(0xFFFFC72E) : v >= .5 ? const Color(0xFFFFDC80) : v > 0 ? const Color(0xFFF3E3BE) : const Color(0xFF9A8F86);
String litName(double v) => v >= 1 ? 'Lit' : v >= .5 ? 'Half lit' : v > 0 ? 'Dim' : 'Dark';

/// Bản đồ hai mặt cơ thể. Cơ nào không nhắc tới thì để màu giấy.
class BodyMap extends StatelessWidget {
  const BodyMap({super.key, this.main = const [], this.help = const [], this.stretch = false, this.onTap, this.label, this.levels});
  final List<Muscle> main, help;
  final bool stretch;
  final ValueChanged<Muscle>? onTap;
  final String? label;

  /// Có thì tô theo độ sáng 0-1 của từng cơ thay cho [main] và [help].
  final Map<Muscle, double>? levels;

  /// Cơ gần điểm chạm nhất, null là chạm ra ngoài người.
  static Muscle? hit(Offset p, Size size) {
    final (k, left, right) = _place(size);
    final back = p.dx > size.width / 2;
    final q = Offset((p.dx - (back ? right : left)) / k, (p.dy - size.height * .02) / k);
    if (!back && (q - const Offset(.045, .43)).distance < .035) return Muscle.heart;
    Muscle? best;
    var near = .05;
    (back ? _back : _front).forEach((m, l) {
      for (final (a, b, w) in l) {
        final x = Offset(q.dx.abs(), q.dy), d = b - a;
        final t = (((x - a).dx * d.dx + (x - a).dy * d.dy) / math.max(d.distanceSquared, 1e-6)).clamp(0.0, 1.0);
        final dist = (x - (a + d * t)).distance - w / 2;
        if (dist < near) {
          near = dist;
          best = m;
        }
      }
    });
    return best;
  }

  static (double, double, double) _place(Size s) => (math.min(s.height * .96 / 1.75, s.width / 1.62), s.width * .25, s.width * .75);

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: label ?? 'Body map, front and back',
        child: LayoutBuilder(
          builder: (_, box) => GestureDetector(
            onTapUp: onTap == null
                ? null
                : (d) {
                    final m = hit(d.localPosition, box.biggest);
                    if (m != null) onTap!(m);
                  },
            child: CustomPaint(size: Size.infinite, painter: _MapPainter(main, help, stretch, levels)),
          ),
        ),
      );
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.main, this.help, this.stretch, this.levels);
  final Map<Muscle, double>? levels;
  final List<Muscle> main, help;
  final bool stretch;

  @override
  void paint(Canvas c, Size size) {
    final (k, left, right) = BodyMap._place(size);
    for (final (x, map, front) in [(left, _front, true), (right, _back, false)]) {
      c.save();
      c.translate(x, size.height * .02);
      c.scale(k);
      _silhouette(c, front);
      map.forEach((m, l) {
        for (final (a, b, w) in l) {
          _blob(c, (a, b, w), _color(m), line: .007);
          _blob(c, (Offset(-a.dx, a.dy), Offset(-b.dx, b.dy), w), _color(m), line: .007);
        }
      });
      if (front) _heartShape(c, const Offset(.045, .43), .03, _color(Muscle.heart), flip: -1);
      c.restore();
    }
  }

  Color _color(Muscle m) {
    if (levels case final l?) return litColor(l[m] ?? 0);
    final (a, b) = muscleColors(stretch);
    return main.contains(m) ? a : help.contains(m) ? b : const Color(0xFFDDC3A6);
  }

  void _silhouette(Canvas c, bool front) {
    // Vẽ hai lượt: lượt đầu to hơn làm viền, lượt sau là màu thân, nên các chi liền một khối.
    for (final (grow, color) in [(.024, _ink), (0.0, _body)]) {
      final fill = Paint()..color = color;
      void limb(List<Offset> p, double w) {
        for (final s in [1.0, -1.0]) {
          c.drawPath(
              Path()..addPolygon([for (final q in p) Offset(q.dx * s, q.dy)], false),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = w + grow
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round
                ..color = color);
        }
      }

      limb(const [Offset(0, .2), Offset(0, .32)], .1);
      limb(const [Offset(.205, .37), Offset(.262, .64), Offset(.31, .86)], .088);
      limb(const [Offset(.312, .88), Offset(.32, .91)], .075);
      limb(const [Offset(.085, .92), Offset(.112, 1.24)], .15);
      limb(const [Offset(.112, 1.24), Offset(.112, 1.42)], .11);
      limb(const [Offset(.112, 1.4), Offset(.11, 1.64)], .08);
      limb([const Offset(.11, 1.67), Offset(front ? .145 : .13, 1.69)], .07);
      final t = Path()
        ..moveTo(-.2, .33)
        ..quadraticBezierTo(0, .27, .2, .33)
        ..quadraticBezierTo(.2, .5, .15, .66)
        ..quadraticBezierTo(.15, .74, .172, .86)
        ..quadraticBezierTo(.1, .97, 0, .93)
        ..quadraticBezierTo(-.1, .97, -.172, .86)
        ..quadraticBezierTo(-.15, .74, -.15, .66)
        ..quadraticBezierTo(-.2, .5, -.2, .33)
        ..close();
      c.drawPath(t, fill);
      if (grow > 0) {
        c.drawPath(
            t,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = grow
              ..color = color);
      }
      c.drawOval(Rect.fromCenter(center: const Offset(0, .125), width: .185 + grow, height: .23 + grow), fill);
    }
    if (front) {
      final p = Paint()..color = _ink;
      c.drawCircle(const Offset(.035, .125), .011, p);
      c.drawCircle(const Offset(-.035, .125), .011, p);
      c.drawArc(Rect.fromCenter(center: const Offset(0, .165), width: .06, height: .035), .3, 2.5, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .01
            ..strokeCap = StrokeCap.round
            ..color = _ink);
    }
  }

  @override
  bool shouldRepaint(_MapPainter o) => o.main != main || o.help != help || o.stretch != stretch || o.levels != levels;
}
