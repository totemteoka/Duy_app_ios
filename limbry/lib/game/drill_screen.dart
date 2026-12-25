import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercises.dart';
import '../services/app_store.dart';
import '../services/beeper.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import 'life.dart';

/// Luật chơi tay, tách khỏi giao diện để test được. Gọi [tick] mỗi khung hình.
class DrillEngine {
  DrillEngine(this.drill);
  final Drill drill;
  final hits = <double>[];
  double value = 0, _t = 0, _wait = 0;
  bool holding = false;

  /// Chờ một nhịp sau mỗi lần bấm để nhân vật kịp diễn.
  bool get waiting => _wait > 0;
  int get total => switch (drill) { Drill.strength => 6, Drill.cardio => 12, Drill.mobility => 4 };
  bool get done => hits.length >= total && !waiting;
  double get score => hits.isEmpty ? 0 : hits.fold<double>(0, (a, b) => a + b) / total;

  static const center = {Drill.strength: .5, Drill.cardio: 1.0, Drill.mobility: .82};
  double get good => switch (drill) { Drill.strength => .13, Drill.cardio => .2, Drill.mobility => .1 };
  double get perfect => good * .42;
  double get beat => math.max(.72, 1.05 - hits.length * .025);

  void tick(double dt) {
    if (waiting) {
      _wait -= dt;
      if (_wait <= 0) _t = value = 0;
      return;
    }
    if (hits.length >= total) return;
    _t += dt;
    switch (drill) {
      case Drill.strength:
        value = .5 - .5 * math.cos(_t * (2.5 + hits.length * .35));
      case Drill.cardio:
        value = _t / beat;
        if (value > 1 + good) _hit(0);
      case Drill.mobility:
        if (holding) value += dt * .36;
        if (value > 1.02) {
          holding = false;
          _hit(0);
        }
    }
  }

  void press() {
    if (waiting || hits.length >= total) return;
    if (drill == Drill.mobility) {
      holding = true;
    } else if (drill != Drill.cardio || value > .45) {
      _judge(); // chạm hai lần liền ở đầu nhịp thì bỏ qua
    }
  }

  void release() {
    if (drill != Drill.mobility || !holding) return;
    holding = false;
    if (value > .12) {
      _judge();
    } else {
      value = 0;
    }
  }

  void _judge() {
    final d = (value - center[drill]!).abs();
    _hit(d <= perfect ? 1 : d <= good ? .7 : 0);
  }

  void _hit(double v) {
    hits.add(v);
    _wait = switch (drill) { Drill.strength => 1.15, Drill.cardio => .12, Drill.mobility => 1.5 };
  }
}

/// Màn chơi tay: nhân vật ở trên, vùng chạm ở dưới. Trả về điểm 0..1, hoặc null nếu thoát.
class DrillScreen extends StatefulWidget {
  const DrillScreen({super.key, required this.drill, required this.exercise, required this.title, this.scene});
  final Drill drill;
  final String exercise, title;
  final String? scene;

  @override
  State<DrillScreen> createState() => _DrillScreenState();
}

class _DrillScreenState extends State<DrillScreen> with SingleTickerProviderStateMixin {
  late final _g = DrillEngine(widget.drill);
  late final Ticker _ticker = createTicker(_tick);
  late final _e = exerciseOf(widget.exercise);
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  bool _started = false, _left = false;
  int _seen = 0, _wrong = 0;

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .1);
    _last = now;
    final was = _g.waiting;
    _g.tick(dt);
    _frame.value++;
    if (_g.hits.length != _seen) {
      _seen = _g.hits.length;
      final v = _g.hits.last;
      if (context.read<AppStore>().sound) context.read<Beeper>().play(v > 0 ? 'good' : 'miss');
      v > 0 ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
      if (v == 0) _wrong++;
      setState(() {});
    } else if (was && !_g.waiting) {
      setState(() {});
    }
    if (_g.done && !_left) {
      _left = true;
      _ticker.stop();
      Navigator.pop(context, _g.score);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = context.watch<LifeStore>().look, last = _g.hits.lastOrNull;
    // Nhịp nhanh thì vẫn khen chê tới lần bấm sau, chứ không chớp tắt.
    final show = last != null && (_g.waiting || widget.drill == Drill.cardio);
    final miss = show && last == 0, m = _e.mistakes[_wrong % _e.mistakes.length];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)), actions: [
        // Người khó bấm đúng nhịp vẫn chơi được trọn câu chuyện.
        TextButton(onPressed: () => Navigator.pop(context, .55), child: const Text('Skip')),
      ]),
      body: SafeArea(
        child: Narrow(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Column(children: [
              Expanded(
                flex: 5,
                child: LayoutBuilder(
                  builder: (_, box) => Picture(
                    ratio: box.maxWidth / box.maxHeight,
                    room: 58,
                    scene: widget.scene ?? sceneFor(_e.move),
                    border: miss ? AppColors.wrong : AppColors.ink,
                    labels: [
                      Positioned(
                          right: 12, top: 12,
                          child: PaperLabel('${_g.hits.length}/${_g.total}', size: 16)),
                      if (show)
                        Positioned(
                          left: 14, top: 14, right: 90,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(_g.hits.length),
                              tween: Tween(begin: .5, end: 1),
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              builder: (_, k, c) => Transform.scale(scale: k, alignment: Alignment.topLeft, child: c),
                              child: PaperLabel(last == 1 ? 'PERFECT!' : last > 0 ? 'GOOD!' : widget.drill == Drill.cardio ? 'OFF BEAT' : m.title,
                                  size: miss ? 18 : 26, tilt: -.06, color: miss ? AppColors.paper : AppColors.gold, ink: miss ? AppColors.wrong : AppColors.ink),
                            ),
                          ),
                        ),
                    ],
                    child: FigureView(miss && widget.drill != Drill.cardio ? m.move : _e.move,
                        look: look, ring: true, mark: miss && widget.drill != Drill.cardio ? m.spot : null, mood: miss ? -1 : last == 1 ? 1 : 0,
                        playing: _started, speed: widget.drill == Drill.strength ? 1.6 : 1, label: _e.name),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                flex: 3,
                child: !_started
                    ? Panel(
                        child: SizedBox.expand(
                          child: SingleChildScrollView(
                            child: Column(children: [
                              Text(widget.drill.how, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.35)),
                              const SizedBox(height: 6),
                              Text('Form tip: ${_e.cues.first.toLowerCase()}', textAlign: TextAlign.center, style: mutedText),
                              const SizedBox(height: 14),
                              FilledButton(
                                  onPressed: () {
                                    setState(() => _started = true);
                                    _ticker.start();
                                  },
                                  child: const Text('Go!')),
                            ]),
                          ),
                        ),
                      )
                    : Semantics(
                        button: true,
                        label: widget.drill.how,
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (_) => _g.press(),
                          onPointerUp: (_) => _g.release(),
                          onPointerCancel: (_) => _g.release(),
                          child: CustomPaint(size: Size.infinite, painter: _MeterPainter(_g, _frame)),
                        ),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _MeterPainter extends CustomPainter {
  _MeterPainter(this.g, Listenable frame) : super(repaint: frame);
  final DrillEngine g;
  static const _ink = AppColors.ink, _good = Color(0xFF7CC47F), _best = Color(0xFF2F9E5B);

  @override
  void paint(Canvas c, Size s) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = _ink;
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16));
    c.drawRRect(r.shift(const Offset(0, 3)), Paint()..color = _ink);
    c.drawRRect(r, Paint()..color = AppColors.paper);
    c.drawRRect(r, edge);
    final mid = s.center(Offset.zero);
    if (g.drill == Drill.strength) {
      final bar = RRect.fromRectAndRadius(Rect.fromCenter(center: mid, width: s.width - 48, height: 46), const Radius.circular(12));
      double x(double v) => bar.left + bar.width * v;
      c.save();
      c.clipRRect(bar);
      c.drawRRect(bar, Paint()..color = const Color(0xFFF1C9A4));
      c.drawRect(Rect.fromLTRB(x(.5 - g.good), bar.top, x(.5 + g.good), bar.bottom), Paint()..color = _good);
      c.drawRect(Rect.fromLTRB(x(.5 - g.perfect), bar.top, x(.5 + g.perfect), bar.bottom), Paint()..color = _best);
      c.restore();
      c.drawRRect(bar, edge);
      final m = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x(g.value), mid.dy), width: 14, height: 72), const Radius.circular(7));
      c.drawRRect(m, Paint()..color = AppColors.gold);
      c.drawRRect(m, edge);
      return;
    }
    final base = math.min(s.width, s.height) * .5 - 10;
    if (g.drill == Drill.cardio) {
      final r0 = base * .42;
      c.drawCircle(mid, r0, Paint()..color = _best);
      c.drawCircle(mid, r0, edge);
      final v = g.waiting ? 0.0 : g.value;
      final ring = r0 + (base - r0) * (1 - v);
      if (ring > 0) {
        c.drawCircle(mid, ring, Paint()..style = PaintingStyle.stroke..strokeWidth = 11..color = _ink);
        c.drawCircle(mid, ring, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = AppColors.gold);
      }
      return;
    }
    void zone(double from, double to, Color color) => c.drawCircle(mid, base * (from + to) / 2,
        Paint()..style = PaintingStyle.stroke..strokeWidth = base * (to - from)..color = color);
    zone(.82 - g.good, .82 + g.good, _good);
    zone(.82 - g.perfect, .82 + g.perfect, _best);
    final k = math.max(6.0, base * g.value);
    if (g.value > 0) {
      c.drawCircle(mid, k, Paint()..color = const Color(0xFF7CC5D8).withValues(alpha: .75));
      c.drawCircle(mid, k, edge);
    }
    final t = TextPainter(
        text: TextSpan(text: g.waiting ? 'Breathe out' : g.holding ? 'Breathe in' : 'Hold', style: const TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr)
      ..layout();
    t.paint(c, mid - Offset(t.width / 2, t.height / 2));
  }

  @override
  bool shouldRepaint(_MeterPainter o) => true;
}
