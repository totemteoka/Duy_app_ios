import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../models/muscles.dart';
import '../models/pose.dart';
import '../theme.dart';
import 'muscle_map.dart';

/// Ngoại hình nhân vật. [build] từ 0 (gầy) tới 1 (nở nang), dùng cho minigame.
class Look {
  const Look({this.skin = 1, this.hair = 0, this.hairColor = 0, this.shirt = 0, this.build = .35});
  final int skin, hair, hairColor, shirt;
  final double build;

  static const skins = [Color(0xFFFFD0A6), Color(0xFFF0A873), Color(0xFFD08350), Color(0xFF9C5A38), Color(0xFF6B3D29)];
  static const hairColors = [Color(0xFF3A2430), Color(0xFF7A4326), Color(0xFFE0A03C), Color(0xFFC4502A), Color(0xFF8D8F98)];
  static const shirts = [
    Color(0xFF2C9A92), Color(0xFFFFC23A), Color(0xFFE9633A), Color(0xFF6A62C4), Color(0xFFFDF3E0), Color(0xFFDE5F86),
  ];
  static const hairNames = ['Short', 'Bun', 'Long', 'Curly', 'Buzz'];

  Look copyWith({int? skin, int? hair, int? hairColor, int? shirt, double? build}) => Look(
      skin: skin ?? this.skin, hair: hair ?? this.hair, hairColor: hairColor ?? this.hairColor,
      shirt: shirt ?? this.shirt, build: build ?? this.build);

  List<int> toJson() => [skin, hair, hairColor, shirt];
  static Look fromJson(Object? j) {
    if (j is! List || j.length != 4) return const Look();
    int at(int i, int n) => (j[i] as num).toInt().clamp(0, n - 1);
    return Look(
        skin: at(0, skins.length), hair: at(1, hairNames.length), hairColor: at(2, hairColors.length), shirt: at(3, shirts.length));
  }
}

/// Nhân vật tập động tác, tự lặp lại. [mark] khoanh đỏ chỗ sai, [guide] nối các khớp bằng nét xanh.
class FigureView extends StatefulWidget {
  const FigureView(this.move,
      {super.key, this.look = const Look(), this.mark, this.guide = const [], this.playing = true, this.speed = 1, this.label, this.mood, this.scene, this.still = false, this.ring = false, this.work});
  final Move move;

  /// Có thì cơ đang làm việc sáng lên trên người.
  final MuscleWork? work;
  final Look look;
  final Spot? mark;
  final List<Spot> guide;
  final bool playing;
  final double speed;
  final String? label;

  /// -1 gượng, 0 bình thường, 1 vui. Để trống thì tự chọn theo [mark].
  final int? mood;

  /// Đứng yên ở tư thế chính, dùng cho hình nhỏ.
  final bool still;

  /// Vòng vàng dưới chân nhân vật đang chơi.
  final bool ring;

  /// Cảnh nền trong assets/images. Để trống thì nền trong suốt.
  final String? scene;

  @override
  State<FigureView> createState() => _FigureViewState();
}

class _FigureViewState extends State<FigureView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  Duration _last = Duration.zero;

  void _tick(Duration now) {
    _time.value += (now - _last).inMicroseconds / 1e6 * widget.speed;
    _last = now;
  }

  void _sync() {
    // Người bật "giảm chuyển động" thì thấy tư thế chính, đứng yên.
    final run = widget.playing && !widget.still && !MediaQuery.disableAnimationsOf(context);
    if (run && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
    if ((widget.still || (!run && MediaQuery.disableAnimationsOf(context))) && widget.move.poses.length > 1) {
      _time.value = widget.move.beat;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(FigureView old) {
    super.didUpdateWidget(old);
    if (old.move != widget.move) _time.value = 0;
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: widget.label ?? 'Exercise animation',
        child: Container(
          decoration: widget.scene == null
              ? null
              : BoxDecoration(image: DecorationImage(image: AssetImage('assets/images/${widget.scene}.webp'), fit: BoxFit.cover, alignment: Alignment.bottomCenter)),
          child: RepaintBoundary(child: CustomPaint(
            size: Size.infinite,
            painter: FigurePainter(widget.move, _time, look: widget.look, mark: widget.mark, guide: widget.guide, mood: widget.mood ?? (widget.mark == null ? 0 : -1), ring: widget.ring, work: widget.work),
          )),
        ),
      );
}

class FigurePainter extends CustomPainter {
  FigurePainter(this.move, this.time, {this.look = const Look(), this.mark, this.guide = const [], this.mood = 0, this.ring = false, this.work}) : super(repaint: time);
  final int mood;
  final bool ring;
  final MuscleWork? work;
  final Move move;
  final ValueNotifier<double> time;
  final Look look;
  final Spot? mark;
  final List<Spot> guide;

  static final _bounds = Expando<Rect>();

  /// Khung bao của cả chuyển động, tính một lần để hình không giật khi nhân vật di chuyển.
  static Rect boundsOf(Move m) => _bounds[m] ??= () {
        Rect? r;
        for (var i = 0; i <= 24; i++) {
          final j = m.at(m.seconds * i / 24);
          for (final p in [j.hip, j.neck, j.spine + Offset(0, j.bend.abs() * .4), j.handN, j.handF, j.kneeN, j.kneeF, j.elbowN, j.elbowF]) {
            final b = Rect.fromCircle(center: p, radius: .11);
            r = r?.expandToInclude(b) ?? b;
          }
          for (final f in [j.footN, j.footF]) {
            r = r!.expandToInclude(Rect.fromCircle(center: f, radius: m.front ? .12 : .18));
          }
          r = r!.expandToInclude(Rect.fromCircle(center: j.head, radius: .23));
        }
        var b = Rect.fromLTRB(r!.left, -.08, r.right, r.bottom);
        if (m.prop == Prop.wall) b = b.expandToInclude(Rect.fromLTRB(b.left - .05, 0, b.left, 1.4));
        if (m.prop == Prop.counter) b = b.expandToInclude(const Rect.fromLTRB(0, 0, .75, .9));
        if (m.prop == Prop.desk) b = b.expandToInclude(const Rect.fromLTRB(0, 0, .95, 1.2));
        return b;
      }();

  @override
  void paint(Canvas canvas, Size size) {
    final b = boundsOf(move);
    final k = math.min(size.width / math.max(b.width, 1.0), size.height / math.max(b.height, 1.0)) * .92;
    canvas.save();
    // Sàn luôn nằm ở cùng một chỗ gần đáy khung để khớp với cảnh nền.
    canvas.translate(size.width / 2 - b.center.dx * k, size.height * .97 + b.top * k);
    canvas.scale(k, -k);
    final j = move.at(time.value);
    // Nằm, chống tay thì vòng nằm giữa người và rộng ra.
    if (ring) {
      final low = move.prop == Prop.mat;
      paintRing(canvas, low ? (b.left + b.right) / 2 : (j.footN.dx + j.footF.dx) / 2, low ? b.width * .92 : .92);
    }
    paintProp(canvas, move.prop, j, b);
    paintFigure(canvas, j, look, front: move.front, mood: mood, time: time.value);
    if (work case final MuscleWork w) paintMuscles(canvas, j, w, front: move.front, time: time.value);
    paintHeld(canvas, move.prop, j);
    if (guide.length > 1) _guide(canvas, j);
    if (mark != null) _mark(canvas, j.at(mark!));
    canvas.restore();
  }

  void _guide(Canvas c, Joints j) {
    final p = Paint()
      ..color = AppColors.right
      ..strokeWidth = .022
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < guide.length; i++) {
      final a = j.at(guide[i - 1]), d = j.at(guide[i]) - a;
      final n = math.max(1, (d.distance / .07).floor());
      for (var s = 0; s < n; s++) {
        c.drawLine(a + d * (s / n), a + d * ((s + .5) / n), p);
      }
    }
  }

  void _mark(Canvas c, Offset p) {
    final pulse = .5 + .5 * math.sin(time.value * 5);
    c.drawCircle(p, .13 + .03 * pulse, Paint()..color = AppColors.wrong.withValues(alpha: .22));
    c.drawCircle(
        p,
        .13,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .024
          ..color = AppColors.wrong);
  }

  @override
  bool shouldRepaint(FigurePainter o) => o.move != move || o.look != look || o.mark != mark || o.guide != guide || o.mood != mood || o.work != work;
}

const _ink = Color(0xFF2A1420);

/// Nắng chiều chiếu từ phía trên bên trái. Trục y hướng lên.
const _sun = Offset(-.55, .83);

Color _dim(Color c, double by) => Color.lerp(c, const Color(0xFF4A2350), by)!;

/// Tay chân phía xa: nhân tối ấm, không ngả xám.
Color _far(Color c, double by) {
  final k = math.min(1.0, by * 2.2);
  return Color.from(alpha: c.a, red: c.r * (1 - .3 * k), green: c.g * (1 - .5 * k), blue: c.b * (1 - .42 * k));
}

Color _lit(Color c, double by) => Color.lerp(c, const Color(0xFFFFF1B8), by)!;

/// Tô một mảng kiểu hoạt hình: viền sáng phía nắng, mảng tối gọn ở phía khuất.
void _cel(Canvas c, Path p, Color base, {double shade = .03, double rim = .012, Offset sun = _sun, double dark = .34}) {
  c.save();
  c.clipPath(p);
  c.drawPath(p, Paint()..color = _lit(base, .55));
  c.drawPath(p.shift(sun * -rim), Paint()..color = base);
  c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(p.getBounds().inflate(.2))
        ..addPath(p, sun * shade),
      Paint()..color = _dim(base, dark));
  c.restore();
}

void _outline(Canvas c, Path p, [double w = .024]) => c.drawPath(
    p,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..color = _ink);

void _line(Canvas c, List<Offset> p, double w, Color color) {
  final path = Path()..moveTo(p[0].dx, p[0].dy);
  if (p.length == 3) {
    path.quadraticBezierTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy);
  } else {
    path.lineTo(p[1].dx, p[1].dy);
  }
  c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = color);
}

/// Một đốt chi có bắp: [left] và [right] là độ nở hai bên, [at] là chỗ nở nhất.
Path _limb(Offset a, Offset b, double ra, double rb, {double left = 0, double right = 0, double at = .35}) {
  var d = b - a;
  final len = d.distance;
  if (len < .002) return Path()..addOval(Rect.fromCircle(center: a, radius: math.max(ra, rb)));
  d = d / len;
  final n = Offset(-d.dy, d.dx), m = a + d * (len * at);
  final r = ui.lerpDouble(ra, rb, at)!;
  Offset ctl(double side, double grow) => m + n * (side * (r + grow * 2));
  final p1 = b + n * rb, p2 = b - n * rb, p3 = a - n * ra, p0 = a + n * ra;
  final l = ctl(1, left), q = ctl(-1, right);
  return Path()
    ..moveTo(p0.dx, p0.dy)
    ..quadraticBezierTo(l.dx, l.dy, p1.dx, p1.dy)
    ..arcToPoint(p2, radius: Radius.circular(rb), clockwise: false)
    ..quadraticBezierTo(q.dx, q.dy, p3.dx, p3.dy)
    ..arcToPoint(p0, radius: Radius.circular(ra), clockwise: false)
    ..close();
}

/// Ống tay, ống quần: rộng dần và cắt ngang ở gấu.
Path _sleeve(Offset a, Offset b, double ra, double rb) {
  var d = b - a;
  final len = math.max(d.distance, .001);
  d = d / len;
  final n = Offset(-d.dy, d.dx);
  final p0 = a + n * ra, p1 = b + n * rb, p2 = b - n * rb, p3 = a - n * ra, hem = b + d * .018;
  return Path()
    ..moveTo(p0.dx, p0.dy)
    ..lineTo(p1.dx, p1.dy)
    ..quadraticBezierTo(hem.dx, hem.dy, p2.dx, p2.dy)
    ..lineTo(p3.dx, p3.dy)
    ..arcToPoint(p0, radius: Radius.circular(ra), clockwise: false)
    ..close();
}

/// Đường khép kín qua các điểm, bo mềm.
Path _smooth(List<Offset> p) {
  final path = Path();
  final n = p.length;
  Offset mid(int i) => (p[i % n] + p[(i + 1) % n]) / 2;
  path.moveTo(mid(0).dx, mid(0).dy);
  for (var i = 1; i <= n; i++) {
    final q = p[i % n], m = mid(i);
    path.quadraticBezierTo(q.dx, q.dy, m.dx, m.dy);
  }
  return path..close();
}

/// Lọn tóc: đi từ ngọn này sang ngọn kia, giữa hai ngọn lõm vào.
Path _tufts(List<Offset> tips, List<Offset> inner, {double dip = .84}) {
  final p = Path()..moveTo(tips[0].dx, tips[0].dy);
  for (var i = 1; i < tips.length; i++) {
    final a = tips[i - 1], b = tips[i];
    final v = Offset.lerp(a, b, .62)! * dip;
    p.quadraticBezierTo(Offset.lerp(a, v, .5)!.dx * 1.05, Offset.lerp(a, v, .5)!.dy * 1.05, v.dx, v.dy);
    p.quadraticBezierTo(Offset.lerp(v, b, .5)!.dx * 1.08, Offset.lerp(v, b, .5)!.dy * 1.08, b.dx, b.dy);
  }
  for (final q in inner) {
    p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

/// Đầu vẽ trong hệ riêng (bán kính đầu bằng 1, mặt về +x, đỉnh đầu về +y).
void _head(Canvas c, Joints j, Look look, bool front, int mood, double time) {
  const r = .122;
  final up = (j.head - j.neck) / (j.head - j.neck).distance, face = Offset(up.dy, -up.dx);
  c.save();
  c.transform(Float64List.fromList([
    face.dx * r, face.dy * r, 0, 0, up.dx * r, up.dy * r, 0, 0, 0, 0, 1, 0, j.head.dx, j.head.dy, 0, 1, //
  ]));
  final sun = Offset(_sun.dx * face.dx + _sun.dy * face.dy, _sun.dx * up.dx + _sun.dy * up.dy);
  final skin = Look.skins[look.skin], hair = Look.hairColors[look.hairColor];
  void cel(Path p, Color col, {double shade = .22, double dark = .34}) => _cel(c, p, col, shade: shade, rim: .07, sun: sun, dark: dark);
  void ink(Path p) => _outline(c, p, .19);

  // Phần tóc nằm sau gáy
  final back = switch (look.hair) {
    1 => _tufts(const [Offset(-.55, 1.2), Offset(-.95, 1.75), Offset(-1.45, 1.8), Offset(-1.85, 1.45), Offset(-1.75, .95), Offset(-1.3, .75)], const [Offset(-.6, .8)], dip: .92),
    2 => front
        // Hai lọn hai bên, chừa cổ ở giữa để không trông như râu.
        ? (Path()
          ..addPath(_smooth(const [Offset(-.9, .7), Offset(-1.3, .2), Offset(-1.36, -.7), Offset(-1.18, -1.6), Offset(-.8, -1.85), Offset(-.62, -1.3), Offset(-.66, -.5)]), Offset.zero)
          ..addPath(_smooth(const [Offset(.9, .7), Offset(1.3, .2), Offset(1.36, -.7), Offset(1.18, -1.6), Offset(.8, -1.85), Offset(.62, -1.3), Offset(.66, -.5)]), Offset.zero))
        : _tufts(const [Offset(-.2, 1.0), Offset(-1.2, .5), Offset(-1.5, -.4), Offset(-1.6, -1.3), Offset(-1.25, -1.95), Offset(-.7, -1.6), Offset(-.35, -1.2)], const [Offset(-.1, 0)], dip: .95),
    _ => null,
  };
  if (back != null) {
    final p = front && look.hair == 1 ? back.shift(const Offset(1.25, .35)) : back;
    ink(p);
    cel(p, hair, dark: .45);
  }

  if (front) {
    final ears = Path()
      ..addOval(Rect.fromCenter(center: const Offset(-.86, -.05), width: .34, height: .5))
      ..addOval(Rect.fromCenter(center: const Offset(.86, -.05), width: .34, height: .5));
    final f = _smooth(const [
      Offset(0, 1.15), Offset(-.75, 1.05), Offset(-.95, .35), Offset(-.9, -.35), Offset(-.55, -.85), Offset(0, -1.12),
      Offset(.55, -.85), Offset(.9, -.35), Offset(.95, .35), Offset(.75, 1.05), //
    ]);
    ink(ears);
    ink(f);
    cel(ears, skin);
    cel(f, skin);
    for (final s in [-1.0, 1.0]) {
      _eye(c, Offset(s * .36, .02), 1, mood, time);
      _line(c, [Offset(s * .54, .4 + (mood < 0 ? -.04 : .02)), Offset(s * .36, mood < 0 ? .4 : .5), Offset(s * .18, mood < 0 ? .28 : .42)], .09, _dim(hair, .3));
      c.drawOval(Rect.fromCenter(center: Offset(s * .54, -.3), width: .3, height: .17), Paint()..color = const Color(0x55E8553F));
    }
    _line(c, const [Offset(.05, -.14), Offset(.1, -.24), Offset(-.03, -.25)], .06, _dim(skin, .5));
    _mouth(c, const Offset(0, -.52), .26, mood);
  } else {
    final f = Path()
      ..moveTo(-.7, -.25)
      ..cubicTo(-1.1, .55, -.5, 1.08, .12, 1.04)
      ..cubicTo(.6, 1.0, .88, .74, .85, .36)
      ..quadraticBezierTo(.78, .2, .85, .1)
      ..quadraticBezierTo(.96, -.04, 1.07, -.13)
      ..quadraticBezierTo(1.05, -.24, .88, -.25)
      ..quadraticBezierTo(.96, -.33, .87, -.41)
      ..quadraticBezierTo(.92, -.49, .82, -.55)
      ..quadraticBezierTo(.88, -.76, .66, -.88)
      ..quadraticBezierTo(.4, -.93, .12, -.7)
      ..quadraticBezierTo(-.15, -.5, -.25, -.4)
      ..close();
    ink(f);
    cel(f, skin);
    final ear = Path()..addOval(Rect.fromCenter(center: const Offset(-.12, -.04), width: .36, height: .52));
    _eye(c, const Offset(.54, .08), .72, mood, time);
    _line(c, [Offset(.36, mood < 0 ? .46 : .44), Offset(.56, mood < 0 ? .5 : .56), Offset(.76, mood < 0 ? .3 : .42)], .09, _dim(hair, .3));
    c.drawOval(Rect.fromCenter(center: const Offset(.42, -.26), width: .32, height: .18), Paint()..color = const Color(0x55E8553F));
    _mouth(c, const Offset(.74, -.45), .14, mood);
    _outline(c, ear, .1);
    cel(ear, skin, shade: .1);
    _line(c, const [Offset(-.2, .08), Offset(-.05, .1), Offset(-.08, -.12)], .05, _dim(skin, .5));
  }

  final cap = switch ((look.hair, front)) {
    (3, false) => _puffs(const [Offset(.72, .62), Offset(.55, 1.02), Offset(.12, 1.25), Offset(-.38, 1.2), Offset(-.8, .92), Offset(-1.05, .48), Offset(-1.02, .0), Offset(-.78, -.38), Offset(-.45, .1), Offset(-.4, .6), Offset(.1, .75)], .36),
    (3, true) => _puffs(const [Offset(-1.02, -.05), Offset(-1.08, .42), Offset(-.85, .88), Offset(-.42, 1.18), Offset(.05, 1.28), Offset(.5, 1.15), Offset(.9, .85), Offset(1.08, .4), Offset(1.02, -.05), Offset(.6, .72), Offset(.15, .82), Offset(-.35, .78)], .34),
    (4, false) => _smooth(const [Offset(.78, .62), Offset(.62, 1.05), Offset(.05, 1.22), Offset(-.65, 1.02), Offset(-1.02, .45), Offset(-.88, -.25), Offset(-.5, -.38), Offset(-.3, .22), Offset(.05, .3), Offset(.3, .62)]),
    (4, true) => _smooth(const [Offset(-.98, .1), Offset(-.98, .75), Offset(-.5, 1.25), Offset(.5, 1.25), Offset(.98, .75), Offset(.98, .1), Offset(.72, .55), Offset(0, .72), Offset(-.72, .55)]),
    (1 || 2, false) => _tufts(const [Offset(.98, .28), Offset(.98, .88), Offset(.5, 1.3), Offset(-.15, 1.36), Offset(-.78, 1.08), Offset(-1.12, .5), Offset(-1.0, -.15), Offset(-.6, -.42)],
        const [Offset(-.36, -.1), Offset(-.3, .32), Offset(-.02, -.28), Offset(.1, .42), Offset(.42, .66), Offset(.72, .5)], dip: .97),
    (1 || 2, true) => _tufts(const [Offset(-.98, -.35), Offset(-1.12, .4), Offset(-.8, 1.1), Offset(0, 1.4), Offset(.8, 1.1), Offset(1.12, .4), Offset(.98, -.35)],
        const [Offset(.78, .35), Offset(.45, .72), Offset(-.1, .78), Offset(-.3, .52), Offset(-.62, .5), Offset(-.8, .2)], dip: .97),
    (_, false) => _tufts(const [Offset(1.12, .42), Offset(1.12, .98), Offset(.78, 1.42), Offset(.2, 1.6), Offset(-.42, 1.55), Offset(-.98, 1.28), Offset(-1.32, .78), Offset(-1.38, .2), Offset(-1.12, -.3), Offset(-.72, -.62)],
        const [Offset(-.4, -.2), Offset(-.32, .3), Offset(-.02, -.12), Offset(.1, .4), Offset(.34, .22), Offset(.46, .6), Offset(.74, .34), Offset(.82, .62)]),
    (_, true) => _tufts(const [Offset(-1.02, -.2), Offset(-1.3, .3), Offset(-1.18, .85), Offset(-.8, 1.35), Offset(-.2, 1.55), Offset(.45, 1.52), Offset(1.0, 1.2), Offset(1.28, .7), Offset(1.2, .2), Offset(1.0, -.2)],
        const [Offset(.84, .32), Offset(.62, .28), Offset(.5, .66), Offset(.2, .34), Offset(.02, .7), Offset(-.3, .3), Offset(-.42, .66), Offset(-.72, .24), Offset(-.86, .3)]),
  };
  ink(cap);
  cel(cap, hair, shade: .26, dark: .45);
  // Vệt bóng trên tóc
  c.save();
  c.clipPath(cap);
  final shine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = .1
    ..color = _lit(hair, .38);
  c.drawArc(Rect.fromCircle(center: const Offset(0, .1), radius: 1.0), front ? 1.75 : 1.9, .55, false, shine);
  c.drawArc(Rect.fromCircle(center: const Offset(0, .1), radius: 1.0), front ? 2.42 : 2.58, .16, false, shine);
  c.restore();
  if (look.hair == 1) {
    final band = front ? const Offset(.42, 1.42) : const Offset(-.82, 1.12);
    c.drawCircle(band, .22, Paint()..color = _ink);
    c.drawCircle(band, .14, Paint()..color = const Color(0xFFE8553F));
  }
  if (mood < 0) {
    // Giọt mồ hôi khi tập sai
    final d = Offset(1.5, 1.0 - (time * .9 % 1) * .35);
    final drop = Path()
      ..moveTo(d.dx, d.dy + .36)
      ..quadraticBezierTo(d.dx + .3, d.dy - .1, d.dx, d.dy - .16)
      ..quadraticBezierTo(d.dx - .3, d.dy - .1, d.dx, d.dy + .36);
    _outline(c, drop, .1);
    c.drawPath(drop, Paint()..color = const Color(0xFF9ADCF0));
  }
  c.restore();
}

Path _puffs(List<Offset> at, double r) {
  var p = Path();
  for (final (i, o) in at.indexed) {
    final q = Path()..addOval(Rect.fromCircle(center: o, radius: r * (i.isEven ? 1.06 : .94)));
    p = i == 0 ? q : Path.combine(PathOperation.union, p, q);
  }
  return p;
}

void _eye(Canvas c, Offset at, double w, int mood, double time) {
  final blink = time % 3.4 > 3.25;
  if (blink || mood > 1) {
    final s = mood > 1 ? .12 : -.08;
    _line(c, [at + Offset(-.18 * w, 0), at + Offset(0, s), at + Offset(.18 * w, 0)], .09, _ink);
    return;
  }
  final white = Rect.fromCenter(center: at, width: .36 * w, height: mood < 0 ? .3 : .42);
  c.drawOval(white, Paint()..color = Colors.white);
  c.save();
  c.clipPath(Path()..addOval(white));
  final iris = at + Offset(w < 1 ? .05 : 0, -.01);
  c.drawOval(Rect.fromCenter(center: iris, width: .25 * w, height: .38), Paint()..color = const Color(0xFF4A2A1C));
  c.drawOval(Rect.fromCenter(center: iris - const Offset(0, .1), width: .17 * w, height: .15), Paint()..color = const Color(0xFFA8623A));
  c.restore();
  c.drawCircle(iris + const Offset(-.03, .09), .05, Paint()..color = Colors.white);
  _line(c, [at + Offset(-.2 * w, .1), at + Offset(0, mood < 0 ? .2 : .3), at + Offset(.22 * w, .08)], .1, _ink);
}

void _mouth(Canvas c, Offset at, double w, int mood) {
  if (mood > 0) {
    final p = Path()
      ..moveTo(at.dx - w, at.dy + .05)
      ..quadraticBezierTo(at.dx, at.dy - .02, at.dx + w * .9, at.dy + .05)
      ..quadraticBezierTo(at.dx, at.dy - .34, at.dx - w, at.dy + .05);
    c.drawPath(p, Paint()..color = const Color(0xFF8C2A2A));
    _outline(c, p, .06);
  } else {
    _line(c, [at + Offset(-w * .8, mood < 0 ? -.06 : 0), at + Offset(0, mood < 0 ? .07 : -.08), at + Offset(w * .8, mood < 0 ? -.05 : .02)], .08, _ink);
  }
}

void paintFigure(Canvas c, Joints j, Look look, {bool front = false, int mood = 0, double time = 0}) {
  final skin = Look.skins[look.skin], shirt = Look.shirts[look.shirt];
  final trim = look.shirt == 4 ? const Color(0xFFE8553F) : const Color(0xFFFFF4DC);
  const shorts = Color(0xFF34476F), red = Color(0xFFD9442F), white = Color(0xFFFFF6E6);
  final m = look.build.clamp(0.0, 1.0);
  final arm = .034 + .02 * m, leg = .054 + .017 * m, chest = .094 + .034 * m;

  void shoe(Offset ankle, double toe, double by, double out) {
    if (front) {
      final p = _smooth([
        ankle + const Offset(-.05, .03), ankle + Offset(-.062 + out * .012, -.04), ankle + Offset(-.05 + out * .03, -.085),
        ankle + Offset(.05 + out * .03, -.085), ankle + Offset(.062 + out * .012, -.04), ankle + const Offset(.05, .03), //
      ]);
      final sole = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: ankle + Offset(out * .02, -.066), width: .118, height: .03), const Radius.circular(.015)));
      _outline(c, p);
      _outline(c, sole);
      _cel(c, p, _far(red, by));
      _cel(c, sole, _far(white, by), shade: .01, rim: .004);
      _line(c, [ankle + Offset(-.028 + out * .01, -.02), ankle + Offset(.028 + out * .01, -.02)], .012, _far(white, by));
      return;
    }
    // Hệ riêng của bàn chân: x về mũi, y lên mu bàn chân.
    c.save();
    c.translate(ankle.dx, ankle.dy);
    c.rotate(toe * math.pi / 180);
    // Khi gót quay ngược (quỳ, nằm sấp) đế giày vẫn phải ở phía ngoài.
    if (toe.abs() > 120) c.scale(1, -1);
    final body = Path()
      ..moveTo(-.055, .03)
      ..quadraticBezierTo(-.078, -.02, -.068, -.05)
      ..lineTo(.165, -.05)
      ..quadraticBezierTo(.182, -.012, .13, -.004)
      ..quadraticBezierTo(.07, .008, .045, .04)
      ..close();
    final sole = Path()..addRRect(RRect.fromLTRBR(-.076, -.07, .176, -.04, const Radius.circular(.015)));
    _outline(c, body);
    _outline(c, sole);
    _cel(c, body, _far(red, by), shade: .018);
    c.drawPath(
        Path()
          ..moveTo(.1, -.04)
          ..quadraticBezierTo(.11, -.008, .135, -.006)
          ..quadraticBezierTo(.18, -.014, .166, -.04)
          ..close(),
        Paint()..color = _far(white, by));
    _cel(c, sole, _far(white, by), shade: .01, rim: .004);
    for (final x in [.05, .074]) {
      _line(c, [Offset(x, .022 - (x - .05) * .5), Offset(x + .02, -.004)], .009, _far(white, by));
    }
    c.restore();
  }

  void legs(Offset hip, Offset knee, Offset foot, double toe, double by, double out) {
    final s = _far(skin, by);
    final calf = _limb(knee, foot, leg * .84, .034, left: front ? .004 : 0, right: front ? .004 : .016 + .008 * m, at: .3);
    final thigh = _limb(hip, knee, leg * 1.5, leg * .86, left: .008 * m, at: .4);
    final hem = Offset.lerp(hip, knee, .7)!;
    final cloth = _sleeve(hip, hem, .098 + .01 * m, leg * 1.1 + .03);
    final sockTop = Offset.lerp(foot, knee, .26)!;
    final sock = _limb(sockTop, foot, .043, .039);
    _outline(c, calf);
    _outline(c, thigh);
    _outline(c, sock);
    shoe(foot, toe, by, out);
    _cel(c, calf, s, shade: .026);
    _cel(c, thigh, s, shade: .03);
    // Gối: một nét mờ là đủ
    final kd = (foot - hip) / math.max(.001, (foot - hip).distance);
    _line(c, [knee + Offset(-kd.dy, kd.dx) * .012 - kd * .02, knee + Offset(-kd.dy, kd.dx) * .03, knee + Offset(-kd.dy, kd.dx) * .012 + kd * .024], .008, _dim(s, .38));
    _cel(c, sock, _far(white, by), shade: .02);
    final sd = (foot - sockTop) / math.max(.001, (foot - sockTop).distance), sn = Offset(-sd.dy, sd.dx) * .036;
    _line(c, [sockTop + sd * .02 - sn, sockTop + sd * .02 + sn], .012, _far(red, by));
    _outline(c, cloth);
    _cel(c, cloth, _far(shorts, by), shade: .036, dark: .5);
    final d = (hem - hip) / math.max(.001, (hem - hip).distance), n = Offset(-d.dy, d.dx) * (leg * 1.1 + .022);
    _line(c, [hem - d * .014 - n, hem - d * .014 + n], .011, _far(trim, by));
  }

  /// [part]: 0 cả tay, 1 chỉ bắp tay và ống tay, 2 chỉ cẳng tay (nằm trước thân áo).
  void arms(Offset sh, Offset el, Offset hand, double by, [int part = 0]) {
    final s = _far(skin, by);
    final fore = _limb(el, hand, arm * .96, arm * .68, left: .004 + .008 * m, right: .004 + .006 * m, at: .28);
    final upper = _limb(sh, el, arm * 1.2, arm * .94, left: .012 * m, right: .012 * m, at: .5);
    var fd = hand - el;
    fd = fd / math.max(.001, fd.distance);
    final fn = Offset(-fd.dy, fd.dx);
    final fist = _smooth([
      hand - fd * .02 + fn * .03, hand + fd * .02 + fn * .042, hand + fd * .062 + fn * .032, hand + fd * .07 - fn * .012,
      hand + fd * .04 - fn * .042, hand - fd * .02 - fn * .032, //
    ]);
    final cuff = Offset.lerp(sh, el, .56)!;
    final sleeve = _sleeve(sh, cuff, arm * 1.45 + (front ? -.004 : .008), arm * 1.2 + (front ? .012 : .024));
    if (part != 1) {
      _outline(c, fore);
      _outline(c, fist);
    }
    if (part != 2) {
      _outline(c, upper);
      _cel(c, upper, s, shade: .02);
    }
    if (part != 1) {
      _cel(c, fore, s, shade: .02);
      _cel(c, fist, s, shade: .02);
      _line(c, [hand + fd * .012 + fn * .012, hand + fd * .046 + fn * .008], .008, _dim(s, .5));
      _line(c, [hand + fd * .014 - fn * .01, hand + fd * .046 - fn * .012], .008, _dim(s, .5));
    }
    if (part == 2) return;
    _outline(c, sleeve);
    _cel(c, sleeve, _far(shirt, by), shade: .028);
    final d = (cuff - sh) / math.max(.001, (cuff - sh).distance), n = Offset(-d.dy, d.dx) * (arm * 1.2 + (front ? .006 : .017));
    _line(c, [cuff - d * .012 - n, cuff - d * .012 + n], .011, _far(trim, by));
  }

  if (!front) arms(j.shoulderF, j.elbowF, j.handF, .3);
  legs(j.hipF, j.kneeF, j.footF, j.toeF, front ? 0 : .28, -1);
  legs(j.hipN, j.kneeN, j.footN, j.toeN, 0, 1);

  final neck = _limb(j.neck - j.up * .05, j.head, .046 + .01 * m, .04);
  if (front) {
    final w = .165 + .05 * m, h = .125 + .012 * m;
    final up = j.up, side = Offset(up.dy, -up.dx);
    // Hông không có viền riêng để liền khối với hai ống quần.
    final pw = math.max(.12, (j.hipN - j.hipF).distance / 2 + .045);
    c.drawPath(
        _smooth([j.hip + side * pw + up * .08, j.hip + side * pw - up * .05, j.hip - up * .1, j.hip - side * pw - up * .05, j.hip - side * pw + up * .08]),
        Paint()..color = shorts);
    final top = j.neck, hem = j.hip - up * .01;
    Offset at(double y, double x) => Offset.lerp(hem, top, y)! + side * x;
    Path cubic(List<Offset> p) => Path()
      ..moveTo(p[0].dx, p[0].dy)
      ..quadraticBezierTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy)
      ..quadraticBezierTo(p[3].dx, p[3].dy, p[4].dx, p[4].dy)
      ..lineTo(p[5].dx, p[5].dy)
      ..quadraticBezierTo(p[6].dx, p[6].dy, p[7].dx, p[7].dy)
      ..quadraticBezierTo(p[8].dx, p[8].dy, p[9].dx, p[9].dy)
      ..quadraticBezierTo(p[10].dx, p[10].dy, p[0].dx, p[0].dy)
      ..close();
    final body = cubic([
      at(0, h), at(.45, h * .92), at(.82, w), at(1.02, w * .95), at(1.0, .06), at(1.0, -.06), at(1.02, -w * .95), at(.82, -w),
      at(.45, -h * .92), at(0, -h), at(-.06, 0), //
    ]);
    arms(j.shoulderF, j.elbowF, j.handF, 0, 1);
    arms(j.shoulderN, j.elbowN, j.handN, 0, 1);
    _outline(c, neck);
    _outline(c, body);
    _cel(c, body, shirt, shade: .045, rim: .016);
    _line(c, [at(.03, -h * .9), at(-.03, 0), at(.03, h * .9)], .011, trim);
    _line(c, [at(.22, h * .8), at(.3, h * .5), at(.24, h * .3)], .009, _dim(shirt, .4));
    _line(c, [at(.72, -w * .7), at(.62, -w * .4), at(.66, -w * .1)], .009, _dim(shirt, .3));
    _cel(c, neck, _dim(skin, .16), shade: .02);
    _line(c, [at(1.01, -.07), at(.9, 0), at(1.01, .07)], .022, trim);
  } else {
    // Lưng và ngực là hai đường chạy theo cột sống, nên gù hay võng hiện rõ.
    final ctrl = j.spine * 2 - Offset.lerp(j.hip, j.neck, .5)!;
    final top = j.neck;
    Offset on(double t) => j.hip * ((1 - t) * (1 - t)) + ctrl * (2 * (1 - t) * t) + top * (t * t);
    Offset normal(double t) {
      final d = (ctrl - j.hip) * (1 - t) + (top - ctrl) * t;
      return Offset(-d.dy, d.dx) / math.max(.001, d.distance);
    }

    final pelvis = Path()..addOval(Rect.fromCircle(center: j.hip, radius: .1 + .008 * m));
    _outline(c, pelvis);
    _cel(c, pelvis, shorts, dark: .5);
    const ts = [-.04, .14, .34, .56, .76, .92];
    final ws = [.102, .096, .092, chest * .97, chest, chest * .78]; // lưng
    final fs = [.102, .1, .096, chest * 1.04, chest * 1.08, chest * .72]; // ngực
    final body = _smooth([
      for (final (i, t) in ts.indexed) on(t) + normal(t) * ws[i],
      on(1.03) + normal(1) * .045,
      on(1.03) - normal(1) * .045,
      for (final (i, t) in ts.indexed.toList().reversed) on(t) - normal(t) * fs[i],
    ]);
    _outline(c, neck);
    _outline(c, body);
    _cel(c, body, shirt, shade: .045, rim: .016);
    _line(c, [on(.02) + normal(.02) * .082, on(-.02), on(.02) - normal(.02) * .082], .011, trim);
    for (final (t, x) in const [(.2, -.05), (.3, .04), (.44, -.055)]) {
      _line(c, [on(t) + normal(t) * x, on(t + .05) + normal(t) * (x * .5), on(t + .03) - normal(t) * (x * .2)], .009, _dim(shirt, .38));
    }
    _cel(c, neck, _dim(skin, .16), shade: .02);
    _line(c, [on(.99) + normal(1) * .054, on(.95), on(.97) - normal(1) * .06], .02, trim);
  }

  // Tay giơ cao thì nằm trước đầu, còn lại đầu đè lên vai áo.
  final armOver = j.handN.dy > j.head.dy - .1 && !front;
  if (armOver) {
    _head(c, j, look, front, mood, time);
    arms(j.shoulderN, j.elbowN, j.handN, 0);
  } else {
    if (front) arms(j.shoulderF, j.elbowF, j.handF, 0, 2);
    arms(j.shoulderN, j.elbowN, j.handN, 0, front ? 2 : 0);
    _head(c, j, look, front, mood, time);
  }
}

void paintProp(Canvas c, Prop prop, Joints j, Rect b) {
  // Bóng đổ ngay dưới người, gom theo các điểm gần sàn.
  final low = [for (final p in [j.footN, j.footF, j.hip, j.handN, j.handF, j.kneeN, j.kneeF, j.neck]) if (p.dy < .45) p.dx, j.footN.dx, j.footF.dx];
  final l = low.reduce(math.min) - .12, r = low.reduce(math.max) + .2;
  c.drawOval(Rect.fromLTRB(l, -.055, r + .06, .025), Paint()..color = const Color(0x66202A3A));
  const wood = Color(0xFFD9964F), dark = Color(0xFFA8653A);
  void box(double l, double lo, double r, double hi, Color p, [double rad = .02]) => _block(c, Rect.fromLTRB(l, lo, r, hi), p, rad);
  switch (prop) {
    case Prop.mat:
      box(b.left - .02, -.045, b.right + .02, .0, const Color(0xFF4FB5A8));
    case Prop.wall:
      final x = j.hip.dx - .105;
      box(x - .16, -.02, x, 1.6, const Color(0xFFE9C79A), .01);
      for (var i = 0; i < 7; i++) {
        final y = .16 + i * .21;
        _line(c, [Offset(x - .15, y), Offset(x - .01, y)], .01, const Color(0xFFB98458));
        _line(c, [Offset(x - (i.isEven ? .05 : .11), y), Offset(x - (i.isEven ? .05 : .11), y + .2)], .01, const Color(0xFFB98458));
      }
    case Prop.chair:
      box(-.4, 0, -.355, .44, dark);
      box(-.135, 0, -.09, .44, dark);
      box(-.42, .4, -.365, .92, wood);
      box(-.43, .4, -.07, .455, wood);
    case Prop.stool || Prop.desk:
      box(-.165, 0, -.12, .4, dark);
      box(.1, 0, .145, .4, dark);
      box(-.2, .355, .18, .41, wood);
      if (prop == Prop.desk) {
        box(.82, 0, .87, .7, dark);
        box(.64, .7, .68, .84, const Color(0xFF8A90A5), .005);
        box(.38, .655, .97, .705, wood);
        box(.625, .82, .665, 1.2, const Color(0xFF3B4A78));
      }
    case Prop.step:
      box(.14, 0, .62, .3, wood);
      _line(c, const [Offset(.16, .245), Offset(.6, .245)], .012, dark);
      _line(c, const [Offset(.24, .14), Offset(.42, .14)], .01, dark);
    case Prop.counter:
      box(.3, 0, .72, .82, const Color(0xFFDCE6EA));
      box(.27, .81, .75, .872, wood);
      _line(c, const [Offset(.51, .08), Offset(.51, .74)], .01, dark);
      for (final x in const [.46, .56]) {
        _line(c, [Offset(x, .48), Offset(x, .6)], .014, dark);
      }
    case Prop.none || Prop.dumbbells || Prop.box || Prop.rope:
      break;
  }
}

/// Khối chữ nhật có viền mực và mảng tối, cho đồ vật cùng nét với người.
void _block(Canvas c, Rect r, Color color, [double rad = .02]) {
  final p = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)));
  _outline(c, p, .022);
  _cel(c, p, color, shade: math.min(.03, r.shortestSide * .3), rim: math.min(.01, r.shortestSide * .15));
}

void paintHeld(Canvas c, Prop prop, Joints j) {
  switch (prop) {
    case Prop.dumbbells:
      // Nhìn thẳng thì thấy cả hai tay cầm tạ.
      for (final h in [j.handN, if ((j.hipN.dx - j.hipF.dx).abs() > .05) j.handF]) {
        _block(c, Rect.fromCenter(center: h, width: .2, height: .028), const Color(0xFFB9BED0), .012);
        for (final s in [-1, 1]) {
          _block(c, Rect.fromCenter(center: h + Offset(s * .085, 0), width: .052, height: .125), const Color(0xFF45517C));
        }
      }
    case Prop.box:
      final r = Rect.fromCenter(center: j.handN + const Offset(.1, .02), width: .32, height: .26);
      _block(c, r, const Color(0xFFE0A255));
      c.drawRect(Rect.fromCenter(center: r.center, width: .06, height: .25), Paint()..color = const Color(0xFFFFE3AE));
    case Prop.rope:
      final s = j.hip.dy > .95 ? -1.0 : 1.0;
      final p = Path()
        ..moveTo(j.handN.dx, j.handN.dy)
        ..cubicTo(j.handN.dx + .35, j.handN.dy + s * 1.3, j.handF.dx - .35, j.handF.dy + s * 1.3, j.handF.dx, j.handF.dy);
      _outline(c, p, .034);
      c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .016
            ..color = const Color(0xFFFF8A4C));
    default:
      break;
  }
}

void paintRing(Canvas c, double x, [double width = .92]) {
  final r = Rect.fromCenter(center: Offset(x, -.01), width: width, height: .17);
  Paint p(Color color, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..color = color;
  c.drawOval(r, p(_ink, .06));
  c.drawOval(r, p(const Color(0xFFFFD12E), .034));
}

/// Hai người trong cùng một cảnh. [facing] thì người thứ hai quay lại nhìn người thứ nhất.
class PairView extends StatefulWidget {
  const PairView({super.key, required this.a, required this.b, required this.lookA, required this.lookB, this.gap = .95, this.facing = false, this.mood = 1, this.hearts = false, this.label});
  final Move a, b;
  final Look lookA, lookB;
  final double gap;
  final bool facing, hearts;
  final int mood;
  final String? label;

  @override
  State<PairView> createState() => _PairViewState();
}

class _PairViewState extends State<PairView> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((t) => _time.value = t.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (!still && !_ticker.isActive) _ticker.start();
    if (still && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
      image: true, label: widget.label ?? 'You and your partner', child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _PairPainter(widget, _time))));
}

class _PairPainter extends CustomPainter {
  _PairPainter(this.w, this.time) : super(repaint: time);
  final PairView w;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas c, Size s) {
    final k = math.min(s.width / (w.gap + 1.1), s.height / 2.15);
    c.save();
    c.translate(s.width / 2, s.height * .95);
    c.scale(k, -k);
    void one(Move m, Look look, double x, bool flip, double shift, bool me) {
      c.save();
      c.translate(x, 0);
      if (me) paintRing(c, 0);
      if (flip) c.scale(-1, 1);
      final t = time.value + shift, j = m.at(t);
      paintProp(c, Prop.none, j, Rect.zero);
      paintFigure(c, j, look, front: m.front, mood: w.mood, time: t + shift * 3);
      c.restore();
    }

    one(w.b, w.lookB, w.gap / 2, w.facing, .5, false);
    one(w.a, w.lookA, -w.gap / 2, false, 0, true);
    if (w.hearts) {
      for (var i = 0; i < 3; i++) {
        final t = (time.value * .4 + i / 3) % 1;
        _heart(c, Offset(math.sin(t * 6 + i * 2) * .1, 1.75 + t * .35), .06 + .03 * i, math.min(1, (1 - t) * 3));
      }
    }
    c.restore();
  }

  void _heart(Canvas c, Offset o, double r, double alpha) {
    final p = Path()
      ..moveTo(o.dx, o.dy - r)
      ..cubicTo(o.dx - r * 1.9, o.dy + r * .3, o.dx - r * .8, o.dy + r * 1.5, o.dx, o.dy + r * .55)
      ..cubicTo(o.dx + r * .8, o.dy + r * 1.5, o.dx + r * 1.9, o.dy + r * .3, o.dx, o.dy - r);
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .026
          ..strokeJoin = StrokeJoin.round
          ..color = _ink.withValues(alpha: alpha));
    c.drawPath(p, Paint()..color = const Color(0xFFF2607F).withValues(alpha: alpha));
  }

  @override
  bool shouldRepaint(_PairPainter o) => o.w != w;
}
