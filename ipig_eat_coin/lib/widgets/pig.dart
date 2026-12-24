import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class PigSkin {
  const PigSkin(this.name, this.body, this.dark, this.snout);
  final String name;
  final Color body, dark, snout;

  /// Màu đầu tiên miễn phí, các màu sau thuộc PRO.
  static const all = [
    PigSkin('Pink', Color(0xFFF9A8BC), Color(0xFFE77E99), Color(0xFFFF7FA0)),
    PigSkin('Mint', Color(0xFF9FE3C8), Color(0xFF61BD9B), Color(0xFF55C79F)),
    PigSkin('Lavender', Color(0xFFC9B6F2), Color(0xFF9C82D8), Color(0xFFA589E6)),
    PigSkin('Sky', Color(0xFFA5D4F7), Color(0xFF6CADDD), Color(0xFF63B1EC)),
    PigSkin('Gold', Color(0xFFFFD978), Color(0xFFE0A92E), Color(0xFFF2B53A)),
  ];
  static PigSkin of(int i) => all[i.clamp(0, all.length - 1)];
}

/// Vẽ heo đất nhìn thẳng trong khung 200×200. [fill] là phần bụng đã đầy xu (0..1).
class PigPainter extends CustomPainter {
  const PigPainter({
    required this.skin,
    this.fill = 0,
    this.happy = true,
    this.coin,
    this.blink = false,
    this.outfit = 0,
  });
  final PigSkin skin;
  final double fill;
  final bool happy;

  /// Vị trí đồng xu đang rơi (0 = trên cao, 1 = đã lọt vào khe); null là không có.
  final double? coin;
  final bool blink;

  /// Số thứ tự trong Outfit.all.
  final int outfit;

  static const _ink = Color(0xFF4A2A35);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final k = size.shortestSide / 200;
    canvas.translate((size.width - 200 * k) / 2, (size.height - 200 * k) / 2);
    canvas.scale(k);
    final body = Paint()..color = skin.body;
    final dark = Paint()..color = skin.dark;
    final line = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 188), width: 130, height: 14),
        Paint()..color = Colors.black.withValues(alpha: 0.14));

    // Đuôi
    final tail = Path()
      ..moveTo(170, 128)
      ..cubicTo(190, 126, 194, 106, 182, 106)
      ..cubicTo(172, 106, 176, 122, 192, 116);
    canvas.drawPath(
        tail,
        Paint()
          ..color = skin.dark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round);

    // Chân
    for (final x in [56.0, 118.0]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, 160, 26, 28), const Radius.circular(10)), dark);
    }

    // Đồng xu rơi: vẽ trước thân để trông như chui vào khe.
    final c = coin;
    if (c != null) _coin(canvas, Offset(100, -6 + 62 * c), 15);

    // Tai
    for (final s in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(100 + s * 28, 56)
        ..quadraticBezierTo(100 + s * 56, 22, 100 + s * 70, 36)
        ..quadraticBezierTo(100 + s * 78, 60, 100 + s * 60, 82)
        ..close();
      canvas.drawPath(ear, dark);
    }

    final bodyRect = Rect.fromCenter(center: const Offset(100, 114), width: 152, height: 128);
    canvas.drawOval(bodyRect, body);

    // Xu đầy dần từ dưới lên, cắt theo thân heo.
    if (fill > 0) {
      canvas.save();
      canvas.clipPath(Path()..addOval(bodyRect.deflate(5)));
      final top = bodyRect.bottom - 5 - (bodyRect.height - 10) * fill.clamp(0.0, 1.0);
      final wave = Path()..moveTo(0, top);
      for (var x = 0.0; x <= 200; x += 25) {
        wave.quadraticBezierTo(x + 12.5, top + ((x ~/ 25).isEven ? -5 : 5), x + 25, top);
      }
      wave
        ..lineTo(225, 200)
        ..lineTo(0, 200)
        ..close();
      canvas.drawPath(wave, Paint()..color = const Color(0xCCFFC93C));
      canvas.clipPath(wave);
      final rnd = math.Random(7);
      for (var i = 0; i < 26; i++) {
        final p = Offset(28 + rnd.nextDouble() * 144, 62 + rnd.nextDouble() * 112);
        if (p.dy > top + 12) _coin(canvas, p, 8);
      }
      canvas.restore();
    }

    // Vệt sáng và khe bỏ xu
    canvas.drawOval(Rect.fromCenter(center: const Offset(58, 82), width: 22, height: 12),
        Paint()..color = Colors.white.withValues(alpha: 0.45));
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(100, 57), width: 42, height: 7), const Radius.circular(4)),
        Paint()..color = _ink);

    // Mắt
    for (final x in [68.0, 132.0]) {
      if (happy || blink) {
        canvas.drawArc(Rect.fromCenter(center: Offset(x, 99), width: 18, height: 16), math.pi,
            math.pi, false, line);
      } else {
        canvas.drawCircle(Offset(x, 96), 8, Paint()..color = _ink);
        canvas.drawCircle(Offset(x + 2.5, 93), 2.8, Paint()..color = Colors.white);
      }
      canvas.drawOval(Rect.fromCenter(center: Offset(x + (x < 100 ? -12 : 12), 116), width: 20, height: 12),
          Paint()..color = const Color(0x55FF4D7A));
    }

    // Mũi và miệng
    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 116), width: 48, height: 34),
        Paint()..color = skin.snout);
    for (final x in [91.0, 109.0]) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 116), width: 8, height: 13), Paint()..color = _ink);
    }
    if (happy) {
      canvas.drawArc(Rect.fromCenter(center: const Offset(100, 137), width: 34, height: 22), 0.3,
          math.pi - 0.6, false, line);
    } else {
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(100, 146), width: 14, height: 11), Paint()..color = _ink);
    }
    _wear(canvas, line);
    canvas.restore();
  }

  void _wear(Canvas canvas, Paint line) {
    Paint c(int v) => Paint()..color = Color(v);
    switch (outfit) {
      case 1: // nơ
        for (final s in [-1.0, 1.0]) {
          canvas.drawPath(
              Path()
                ..moveTo(146, 48)
                ..lineTo(146 + s * 22, 34)
                ..quadraticBezierTo(146 + s * 27, 48, 146 + s * 22, 62)
                ..close(),
              c(0xFFD6336C));
        }
        canvas.drawCircle(const Offset(146, 48), 7, c(0xFFA61E4D));
      case 2: // mũ tiệc
        final hat = Path()
          ..moveTo(74, 55)
          ..lineTo(100, 2)
          ..lineTo(126, 55)
          ..quadraticBezierTo(100, 63, 74, 55)
          ..close();
        canvas.drawPath(hat, c(0xFF4C6EF5));
        canvas.save();
        canvas.clipPath(hat);
        for (final y in [22.0, 44.0]) {
          canvas.drawLine(Offset(66, y + 12), Offset(134, y - 8), c(0xFFFFE066)..strokeWidth = 7);
        }
        canvas.restore();
        canvas.drawCircle(const Offset(100, 3), 8, c(0xFFFF6B6B));
      case 3: // khăn
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCenter(center: const Offset(100, 114), width: 152, height: 128)));
        canvas.drawPath(
            Path()
              ..moveTo(20, 142)
              ..quadraticBezierTo(100, 176, 180, 142)
              ..lineTo(180, 158)
              ..quadraticBezierTo(100, 194, 20, 158)
              ..close(),
            c(0xFFE03131));
        canvas.restore();
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(128, 156, 18, 32), const Radius.circular(4)), c(0xFFC92A2A));
        for (final x in [131.0, 137.0, 143.0]) {
          canvas.drawLine(Offset(x, 186), Offset(x, 193), c(0xFFFFC9C9)..strokeWidth = 2.5);
        }
      case 4: // kính râm
        for (final x in [68.0, 132.0]) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 96), width: 42, height: 28),
                  const Radius.circular(12)),
              c(0xFF212529));
          canvas.drawLine(Offset(x - 10, 91), Offset(x - 2, 87),
              Paint()..color = Colors.white54..strokeWidth = 4..strokeCap = StrokeCap.round);
        }
        canvas.drawLine(const Offset(88, 93), const Offset(112, 93), c(0xFF212529)..strokeWidth = 5);
      case 5: // hoa
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          canvas.drawCircle(Offset(54 + 12 * math.cos(a), 52 + 12 * math.sin(a)), 8.5, c(0xFFFFFFFF));
        }
        canvas.drawCircle(const Offset(54, 52), 8, c(0xFFFFC93C));
      case 6: // mũ chóp
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(76, 4, 48, 48), const Radius.circular(5)), c(0xFF343A40));
        canvas.drawRect(const Rect.fromLTWH(76, 36, 48, 9), c(0xFFE03131));
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(60, 46, 80, 9), const Radius.circular(5)), c(0xFF343A40));
      case 7: // vương miện
        canvas.drawPath(
            Path()
              ..moveTo(70, 54)
              ..lineTo(64, 18)
              ..lineTo(84, 34)
              ..lineTo(100, 8)
              ..lineTo(116, 34)
              ..lineTo(136, 18)
              ..lineTo(130, 54)
              ..quadraticBezierTo(100, 60, 70, 54)
              ..close(),
            c(0xFFFFC93C));
        for (final (x, y, v) in const [(64.0, 17.0, 0xFFE03131), (100.0, 7.0, 0xFF1C7ED6), (136.0, 17.0, 0xFFE03131)]) {
          canvas.drawCircle(Offset(x, y), 5, c(v));
        }
      case 8: // tai nghe
        canvas.drawArc(const Rect.fromLTRB(22, 36, 178, 180), math.pi, math.pi, false,
            Paint()..color = const Color(0xFF364FC7)..style = PaintingStyle.stroke..strokeWidth = 9);
        for (final x in [22.0, 178.0]) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 112), width: 22, height: 42),
                  const Radius.circular(10)),
              c(0xFF4C6EF5));
        }
    }
  }

  static void _coin(Canvas canvas, Offset p, double r) {
    canvas.drawCircle(p, r, Paint()..color = const Color(0xFFE39A12));
    canvas.drawCircle(p, r * 0.78, Paint()..color = const Color(0xFFFFD95A));
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: r * 0.26, height: r * 0.8), Radius.circular(r * 0.1)),
        Paint()..color = const Color(0xFFE39A12));
  }

  @override
  bool shouldRepaint(PigPainter o) =>
      o.outfit != outfit || o.skin != skin || o.fill != fill || o.happy != happy || o.coin != coin || o.blink != blink;
}

/// Heo động: mỗi lần [saved] tăng thì một đồng xu rơi vào và heo nhún, bụng đầy lên từ từ.
class PigView extends StatefulWidget {
  const PigView({super.key, required this.saved, required this.progress, required this.happy, required this.skin, this.outfit = 0, this.level = 9, this.size = 230});
  final int saved;
  final double progress;
  final bool happy;
  final int skin;
  final int outfit;

  /// Heo cấp thấp thì bé hơn (1..9).
  final int level;
  final double size;

  @override
  State<PigView> createState() => _PigViewState();
}

class _PigViewState extends State<PigView> with SingleTickerProviderStateMixin {
  late final _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));

  @override
  void didUpdateWidget(PigView old) {
    super.didUpdateWidget(old);
    if (widget.saved > old.saved && !MediaQuery.disableAnimationsOf(context)) _drop.forward(from: 0);
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Piggy bank, ${(widget.progress * 100).floor()} percent full',
        image: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.progress),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOut,
          builder: (_, fill, _) => AnimatedBuilder(
            animation: _drop,
            builder: (_, _) {
              final t = _drop.value;
              final fall = t / 0.55;
              final after = ((t - 0.5) / 0.5).clamp(0.0, 1.0);
              final squash = _drop.isAnimating ? math.sin(after * math.pi * 3) * 0.06 * (1 - after) : 0.0;
              // Heo càng no càng to.
              final grow = 0.74 + 0.015 * widget.level.clamp(1, 9) + 0.125 * fill;
              return Transform.scale(
                scaleX: grow * (1 + squash),
                scaleY: grow * (1 - squash),
                alignment: Alignment.bottomCenter,
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: PigPainter(
                      skin: PigSkin.of(widget.skin),
                      fill: fill,
                      happy: widget.happy,
                      outfit: widget.outfit,
                      coin: _drop.isAnimating && fall < 1 ? Curves.easeIn.transform(fall) : null),
                ),
              );
            },
          ),
        ),
      );
}

/// Pháo giấy rơi một lượt khi đạt mục tiêu.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(painter: _ConfettiPainter(_c), size: Size.infinite));
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t) : super(repaint: t);
  final Animation<double> t;
  static const _colors = [Color(0xFFFFC93C), Color(0xFFF58CA6), Color(0xFF9FE3C8), Color(0xFFA5D4F7), Colors.white];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(3);
    for (var i = 0; i < 90; i++) {
      final x = rnd.nextDouble(), delay = rnd.nextDouble() * 0.4, speed = 0.8 + rnd.nextDouble() * 0.6;
      final color = _colors[i % _colors.length];
      final p = ((t.value - delay) / 0.6 * speed);
      if (p <= 0 || p >= 1.1) continue;
      canvas.save();
      canvas.translate(x * size.width + math.sin(p * 8 + i) * 14, p * (size.height + 40) - 20);
      canvas.rotate(p * 10 + i);
      canvas.drawRect(const Rect.fromLTWH(-4, -6, 8, 12), Paint()..color = color);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
