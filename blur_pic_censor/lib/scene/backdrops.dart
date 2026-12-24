import 'dart:math' as math;
import 'dart:ui';

/// Phông nền vẽ bằng công thức: nét ở mọi cỡ ảnh và không cần kèm file.
class Backdrop {
  const Backdrop(this.name, this.paint, {this.free = false});
  final String name;
  final void Function(Canvas c, Size s) paint;
  final bool free;
}

void _linear(Canvas c, Size s, List<Color> colors, [List<double>? stops, Offset from = Offset.zero, Offset? to]) => c.drawRect(
    Offset.zero & s,
    Paint()..shader = Gradient.linear(from, to ?? Offset(0, s.height), colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]));

void Function(Canvas, Size) _studio(Color light, Color dark) => (c, s) {
      c.drawRect(Offset.zero & s, Paint()..color = dark);
      c.drawRect(Offset.zero & s, Paint()
        ..shader = Gradient.radial(Offset(s.width * .5, s.height * .42), s.longestSide * .62, [light, dark]));
      // Sàn sáng nhẹ như phông giấy cuộn.
      c.drawRect(Rect.fromLTRB(0, s.height * .8, s.width, s.height), Paint()
        ..shader = Gradient.linear(Offset(0, s.height * .8), Offset(0, s.height), [light.withValues(alpha: 0), light.withValues(alpha: .35)]));
    };

void Function(Canvas, Size) _bokeh(List<Color> sky, List<Color> lights, int seed, {double low = .15, double high = .95}) => (c, s) {
      _linear(c, s, sky);
      final r = math.Random(seed), m = s.shortestSide;
      for (var i = 0; i < 70; i++) {
        final size = m * (.018 + .075 * r.nextDouble() * r.nextDouble());
        final at = Offset(r.nextDouble() * s.width, s.height * (low + (high - low) * r.nextDouble()));
        final color = lights[r.nextInt(lights.length)], a = .15 + .45 * r.nextDouble();
        c.drawCircle(at, size, Paint()
          ..color = color.withValues(alpha: a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * .12));
        c.drawCircle(at, size, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * .07
          ..color = color.withValues(alpha: a * .7));
      }
    };

void _soft(Canvas c, Offset at, double w, double h, Color color, double blur) => c.drawOval(
    Rect.fromCenter(center: at, width: w, height: h), Paint()..color = color..maskFilter = MaskFilter.blur(BlurStyle.normal, blur));

void _sunset(Canvas c, Size s) {
  _linear(c, s, const [Color(0xFF3B2A66), Color(0xFFB2507E), Color(0xFFFF8E5E), Color(0xFFFFD08A)], const [0, .35, .58, .7]);
  final sun = Offset(s.width * .68, s.height * .6), m = s.shortestSide;
  _soft(c, sun, m * .7, m * .7, const Color(0x66FFE2A0), m * .12);
  _soft(c, sun, m * .17, m * .17, const Color(0xFFFFF3CF), m * .008);
  final sea = Rect.fromLTRB(0, s.height * .68, s.width, s.height);
  c.drawRect(sea, Paint()..shader = Gradient.linear(sea.topLeft, sea.bottomLeft, const [Color(0xFFE98A6B), Color(0xFF4C2F5E)]));
  final r = math.Random(4);
  for (var i = 0; i < 110; i++) {
    final t = r.nextDouble(), y = sea.top + sea.height * t * t, w = m * (.03 + .16 * t);
    final x = r.nextInt(3) == 0 ? r.nextDouble() * s.width : sun.dx + (r.nextDouble() - .5) * m * (.12 + .5 * t);
    _soft(c, Offset(x, y), w, m * (.002 + .008 * t), Color.fromRGBO(255, 222, 170, .16 + .3 * (1 - t)), m * .002);
  }
}

void _clouds(Canvas c, Size s, List<Color> sky, Color cloud, int seed) {
  _linear(c, s, sky);
  final r = math.Random(seed), m = s.shortestSide;
  for (var i = 0; i < 9; i++) {
    final at = Offset(r.nextDouble() * s.width, s.height * (.08 + .84 * i / 8)), w = m * (.35 + .4 * r.nextDouble());
    for (var j = 0; j < 9; j++) {
      final x = (r.nextDouble() - .5) * w;
      _soft(c, at + Offset(x, (r.nextDouble() - .7) * w * .16), w * (.24 + .2 * r.nextDouble()), w * .17, cloud.withValues(alpha: .3), m * .022);
    }
  }
}

void _beach(Canvas c, Size s) {
  final m = s.shortestSide, y = s.height;
  _linear(c, s, const [Color(0xFF4FA8E8), Color(0xFFBFE6FA)], const [0, .55]);
  final r = math.Random(12);
  for (var i = 0; i < 22; i++) {
    _soft(c, Offset(r.nextDouble() * s.width, y * (.1 + .3 * r.nextDouble())), m * .3, m * .07, const Color(0x55FFFFFF), m * .03);
  }
  c.drawRect(Rect.fromLTRB(0, y * .55, s.width, y * .8), Paint()
    ..shader = Gradient.linear(Offset(0, y * .55), Offset(0, y * .78), const [Color(0xFF1E86B8), Color(0xFF7FD8D8)]));
  c.drawRect(Rect.fromLTRB(0, y * .78, s.width, y), Paint()
    ..shader = Gradient.linear(Offset(0, y * .78), Offset(0, y), const [Color(0xFFE9D3A6), Color(0xFFF6E3BE)]));
  for (final (k, a) in const [(.75, .5), (.782, .9)]) {
    final p = Path()..moveTo(0, y * k);
    for (var i = 0; i <= 24; i++) {
      p.lineTo(s.width * i / 24, y * (k + .007 * math.sin(i * .9 + k * 40)));
    }
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = m * .016
      ..color = Color.fromRGBO(255, 255, 255, a)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * .006));
  }
}

void _forest(Canvas c, Size s) {
  _linear(c, s, const [Color(0xFFDCE9A8), Color(0xFF8FBF73), Color(0xFF3E7046), Color(0xFF274B33)]);
  final r = math.Random(8), m = s.shortestSide;
  for (var i = 0; i < 90; i++) {
    final d = r.nextDouble(), at = Offset(r.nextDouble() * s.width, s.height * r.nextDouble());
    _soft(c, at, m * (.06 + .14 * d), m * (.05 + .12 * d), Color.lerp(const Color(0xFFE9F5A0), const Color(0xFF1F4D2D), at.dy / s.height)!.withValues(alpha: .16 + .14 * d), m * .022);
  }
  for (var i = 0; i < 6; i++) {
    final x = s.width * (.05 + .19 * i), p = Path()
      ..moveTo(x, 0)
      ..lineTo(x + m * .07, 0)
      ..lineTo(x + m * .42, s.height)
      ..lineTo(x + m * .2, s.height)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0x1AFFFFD8)..maskFilter = MaskFilter.blur(BlurStyle.normal, m * .03));
  }
}

void _night(Canvas c, Size s) {
  _linear(c, s, const [Color(0xFF070B24), Color(0xFF1B2456), Color(0xFF4A3E7C)]);
  final r = math.Random(21), m = s.shortestSide;
  for (var i = 0; i < 16; i++) {
    final t = i / 15;
    _soft(c, Offset(s.width * t, s.height * (.75 - .55 * t)), m * .45, m * .22, const Color(0x226E7BE0), m * .07);
  }
  for (var i = 0; i < 260; i++) {
    final k = r.nextDouble();
    c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height), m * (.0008 + .0028 * k * k * k), Paint()..color = Color.fromRGBO(255, 255, 255, .35 + .65 * r.nextDouble()));
  }
}

void _hearts(Canvas c, Size s) {
  _linear(c, s, const [Color(0xFFFFD6E3), Color(0xFFFF9EBB)]);
  final r = math.Random(3), m = s.shortestSide;
  for (var i = 0; i < 34; i++) {
    final k = m * (.04 + .1 * r.nextDouble());
    c.save();
    c.translate(r.nextDouble() * s.width, r.nextDouble() * s.height);
    c.rotate((r.nextDouble() - .5) * .8);
    c.scale(k);
    c.drawPath(
        Path()
          ..moveTo(0, .35)
          ..cubicTo(-.75, -.15, -.35, -.65, 0, -.25)
          ..cubicTo(.35, -.65, .75, -.15, 0, .35),
        Paint()..color = (i.isEven ? const Color(0xFFFFFFFF) : const Color(0xFFFF5C8D)).withValues(alpha: .25 + .35 * r.nextDouble())..maskFilter = MaskFilter.blur(BlurStyle.normal, i % 3 == 0 ? .08 : .01));
    c.restore();
  }
}

void _rays(Canvas c, Size s) {
  c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFFC53D));
  final o = Offset(s.width / 2, s.height * .45), far = s.longestSide * 1.5;
  for (var i = 0; i < 16; i++) {
    final a = i * math.pi / 8;
    c.drawPath(Path()..addPolygon([o, o + Offset.fromDirection(a, far), o + Offset.fromDirection(a + math.pi / 16, far)], true), Paint()..color = const Color(0xFFFF9F2E));
  }
}

void _neon(Canvas c, Size s) {
  _linear(c, s, const [Color(0xFF14082B), Color(0xFF2B0F4A)]);
  final m = s.shortestSide;
  for (final (x, color) in const [(.12, Color(0xFFFF2E93)), (.88, Color(0xFF22D3FF))]) {
    _soft(c, Offset(s.width * x, s.height * .45), m * .7, s.height * .95, color.withValues(alpha: .35), m * .16);
    final bar = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width * x, s.height * .45), width: m * .022, height: s.height * .68), Radius.circular(m * .011));
    c.drawRRect(bar.inflate(m * .008), Paint()..color = color..maskFilter = MaskFilter.blur(BlurStyle.normal, m * .02));
    c.drawRRect(bar, Paint()..color = const Color(0xFFFFFFFF));
  }
}

final backdrops = <Backdrop>[
  Backdrop('Studio', _studio(const Color(0xFFE9E9EC), const Color(0xFF9A9BA3)), free: true),
  Backdrop('Blush', _studio(const Color(0xFFFFE3E6), const Color(0xFFE5A3B0)), free: true),
  Backdrop('Slate', _studio(const Color(0xFF7D8794), const Color(0xFF20252D))),
  Backdrop('Sand', _studio(const Color(0xFFF6E7D3), const Color(0xFFC29F78))),
  Backdrop('Ocean', _studio(const Color(0xFF7FC4DE), const Color(0xFF174B6B))),
  const Backdrop('Sunset', _sunset),
  const Backdrop('Beach', _beach),
  Backdrop('Sky', (c, s) => _clouds(c, s, const [Color(0xFF4F9FE6), Color(0xFFCDEBFB)], const Color(0xFFFFFFFF), 5)),
  Backdrop('Dream', (c, s) => _clouds(c, s, const [Color(0xFFB7A2F0), Color(0xFFFFB9D2), Color(0xFFFFE3C7)], const Color(0xFFFFF4FA), 9)),
  const Backdrop('Forest', _forest),
  const Backdrop('Starry', _night),
  Backdrop('City lights', _bokeh(const [Color(0xFF0B1026), Color(0xFF241A3D), Color(0xFF3A2536)], const [Color(0xFFFFC873), Color(0xFFFF8E5C), Color(0xFF8EC5FF), Color(0xFFFFE9B8)], 2)),
  Backdrop('Golden', _bokeh(const [Color(0xFF6B4A1D), Color(0xFFC98F3A), Color(0xFF7A4E1E)], const [Color(0xFFFFE6A6), Color(0xFFFFF6DC), Color(0xFFFFC55C)], 6, low: 0, high: 1)),
  Backdrop('Rose glow', _bokeh(const [Color(0xFFFFD9E4), Color(0xFFF3A0BB)], const [Color(0xFFFFFFFF), Color(0xFFFF7FA8), Color(0xFFFFE8EF)], 11, low: 0, high: 1)),
  const Backdrop('Neon', _neon),
  const Backdrop('Hearts', _hearts),
  const Backdrop('Pop', _rays),
  Backdrop('Aurora', (c, s) {
    _linear(c, s, const [Color(0xFF06142B), Color(0xFF0F3A4A)]);
    final m = s.shortestSide;
    for (var i = 0; i < 26; i++) {
      final t = i / 25;
      _soft(c, Offset(s.width * t, s.height * (.34 + .12 * math.sin(t * 7))), m * .16, s.height * (.34 + .1 * math.sin(t * 23)), Color.lerp(const Color(0xFF4DFFB0), const Color(0xFF8E6BFF), t)!.withValues(alpha: .2), m * .045);
    }
  }),
];
