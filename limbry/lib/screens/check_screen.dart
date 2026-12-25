import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/exercises.dart';
import '../models/guides.dart';
import '../services/app_store.dart';
import '../services/beeper.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'breath_screen.dart';
import 'progress_screen.dart';

/// Tự kiểm tra thể lực, so với chính mình lần trước.
class CheckScreen extends StatelessWidget {
  const CheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Body check')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            const Text('Test yourself every four weeks. You only compete with your last result.', style: TextStyle(fontSize: 18, height: 1.4)),
            const SizedBox(height: 14),
            for (final c in bodyChecks)
              Tile(
                  title: c.name,
                  subtitle: _sub(c, s.checks[c.id]),
                  leading: IconBox(c.icon),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => push(context, CheckRunScreen(c))),
            const Panel(color: AppColors.wrongTint, child: Bullet('Skip the tests if you are ill, pregnant, have pain or a heart condition. Stop at once if you feel dizzy or get chest pain.', icon: Icons.medical_services_outlined, color: AppColors.wrong)),
          ]),
        ),
      ),
    );
  }

  static String _sub(BodyCheck c, List<(String, int)>? l) {
    if (l == null) return 'Not tried yet';
    final now = l.last.$2, text = 'Last: $now ${c.unit}';
    if (l.length < 2) return text;
    final d = now - l[l.length - 2].$2;
    return d == 0 ? '$text, same as before' : '$text, ${d.abs()} ${d > 0 ? 'more' : 'less'} than before${(d < 0) == c.lowIsGood ? '. Nice!' : ''}';
  }
}

class CheckRunScreen extends StatefulWidget {
  const CheckRunScreen(this.check, {super.key});
  final BodyCheck check;

  @override
  State<CheckRunScreen> createState() => _CheckRunScreenState();
}

class _CheckRunScreenState extends State<CheckRunScreen> {
  late final BodyCheck c = widget.check;
  late int _value = context.read<AppStore>().checks[c.id]?.last.$2 ?? c.start;
  final _watch = Stopwatch(), _beep = Beeper();
  Timer? _timer;

  int get _sec => _watch.elapsed.inSeconds;

  void _start() {
    _watch
      ..reset()
      ..start();
    if (context.read<AppStore>().sound) _beep.play('go');
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (c.seconds != null && _sec >= c.seconds!) _stop();
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  void _stop() {
    _timer?.cancel();
    _watch.stop();
    if (context.read<AppStore>().sound) _beep.play('done');
    setState(() {
      if (c.stopwatch) _value = _sec.clamp(1, c.max);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _beep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), look = context.watch<LifeStore>().look, past = s.checks[c.id] ?? const <(String, int)>[], on = _watch.isRunning;
    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            if (c.move case final String id) ...[
              Picture(scene: sceneFor(exerciseOf(id).move), ratio: 1.5, child: FigureView(exerciseOf(id).move, look: look, label: exerciseOf(id).name)),
              const SizedBox(height: 14),
            ],
            Text(c.how, style: const TextStyle(fontSize: 19, height: 1.4)),
            const SizedBox(height: 16),
            if (c.stopwatch || c.seconds != null)
              Panel(
                child: Column(children: [
                  Text(clock(c.seconds == null ? _sec : (c.seconds! - _sec).clamp(0, c.seconds!)), style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: on ? _stop : _start, icon: Icon(on ? Icons.stop : Icons.play_arrow), label: Text(on ? 'Stop' : 'Start the clock'))),
                ]),
              ),
            Panel(
              child: Column(children: [
                Text('My result in ${c.unit}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                PlusMinus(label: c.unit, value: '$_value', onMinus: on || _value <= 1 ? null : () => setState(() => _value--), onPlus: on || _value >= c.max ? null : () => setState(() => _value++)),
                Slider(value: _value.toDouble(), min: 1, max: c.max.toDouble(), label: '$_value', onChanged: on ? null : (v) => setState(() => _value = v.round())),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: on
                            ? null
                            : () {
                                s.addCheck(c.id, _value);
                                toast(context, 'Saved: $_value ${c.unit}');
                                Navigator.pop(context);
                              },
                        child: const Text('Save result'))),
              ]),
            ),
            if (past.length > 1)
              Panel(child: Chart(values: [for (final p in past.reversed.take(12).toList().reversed) p.$2.toDouble()], labels: [for (final p in past.reversed.take(12).toList().reversed) shortDate(DateTime.parse(p.$1))], unit: c.unit, bars: false)),
          ]),
        ),
      ),
    );
  }
}
