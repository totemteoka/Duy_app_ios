import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/guides.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'actions.dart';

class BreathScreen extends StatelessWidget {
  const BreathScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Breathe')),
        body: SafeArea(
          child: Narrow(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              const Text('Sit or lie down comfortably and let your belly rise and fall. If you feel dizzy, breathe normally.', style: TextStyle(fontSize: 18, height: 1.4)),
              const SizedBox(height: 14),
              for (final b in breathStyles)
                Tile(
                    title: b.name,
                    subtitle: '${b.about}\n${plural(b.minutes, 'minute')}',
                    leading: IconBox(b.icon, color: const Color(0xFFDCEBF7), ink: const Color(0xFF2B6CA8)),
                    trailing: const Icon(Icons.play_arrow),
                    onTap: () => push(context, BreathPlayer(b))),
            ]),
          ),
        ),
      );
}

/// Bong bóng phồng xẹp theo nhịp thở.
class BreathPlayer extends StatefulWidget {
  const BreathPlayer(this.style, {super.key});
  final BreathStyle style;

  @override
  State<BreathPlayer> createState() => _BreathPlayerState();
}

class _BreathPlayerState extends State<BreathPlayer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  double _base = 0;
  bool _run = true, _done = false;

  int get _round => widget.style.beats.fold(0, (s, b) => s + b.$2);

  /// Làm tròn lên cho trọn vòng thở cuối.
  late final int _total = (widget.style.minutes * 60 / _round).ceil() * _round;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _time.value = _base + d.inMicroseconds / 1e6;
      if (_time.value >= _total && !_done) _finish();
    })
      ..start();
    WakelockPlus.enable().catchError((_) {});
  }

  void _finish() {
    _ticker.stop();
    setState(() => _done = true);
    context.read<AppStore>().breathed();
  }

  void _toggle() => setState(() {
        _run = !_run;
        if (_run) {
          _ticker.start();
        } else {
          _base = _time.value;
          _ticker.stop();
        }
      });

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  /// (chữ, giây còn lại của nhịp, độ to 0..1)
  (String, int, double) _at(double t) {
    final beats = widget.style.beats;
    var x = t % _round, from = beats.last.$3;
    for (final (text, sec, size) in beats) {
      if (x < sec) return (text, (sec - x).ceil(), from + (size - from) * Curves.easeInOut.transform(x / sec));
      x -= sec;
      from = size;
    }
    return (beats.first.$1, beats.first.$2, 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.style.name), leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
        body: SafeArea(
          child: Narrow(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(children: [
                Expanded(
                  child: ValueListenableBuilder(
                    valueListenable: _time,
                    builder: (_, t, _) {
                      final (text, left, size) = _done ? ('Well done', 0, .55) : _at(t);
                      return Column(children: [
                        Expanded(
                          child: LayoutBuilder(builder: (_, box) {
                            final d = box.biggest.shortestSide * (.45 + .5 * size);
                            return Center(
                              child: Container(
                                width: d, height: d,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: const Color(0xFF9ED0E6), shape: BoxShape.circle, border: Border.all(color: AppColors.ink, width: 4)),
                                child: _done
                                    ? const Icon(Icons.check, size: 64)
                                    : ExcludeSemantics(child: Text('$left', textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w900))),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 16),
                        Semantics(liveRegion: true, child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900))),
                        const SizedBox(height: 6),
                        Text(_done ? 'Notice how your shoulders feel now.' : '${clock((_total - t).ceil().clamp(0, _total))} left', textAlign: TextAlign.center, style: mutedText.copyWith(fontSize: 18)),
                        const SizedBox(height: 20),
                      ]);
                    },
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: _done
                      ? FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))
                      : FilledButton.icon(onPressed: _toggle, icon: Icon(_run ? Icons.pause : Icons.play_arrow), label: Text(_run ? 'Pause' : 'Go on')),
                ),
              ]),
            ),
          ),
        ),
      );
}

String clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
