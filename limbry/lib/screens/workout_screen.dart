import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Step;
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../game/life.dart';
import '../game/poses.dart';
import '../models/body_today.dart';
import '../models/exercises.dart';
import '../models/muscles.dart';
import '../models/workouts.dart';
import '../services/app_store.dart';
import '../services/beeper.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/muscle_map.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'exercise_screen.dart';
import 'paywall_screen.dart';

void openWorkout(BuildContext context, Workout w, {int? rounds}) {
  if (w.pro && !context.read<PremiumService>().isPremium) {
    openPaywall(context, reason: 'Unlock ${w.name} and every other workout');
    return;
  }
  push(context, WorkoutScreen(w, rounds: rounds));
}

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen(this.workout, {super.key, this.rounds});
  final Workout workout;
  final int? rounds;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  late int _rounds = widget.rounds ?? widget.workout.rounds;

  @override
  Widget build(BuildContext context) {
    final w = widget.workout, s = context.watch<AppStore>(), look = context.watch<LifeStore>().look;
    return Scaffold(
      appBar: AppBar(title: Text(w.name)),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                Text(w.about, style: const TextStyle(fontSize: 18, height: 1.35)),
                const SizedBox(height: 14),
                Panel(
                  child: Row(children: [
                    Expanded(
                        child: Text(
                            '${(w.secondsFor(_rounds) / 60).ceil()} minutes${s.profile.minor ? '' : '\nabout ${s.kcalOf(w, _rounds)} kcal'}',
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.4))),
                    Column(children: [
                      PlusMinus(label: 'rounds', value: '$_rounds', onMinus: _rounds < 2 ? null : () => setState(() => _rounds--), onPlus: _rounds > 5 ? null : () => setState(() => _rounds++)),
                      const Text('rounds', style: mutedText),
                    ]),
                  ]),
                ),
                for (final x in w.steps)
                  Tile(
                      title: exerciseOf(x.id).name,
                      subtitle: '${x.work} s${x.rest > 0 ? ', rest ${x.rest} s' : ''}${exerciseOf(x.id).sides ? ', both sides' : ''}',
                      leading: MoveThumb(exerciseOf(x.id), look: look),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => push(context, ExerciseScreen(exerciseOf(x.id)))),
                if (w.tip.isNotEmpty) Panel(color: AppColors.goldTint, child: Bullet(w.tip, icon: Icons.lightbulb_outline, color: AppColors.ink)),
                const Text('Warm up for a few minutes first. Stop if anything hurts sharply.', textAlign: TextAlign.center, style: mutedText),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                      onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => PlayerScreen(w, _rounds))),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start'))),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Một đoạn của buổi tập: tập hoặc nghỉ.
class Phase {
  const Phase(this.step, this.round, this.seconds, {this.rest = false});
  final Step step;
  final int round, seconds;
  final bool rest;
}

/// [step] của đoạn nghỉ là động tác sắp tới.
List<Phase> phasesOf(Workout w, int rounds) {
  final out = [Phase(w.steps.first, 1, 10, rest: true)];
  for (var r = 1; r <= rounds; r++) {
    for (final (i, s) in w.steps.indexed) {
      out.add(Phase(s, r, s.work));
      final last = i == w.steps.length - 1;
      if (last && r == rounds || s.rest == 0) continue;
      out.add(Phase(last ? w.steps.first : w.steps[i + 1], last ? r + 1 : r, s.rest, rest: true));
    }
  }
  return out;
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen(this.workout, this.rounds, {super.key});
  final Workout workout;
  final int rounds;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final _phases = phasesOf(widget.workout, widget.rounds);
  late final AppLifecycleListener _life;
  late final Beeper _beeper = context.read<Beeper>();
  late final bool _sound = context.read<AppStore>().sound;
  Timer? _timer;
  DateTime _last = DateTime.now();
  int _i = 0;
  double _left = 10, _worked = 0, _spent = 0;
  bool _paused = false, _done = false;

  Phase get _now => _phases[_i];
  double get _total => widget.rounds * widget.workout.steps.fold<int>(0, (s, e) => s + e.work).toDouble();

  @override
  void initState() {
    super.initState();
    _left = _now.seconds.toDouble();
    // Gọi điện hay chuyển app thì tạm dừng, để không bị trôi mất bài.
    _life = AppLifecycleListener(onInactive: () => _setPaused(true));
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    _awake(true);
  }

  void _awake(bool on) => WakelockPlus.toggle(enable: on).catchError((Object _) {});

  @override
  void dispose() {
    _timer?.cancel();
    _life.dispose();
    _awake(false);
    super.dispose();
  }

  void _beep(String n) {
    if (_sound) _beeper.play(n);
  }

  void _setPaused(bool v) {
    if (_done || !mounted || _paused == v) return;
    setState(() => _paused = v);
    _last = DateTime.now();
    _awake(!v);
  }

  void _tick() {
    final t = DateTime.now();
    var dt = t.difference(_last).inMicroseconds / 1e6;
    _last = t;
    if (_paused || _done) return;
    dt = dt.clamp(0, 1); // máy khựng lâu thì không nhảy cóc qua cả hiệp
    final before = _left;
    setState(() {
      _left -= dt;
      _spent += dt;
      if (!_now.rest) _worked += dt;
    });
    for (final n in [3, 2, 1]) {
      if (before > n && _left <= n) _beep('tick');
    }
    if (_sides && before > _now.seconds / 2 && _left <= _now.seconds / 2) {
      _beep('rest');
      HapticFeedback.mediumImpact();
    }
    if (_left <= 0) _go(_i + 1);
  }

  bool get _sides => !_now.rest && exerciseOf(_now.step.id).sides;

  void _go(int i) {
    if (i >= _phases.length) {
      _finish();
      return;
    }
    setState(() {
      _i = i.clamp(0, _phases.length - 1);
      _left = _now.seconds.toDouble();
    });
    _beep(_now.rest ? 'rest' : 'go');
    HapticFeedback.lightImpact();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _beep('done');
    _save();
  }

  void _save() {
    _done = true;
    _awake(false);
    final part = (_worked / _total).clamp(0.0, 1.0);
    final s = context.read<AppStore>(), before = s.planDone;
    // Bấm "Next" bỏ qua gần hết bài thì không tính là xong buổi.
    final body = BodyState(s, s.now);
    s.finishWorkout(widget.workout, widget.rounds, _spent.round(), whole: part >= .6, part: part);
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => DoneScreen(widget.workout, _spent.round(), s.planDone > before, whole: part >= .6, before: body)));
  }

  Future<void> _leave() async {
    _setPaused(true);
    final keep = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('End this workout?'),
        content: Text(_worked >= 60 ? 'You can save the part you did.' : 'You have only just started.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Keep going')),
          TextButton(onPressed: () => Navigator.pop(c, 'drop'), child: const Text('End')),
          if (_worked >= 60) FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Save')),
        ],
      ),
    );
    if (!mounted) return;
    if (keep == 'save') {
      _save();
    } else if (keep == 'drop') {
      _done = true;
      Navigator.pop(context);
    } else {
      _setPaused(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _now, e = exerciseOf(p.step.id), look = context.watch<LifeStore>().look;
    final second = _sides && _left <= p.seconds / 2;
    final sec = _left.ceil().clamp(0, 999);
    final cue = e.cues[((p.seconds - _left) ~/ 7) % e.cues.length];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        body: SafeArea(
          child: Narrow(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Column(children: [
                Row(children: [
                  IconButton(tooltip: 'End workout', onPressed: _leave, icon: const Icon(Icons.close)),
                  Expanded(
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(value: _i / _phases.length, minHeight: 10, color: AppColors.teal, backgroundColor: AppColors.line))),
                  const SizedBox(width: 12),
                  Text('${p.round}/${widget.rounds}', semanticsLabel: 'Round ${p.round} of ${widget.rounds}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                Expanded(
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.ink, width: 2.4)),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        image: DecorationImage(image: AssetImage('assets/images/${sceneFor(e.move)}.webp'), fit: BoxFit.cover, alignment: Alignment.bottomCenter)),
                    child: Stack(fit: StackFit.expand, children: [
                      // Đổi bên thì lật hình cho dễ theo.
                      Padding(
                          padding: const EdgeInsets.only(top: 52),
                          child: Transform.flip(flipX: second, child: FigureView(e.move, look: look, guide: p.rest ? const [] : e.guide, playing: !_paused, label: e.name))),
                      Positioned(left: 12, top: 12, right: 12, child: Align(alignment: Alignment.topLeft, child: PaperLabel(p.rest ? (_i == 0 ? 'Get ready' : 'Rest') : second ? 'Other side' : cue, color: p.rest ? AppColors.gold : AppColors.paper, size: 17, tilt: -.03))),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Text(p.rest ? 'Next: ${e.name}' : e.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Semantics(
                    label: '$sec seconds left',
                    excludeSemantics: true,
                    child: Text('$sec',
                        style: const TextStyle(fontSize: 76, height: 1.1, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()]),
                        textScaler: TextScaler.noScaling)),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  IconButton.outlined(tooltip: 'Previous', iconSize: 30, onPressed: _i == 0 ? null : () => _go(_i - 1), icon: const Icon(Icons.skip_previous)),
                  IconButton.filled(
                      tooltip: _paused ? 'Resume' : 'Pause',
                      iconSize: 44,
                      padding: const EdgeInsets.all(14),
                      onPressed: () => _setPaused(!_paused),
                      icon: Icon(_paused ? Icons.play_arrow : Icons.pause)),
                  IconButton.outlined(tooltip: 'Next', iconSize: 30, onPressed: () => _go(_i + 1), icon: const Icon(Icons.skip_next)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class DoneScreen extends StatelessWidget {
  const DoneScreen(this.workout, this.seconds, this.planMoved, {super.key, this.whole = true, this.before});
  final Workout workout;
  final int seconds;
  final bool planMoved, whole;

  /// Cơ thể sáng tới đâu trước buổi này.
  final BodyState? before;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), look = context.watch<LifeStore>().look;
    final last = s.today.sessions.lastOrNull;
    return Scaffold(
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), children: [
                Picture(scene: 'park', ratio: 1, room: 70, labels: [
                  Positioned(left: 0, right: 0, top: 18, child: Center(child: PaperLabel(whole ? 'PERFECT!' : 'GOOD START!', size: 30, color: AppColors.gold, tilt: -.05))),
                ], child: FigureView(cheer, look: look, mood: 1, label: 'Your character cheers')),
                const SizedBox(height: 18),
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(workout.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    if (last != null) Text(s.profile.minor ? plural(last.minutes, 'minute') : '${plural(last.minutes, 'minute')}, about ${last.kcal} kcal', style: const TextStyle(fontSize: 19)),
                    Text('${s.activeDays(s.now)} of ${s.profile.weekly} training days this week', style: mutedText),
                    if (planMoved) Padding(padding: const EdgeInsets.only(top: 8), child: Bullet('${s.plan!.name}: ${s.planDone} of ${s.plan!.sessions} sessions done', icon: Icons.event_available_outlined)),
                  ]),
                ),
                if (before case final BodyState b) _light(b, BodyState(s, s.now)),
                const Panel(color: AppColors.goldTint, child: Bullet('Your Life Up character gets extra energy and better gains today.', icon: Icons.sports_esports_outlined, color: AppColors.ink)),
                const Panel(child: Bullet('Walk around for two minutes, drink some water, and eat protein within a few hours.', icon: Icons.water_drop_outlined)),
              ]),
            ),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')))),
          ]),
        ),
      ),
    );
  }

  Widget _light(BodyState a, BodyState b) {
    final up = [for (final m in Muscle.values) if ((b.levels[m] ?? 0) > (a.levels[m] ?? 0)) m];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(b.percent > a.percent ? 'Body lit: ${a.percent}% to ${b.percent}%' : 'Body lit: ${b.percent}%', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        AspectRatio(aspectRatio: 1.25, child: BodyMap(levels: b.levels, label: '${b.percent} percent of your body is lit')),
        const SizedBox(height: 10),
        Text(up.isEmpty ? 'This one was for feeling good. Muscles light up with strength work and brisk movement.' : 'Brighter now: ${joinMuscles(up, 6)}.', style: const TextStyle(fontSize: 18, height: 1.35)),
      ]),
    );
  }
}
