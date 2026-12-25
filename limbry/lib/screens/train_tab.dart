import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Step;
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/exercises.dart';
import '../models/sports.dart';
import '../models/workouts.dart';
import '../services/app_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import '../widgets/profile_form.dart';
import 'actions.dart';
import 'exercise_screen.dart';
import 'paywall_screen.dart';
import 'workout_screen.dart';

class TrainTab extends StatefulWidget {
  const TrainTab({super.key});

  @override
  State<TrainTab> createState() => _TrainTabState();
}

class _TrainTabState extends State<TrainTab> {
  static int _part = 0;
  static Area? _area;

  @override
  Widget build(BuildContext context) => Narrow(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Workouts')),
                  ButtonSegment(value: 1, label: Text('Moves')),
                  ButtonSegment(value: 2, label: Text('Sports')),
                ],
                selected: {_part},
                onSelectionChanged: (v) => setState(() => _part = v.first),
              ),
            ),
          ),
          Expanded(child: switch (_part) { 0 => const _Workouts(), 1 => _moves(context), _ => const _Sports() }),
        ]),
      );

  Widget _moves(BuildContext context) {
    final look = context.watch<LifeStore>().look;
    final list = [for (final e in exercises) if (_area == null || e.area == _area) e];
    return ListView(key: PageStorageKey('moves$_area'), padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      Choices<Area?>(items: const [null, ...Area.values], value: _area, label: (a) => a?.label ?? 'All', onChanged: (a) => setState(() => _area = a)),
      const SizedBox(height: 14),
      for (final e in list)
        Tile(
            title: e.name,
            subtitle: e.area.label,
            leading: MoveThumb(e, look: look, size: 76),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, ExerciseScreen(e))),
    ]);
  }
}

class _Workouts extends StatefulWidget {
  const _Workouts();

  @override
  State<_Workouts> createState() => _WorkoutsState();
}

class _WorkoutsState extends State<_Workouts> {
  static Aim? _aim;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), pro = context.watch<PremiumService>().isPremium, look = context.watch<LifeStore>().look;
    final minor = s.profile.minor;
    return ListView(key: const PageStorageKey('workouts'), padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
      const Heading('4-week plans'),
      for (final p in plans)
        if (!minor || p.id != 'two')
        Tile(
            title: p.name,
            subtitle: p.id == s.planId ? '${s.planDone} of ${p.sessions} sessions done' : null,
            color: p.id == s.planId ? AppColors.goldTint : AppColors.paper,
            leading: IconBox(switch (p.id) { 'zero' => Icons.spa_outlined, 'home' => Icons.home_outlined, 'lean' => Icons.local_fire_department_outlined, 'job' => Icons.work_outline, 'gentleplan' => Icons.self_improvement, 'pushplan' => Icons.fitness_center, 'runplan' => Icons.directions_run, 'allround' => Icons.bolt_outlined, 'noise' => Icons.volume_off_outlined, 'steady' => Icons.balance, _ => Icons.favorite_border },
                color: p.id == 'two' ? AppColors.roseTint : AppColors.tealTint, ink: p.id == 'two' ? AppColors.rose : AppColors.teal),
            trailing: p.pro && !pro ? const ProBadge() : const Icon(Icons.chevron_right),
            onTap: () => push(context, PlanScreen(p))),
      const Heading('Workouts'),
      Choices<Aim?>(items: const [null, ...Aim.values], value: _aim, label: (a) => a?.label ?? 'All', onChanged: (a) => setState(() => _aim = a)),
      const SizedBox(height: 14),
      for (final w in workouts)
        if ((_aim == null || w.aim == _aim) && (!minor || w.id != 'closer'))
        Tile(
            title: w.name,
            subtitle: '${w.minutes} min',
            leading: MoveThumb(exerciseOf(w.steps.first.id), look: look),
            trailing: w.pro && !pro ? const ProBadge() : const Icon(Icons.chevron_right),
            onTap: () => openWorkout(context, w)),
      Heading('My workouts', trailing: pro ? null : const ProBadge()),
      for (final c in s.custom)
        Tile(
            title: c.name,
            subtitle: '${c.workout.minutes} min, ${plural(c.steps.length, 'move')}',
            leading: MoveThumb(exerciseOf(c.steps.first.id), look: look),
            trailing: IconButton(tooltip: 'Edit ${c.name}', icon: const Icon(Icons.edit_outlined), onPressed: () => _build(context, pro, c)),
            onTap: () => pro ? push(context, WorkoutScreen(c.workout)) : openPaywall(context, reason: 'Use your own workouts')),
      OutlinedButton.icon(onPressed: () => _build(context, pro, null), icon: const Icon(Icons.add), label: const Text('Build a workout')),
    ]);
  }

  void _build(BuildContext context, bool pro, CustomWorkout? c) =>
      pro ? push(context, BuilderScreen(old: c)) : openPaywall(context, reason: 'Build your own workouts');
}

class PlanScreen extends StatelessWidget {
  const PlanScreen(this.plan, {super.key});
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), on = s.planId == plan.id, at = on ? s.planDay : null;
    final locked = plan.pro && !context.watch<PremiumService>().isPremium;
    final days = [for (var i = 0; i < plan.days; i++) plan.day(i)];
    return Scaffold(
      appBar: AppBar(title: Text(plan.name)),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                Text(plan.about, style: const TextStyle(fontSize: 18, height: 1.35)),
                const SizedBox(height: 6),
                const Text('Missed a day? Nothing is lost. The next session waits for you.', style: mutedText),
                for (var w = 0; w < 4; w++) ...[
                  Heading('Week ${w + 1}'),
                  Panel(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(children: [
                      for (var d = w * 7; d < w * 7 + 7; d++)
                        ListTile(
                            dense: true,
                            leading: Icon(
                                days[d] == null ? Icons.hotel_outlined : on && (at == null || d < at) ? Icons.check_circle : d == at ? Icons.play_circle : Icons.circle_outlined,
                                color: days[d] == null ? AppColors.muted : AppColors.teal),
                            title: Text(days[d]?.$1.name ?? 'Rest', style: TextStyle(fontSize: 18, fontWeight: d == at ? FontWeight.w800 : FontWeight.w500, color: days[d] == null ? AppColors.muted : AppColors.ink)),
                            trailing: days[d] == null ? null : Text('${(days[d]!.$1.secondsFor(days[d]!.$2) / 60).ceil()} min', style: mutedText),
                            onTap: d == at && !locked ? () => openWorkout(context, days[d]!.$1, rounds: days[d]!.$2) : null),
                    ]),
                  ),
                ],
                if (on) TextButton(onPressed: () => s.startPlan(null), child: const Text('Leave this plan')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: () async {
                      if (locked) return openPaywall(context, reason: 'Unlock the ${plan.name} plan');
                      if (at != null) return openWorkout(context, days[at]!.$1, rounds: days[at]!.$2);
                      if (s.plan != null && !on && s.planDone > 0) {
                        final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                                  title: const Text('Switch plans?'),
                                  content: Text('Your place in ${s.plan!.name} will be lost. Your finished sessions stay in your history.'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Switch')),
                                  ],
                                ));
                        if (ok != true) return;
                      }
                      await s.startPlan(plan.id);
                      if (context.mounted) toast(context, '${plan.name} started. Find your next session on Today.');
                    },
                    child: Text(at != null ? 'Start next session' : on ? 'Start again' : 'Start this plan')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Tự ghép bài tập (PRO).
class BuilderScreen extends StatefulWidget {
  const BuilderScreen({super.key, this.old});
  final CustomWorkout? old;

  @override
  State<BuilderScreen> createState() => _BuilderScreenState();
}

class _BuilderScreenState extends State<BuilderScreen> {
  late final _name = TextEditingController(text: widget.old?.name ?? '');
  late final List<Step> _steps = [...?widget.old?.steps];
  late int _rounds = widget.old?.rounds ?? 2;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final look = context.read<LifeStore>().look;
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => FractionallySizedBox(
        heightFactor: .8,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          for (final e in exercises) Tile(title: e.name, subtitle: e.area.label, leading: MoveThumb(e, look: look), trailing: const Icon(Icons.add), onTap: () => Navigator.pop(c, e.id)),
        ]),
      ),
    );
    if (id != null) setState(() => _steps.add(Step(id, 40, 20)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.old == null ? 'New workout' : 'Edit workout'), actions: [
        if (widget.old != null)
          IconButton(
              tooltip: 'Delete workout',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(title: Text('Delete ${widget.old!.name}?'), actions: [
                          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                        ]));
                if (ok != true) return;
                await s.removeCustom(widget.old!.id);
                if (context.mounted) Navigator.pop(context);
              }),
      ]),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
                TextField(controller: _name, maxLength: 40, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Name', counterText: '')),
                const SizedBox(height: 14),
                Panel(
                    child: Row(children: [
                  const Expanded(child: Text('Rounds', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
                  PlusMinus(label: 'rounds', value: '$_rounds', onMinus: _rounds < 2 ? null : () => setState(() => _rounds--), onPlus: _rounds > 5 ? null : () => setState(() => _rounds++)),
                ])),
                for (final (i, x) in _steps.indexed)
                  Panel(
                    padding: const EdgeInsets.fromLTRB(16, 8, 6, 12),
                    child: Column(children: [
                      Row(children: [
                        Expanded(child: Text(exerciseOf(x.id).name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
                        IconButton(tooltip: 'Move up', icon: const Icon(Icons.arrow_upward), onPressed: i == 0 ? null : () => setState(() => _steps.insert(i - 1, _steps.removeAt(i)))),
                        IconButton(tooltip: 'Remove', icon: const Icon(Icons.close), onPressed: () => setState(() => _steps.removeAt(i))),
                      ]),
                      Wrap(spacing: 14, runSpacing: 6, children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const SizedBox(width: 44, child: Text('Work')),
                          PlusMinus(label: 'work', value: '${x.work} s', onMinus: x.work <= 10 ? null : () => _set(i, x.work - 5, x.rest), onPlus: x.work >= 180 ? null : () => _set(i, x.work + 5, x.rest)),
                        ]),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const SizedBox(width: 44, child: Text('Rest')),
                          PlusMinus(label: 'rest', value: '${x.rest} s', onMinus: x.rest <= 0 ? null : () => _set(i, x.work, x.rest - 5), onPlus: x.rest >= 120 ? null : () => _set(i, x.work, x.rest + 5)),
                        ]),
                      ]),
                    ]),
                  ),
                if (_steps.length < 20) OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add a move')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: _steps.isEmpty
                          ? null
                          : () async {
                              final n = _name.text.trim();
                              await s.addCustom(CustomWorkout(widget.old?.id ?? 'my${s.now.microsecondsSinceEpoch}', n.isEmpty ? 'My workout' : n, _steps, _rounds));
                              if (context.mounted) Navigator.pop(context);
                            },
                      child: const Text('Save'))),
            ),
          ]),
        ),
      ),
    );
  }

  void _set(int i, int work, int rest) => setState(() => _steps[i] = Step(_steps[i].id, work, math.max(0, rest)));
}

class _Sports extends StatelessWidget {
  const _Sports();

  @override
  Widget build(BuildContext context) => ListView(key: const PageStorageKey('sports'), padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        for (final x in sports)
          Tile(title: x.name, leading: IconBox(x.icon), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, SportScreen(x))),
      ]);
}

class SportScreen extends StatelessWidget {
  const SportScreen(this.sport, {super.key});
  final Sport sport;

  @override
  Widget build(BuildContext context) {
    final x = sport, pro = context.watch<PremiumService>().isPremium, look = context.watch<LifeStore>().look;
    final f = x.figure == null ? null : exerciseOf(x.figure!);
    Widget list(String t, List<String> l, IconData i, Color c) => Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final s in l) Bullet(s, icon: i, color: c),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(x.name)),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                if (f != null) ...[
                  Picture(scene: sceneFor(f.move), ratio: 1.5, child: FigureView(f.move, look: look, guide: f.guide, label: 'Right way to do ${f.name}')),
                  TextButton(onPressed: () => push(context, ExerciseScreen(f)), child: Text('Right and wrong: ${f.name.toLowerCase()}')),
                ],
                Text(x.about, style: const TextStyle(fontSize: 19, height: 1.35)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 6, children: [for (final g in x.good) Chip(label: Text(g))]),
                const SizedBox(height: 14),
                list('Do it right', x.right, Icons.check, AppColors.right),
                Fold.list('Avoid', x.wrong, icon: Icons.block, mark: Icons.close, color: AppColors.wrong),
                Panel(
                  onTap: pro ? null : () => openPaywall(context, reason: 'Get the 4-week ${x.name.toLowerCase()} plan'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [const Expanded(child: Text('Your first 4 weeks', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))), if (!pro) const ProBadge()]),
                    const SizedBox(height: 6),
                    // Tuần đầu ai cũng xem được.
                    for (final (i, p) in x.plan.indexed) if (pro || i == 0) Bullet('Week ${i + 1}: $p', icon: Icons.event_outlined),
                    if (!pro) const Text('Weeks 2 to 4 are in PRO', style: mutedText),
                  ]),
                ),
                Panel(
                  child: Column(children: [
                    Bullet('Gear: ${x.gear.toLowerCase()}', icon: Icons.checkroom_outlined),
                    Bullet(x.care, icon: Icons.health_and_safety_outlined),
                  ]),
                ),
                const Heading('Moves that help'),
                for (final id in x.moves)
                  Tile(title: exerciseOf(id).name, leading: MoveThumb(exerciseOf(id), look: look), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, ExerciseScreen(exerciseOf(id)))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => _log(context), icon: const Icon(Icons.add), label: const Text('Log a session'))),
            ),
          ]),
        ),
      ),
    );
  }

  void _log(BuildContext context) {
    final s = context.read<AppStore>();
    var min = 30.0;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              NumberRow(label: sport.name, text: '${min.round()} min', value: min, min: 5, max: 180, step: 5, onChanged: (v) => set(() => min = v)),
              if (!s.profile.minor) Text('About ${s.kcalFor(sport.met, min)} kcal', style: mutedText),
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () {
                        s.addSession(Session(sport.id, sport.name, min.round(), s.kcalFor(sport.met, min)));
                        Navigator.pop(c);
                        toast(context, '${sport.name} saved. Well done!');
                      },
                      child: const Text('Save to today'))),
            ]),
          ),
        ),
      ),
    );
  }
}
