import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'outfit.dart';

/// Dáng cầm máy và chỗ đặt mọi thứ trên hình, khớp với tool/art/draw.py.
class Pose {
  const Pose._({required this.size, required this.quad, required this.tape, required this.keys, required this.keyScale,
      required this.grip, required this.gripScale, required this.zoom, required this.tapeTilt});
  final Size size;

  /// Bốn góc màn hình, rộng hơn lỗ trong hình vẽ một chút để viền luôn kín.
  final List<Offset> quad;
  final Rect tape, zoom;
  final double keyScale, gripScale, tapeTilt;

  /// Phím và tay cầm vẽ một lần ở dáng ngang, dáng dọc chỉ phóng và dời đi.
  final Offset keys, grip;

  /// Hai tay, màn hình lật sang trái.
  static const wide = Pose._(
      size: Size(1688, 780), quad: [Offset(160, 180), Offset(768, 142), Offset(778, 597), Offset(174, 614)],
      tape: Rect.fromLTWH(390, 570, 208, 70), tapeTilt: -.03, zoom: Rect.fromLTWH(1060, 70, 140, 110),
      keys: Offset.zero, keyScale: 1, grip: Offset.zero, gripScale: 1);

  /// Một tay phải, màn hình lật lên trên.
  static const upright = Pose._(
      size: Size(780, 1480), quad: [Offset(84, 60), Offset(696, 51), Offset(705, 518), Offset(76, 525)],
      tape: Rect.fromLTWH(287, 524, 208, 70), tapeTilt: -.03, zoom: Rect.fromLTWH(566, 615, 214, 190),
      keys: Offset(-965.2, 331.6), keyScale: 1.2, grip: Offset(-1095, 661), gripScale: 1.05);

  bool get isUpright => this == upright;
  Rect key(double x) => _at(Rect.fromLTWH(x - 4, 268, 68, 116), keys, keyScale);
  Rect onGrip(Rect r) => _at(r, grip, gripScale);
  static Rect _at(Rect r, Offset o, double k) => Rect.fromLTWH(r.left * k + o.dx, r.top * k + o.dy, r.width * k, r.height * k);

  /// Nhãn dán lưu theo dáng ngang; sang dáng dọc thì đi theo đúng bộ phận nó đang dính vào.
  Offset sticker(Offset p) {
    if (!isUpright) return p;
    Offset map(Rect a, Rect b) => Offset(b.left + (p.dx - a.left) / a.width * b.width, b.top + (p.dy - a.top) / a.height * b.height);
    if (p.dx < 820) return map(const Rect.fromLTRB(122, 108, 808, 650), const Rect.fromLTRB(38, 14, 742, 576));
    if (p.dy < 176 && p.dx > 1178) return p + const Offset(-704, 602);
    if (p.dx > 1270) return p * gripScale + grip;
    return map(const Rect.fromLTRB(836, 40, 1270, 692), const Rect.fromLTRB(58, 612, 564, 900));
  }
}

/// Chiếc máy quay trên tay.
class Camcorder extends StatelessWidget {
  const Camcorder(
      {super.key, this.pose = Pose.wide, required this.outfit, required this.screen, required this.tape, required this.recording,
      required this.onBack, required this.onPlay, required this.onNext, required this.onFlip, required this.onRec, required this.onZoom, required this.onTape});
  final Pose pose;
  final Outfit outfit;
  final Widget screen;
  final String tape;
  final bool recording;
  final VoidCallback onBack, onPlay, onNext, onFlip, onRec, onTape;
  final ValueChanged<double> onZoom;

  static const lcd = Size(600, 450);

  @override
  Widget build(BuildContext context) {
    Widget key(double x, String art, String label, VoidCallback f) =>
        _Press(rect: pose.key(x), art: art, label: label, onTap: f);
    return SizedBox.fromSize(
      size: pose.size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
            left: 0, top: 0, width: lcd.width, height: lcd.height,
            child: Transform(transform: _warp(lcd, pose.quad), child: screen)),
        IgnorePointer(child: CamcorderArt(outfit, pose: pose)),
        Positioned.fromRect(
            rect: pose.tape,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTape,
              child: Center(
                child: Transform.rotate(
                    angle: pose.tapeTilt,
                    child: Text(tape,
                        style: const TextStyle(
                            color: Color(0xFF1B4A4A), fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: 25))),
              ),
            )),
        if (recording)
          Positioned.fromRect(
              rect: pose.onGrip(const Rect.fromLTWH(1302, 230, 20, 20)),
              child: const DecoratedBox(
                  decoration: BoxDecoration(
                      color: Color(0xFFFF3B2A), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0xFFFF5A3A), blurRadius: 18, spreadRadius: 5)]))),
        key(898, 'key_back', 'Previous film', onBack),
        key(961, 'key_play', 'Open reel', onPlay),
        key(1024, 'key_next', 'Next film', onNext),
        key(1087, 'key_flip', 'Switch camera', onFlip),
        _Press(rect: pose.onGrip(const Rect.fromLTWH(1312, 255, 92, 100)), art: 'rec', label: recording ? 'Stop' : 'Shoot', onTap: onRec, down: recording),
        // Núm zoom W/T, dáng dọc là ống kính: kéo ngang.
        Positioned.fromRect(
            rect: pose.zoom,
            child: Semantics(
                label: 'Zoom',
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque, onHorizontalDragUpdate: (d) => onZoom(d.delta.dx / 140)))),
      ]),
    );
  }

  /// Phép chiếu đưa hình chữ nhật [s] vào tứ giác [q] (trên trái, trên phải, dưới phải, dưới trái).
  static Matrix4 _warp(Size s, List<Offset> q) {
    final [a, b, c, d] = q;
    final e = a - b + c - d, u = b - c, v = d - c;
    final den = u.dx * v.dy - v.dx * u.dy;
    final g = (e.dx * v.dy - v.dx * e.dy) / den, h = (u.dx * e.dy - e.dx * u.dy) / den;
    return Matrix4(
      (b.dx - a.dx + g * b.dx) / s.width, (b.dy - a.dy + g * b.dy) / s.width, 0, g / s.width,
      (d.dx - a.dx + h * d.dx) / s.height, (d.dy - a.dy + h * d.dy) / s.height, 0, h / s.height,
      0, 0, 1, 0,
      a.dx, a.dy, 0, 1,
    );
  }
}

/// Hình máy quay và đôi tay theo [Outfit]. Có [onDrag] thì kéo được nhãn dán, chạm vào nhãn để gỡ.
class CamcorderArt extends StatelessWidget {
  const CamcorderArt(this.outfit, {super.key, this.pose = Pose.wide, this.onDrag, this.onDrop, this.onPeel, this.keys = false});

  /// Vẽ luôn các phím đứng yên, khi chỉ trưng máy chứ không dùng.
  final bool keys;
  final Pose pose;
  final Outfit outfit;
  final void Function(Stuck s, Offset by)? onDrag;
  final ValueChanged<Stuck>? onDrop, onPeel;
  static const _bleed = 200.0, _artWidth = 1688 + 2 * _bleed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: outfit,
        builder: (_, _) {
          final up = pose.isUpright;
          Widget art(String name) => IgnorePointer(
              child: Image.asset('assets/images/$name.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true));
          Widget layer(String name) {
            if (!up) return Positioned(left: -_bleed, top: 0, width: _artWidth, height: 780, child: art(name));
            // Dáng dọc chỉ lấy tay phải, tức phần bên phải của hình.
            const from = 1180.0;
            final k = pose.gripScale;
            return Positioned.fromRect(
              rect: pose.onGrip(const Rect.fromLTRB(from, 0, 1688 + _bleed, 780)),
              child: ClipRect(
                child: OverflowBox(
                    alignment: Alignment.topRight,
                    minWidth: _artWidth * k, maxWidth: _artWidth * k, minHeight: 780 * k, maxHeight: 780 * k,
                    child: art(name)),
              ),
            );
          }

          return SizedBox.fromSize(
            size: pose.size,
            child: Stack(clipBehavior: Clip.none, children: [
              layer('hands_back_${outfit.hand}'),
              up ? Positioned.fill(child: art('upright_${outfit.machine}')) : layer('machine_${outfit.machine}'),
              for (final (i, s) in outfit.stickers.indexed)
                Positioned.fromRect(
                  rect: Rect.fromCenter(center: pose.sticker(s.at), width: 100, height: 100),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: onDrag == null ? null : (d) => onDrag!(s, d.delta),
                    onPanEnd: onDrop == null ? null : (_) => onDrop!(s),
                    onTap: onPeel == null ? null : () => onPeel!(s),
                    child: Transform.rotate(
                        angle: const [-.16, .12, -.05, .2, .06, -.1][i % 6],
                        child: Image.asset('assets/images/sticker_${s.id}.webp', filterQuality: FilterQuality.medium)),
                  ),
                ),
              if (keys)
                for (final (r, name) in [(pose.key(898), 'key_back'), (pose.key(961), 'key_play'), (pose.key(1024), 'key_next'), (pose.key(1087), 'key_flip'), (pose.onGrip(const Rect.fromLTWH(1312, 255, 92, 100)), 'rec')])
                  Positioned.fromRect(rect: r, child: art(name)),
              layer('hands_front_${outfit.hand}'),
              if (outfit.bracelet.isNotEmpty)
                Positioned.fromRect(rect: pose.onGrip(const Rect.fromLTWH(1420, 530, 230, 250)), child: art('bracelet_${outfit.bracelet}')),
            ]),
          );
        },
      );
}

/// Nút trên thân máy: ấn thì lún xuống và rung nhẹ.
class _Press extends StatefulWidget {
  const _Press({required this.rect, required this.art,
      required this.label, required this.onTap, this.down = false});
  final Rect rect;
  final String art, label;
  final VoidCallback onTap;
  final bool down;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> with SingleTickerProviderStateMixin {
  /// 0 là nổi, 1 là lún hết.
  late final _in = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 55), reverseDuration: const Duration(milliseconds: 260));

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _press() {
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    _in.forward();
  }

  /// Chạm nhanh đến đâu cũng lún hết rồi mới nảy lên, để mắt kịp thấy.
  Future<void> _release() async {
    await _in.forward().orCancel.catchError((Object _) {});
    await Future<void>.delayed(const Duration(milliseconds: 70));
    if (mounted) _in.reverse().ignore();
  }

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
        rect: widget.rect,
        child: Semantics(
          button: true,
          label: widget.label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _press(),
            onTapCancel: _release,
            onTapUp: (_) => _release(),
            onTap: widget.onTap,
            child: AnimatedBuilder(
              animation: _in,
              child: Image.asset('assets/images/${widget.art}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
              builder: (_, art) {
                final v = _in.status == AnimationStatus.reverse ? Curves.easeInBack.transform(_in.value) : _in.value;
                final d = max(v, widget.down ? .7 : 0.0);
                final dim = 1 - .2 * d.clamp(0, 1);
                return Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                  if (d > 0)
                    DecoratedBox(
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: const Color(0xFFFFE08A).withValues(alpha: .85 * d.clamp(0, 1)), blurRadius: 22, spreadRadius: 2)])),
                  Transform.translate(
                    offset: Offset(0, widget.rect.height * .09 * d),
                    child: Transform.scale(
                      scaleX: 1 - .03 * d,
                      scaleY: 1 - .1 * d,
                      child: ColorFiltered(
                          colorFilter: ColorFilter.matrix([dim, 0, 0, 0, 0, 0, dim, 0, 0, 0, 0, 0, dim, 0, 0, 0, 0, 0, 1, 0]), child: art),
                    ),
                  ),
                ]);
              },
            ),
          ),
        ),
      );
}

/// Nhiễu băng từ chạy qua màn hình lật kèm dòng chữ báo việc vừa làm. Đổi key để chạy lại.
class TapeJump extends StatelessWidget {
  const TapeJump(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1300),
        builder: (_, t, _) => Stack(fit: StackFit.expand, children: [
          if (t < .3) CustomPaint(painter: _Static(t / .3)),
          Center(
            child: Opacity(
              opacity: t < .75 ? 1 : (1 - t) * 4,
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic,
                      shadows: [Shadow(blurRadius: 4, offset: Offset(3, 3)), Shadow(blurRadius: 14)])),
            ),
          ),
        ]),
      );
}

class _Static extends CustomPainter {
  const _Static(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random((t * 12).floor()), fade = 1 - t;
    for (var i = 0; i < 46; i++) {
      final w = size.width * (.1 + r.nextDouble() * .7);
      canvas.drawRect(
          Rect.fromLTWH(r.nextDouble() * size.width - w / 3, r.nextDouble() * size.height, w, 2 + r.nextDouble() * 7),
          Paint()..color = (r.nextBool() ? Colors.white : const Color(0xFF10242A)).withValues(alpha: fade * (.25 + r.nextDouble() * .5)));
    }
    // Dải sóng trôi xuống như lúc tua băng.
    canvas.drawRect(Rect.fromLTWH(0, size.height * (t * 1.2 - .2), size.width, size.height * .16),
        Paint()..color = Colors.white.withValues(alpha: fade * .55));
  }

  @override
  bool shouldRepaint(_Static old) => old.t != t;
}

/// Đưa máy từ dưới lên khi mở app, rồi đung đưa nhẹ như đang cầm tay.
class Handheld extends StatefulWidget {
  const Handheld({super.key, required this.child, required this.up});
  final Widget child;
  final bool up;

  @override
  State<Handheld> createState() => _HandheldState();
}

class _HandheldState extends State<Handheld> with SingleTickerProviderStateMixin {
  late final _sway = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: widget.up ? 1 : 0),
      duration: Duration(milliseconds: still ? 1 : 900),
      curve: Curves.easeOutBack,
      child: RepaintBoundary(child: widget.child),
      builder: (_, up, child) => AnimatedBuilder(
        animation: _sway,
        child: child,
        builder: (_, child) {
          final t = still ? 0.0 : _sway.value * 2 * pi;
          return Transform.translate(
            offset: Offset(sin(t) * 7 + sin(3 * t) * 2, (1 - up) * 820 + 10 + cos(2 * t) * 6),
            child: Transform.rotate(angle: (1 - up) * .16 + sin(2 * t) * .004, child: child),
          );
        },
      ),
    );
  }
}
