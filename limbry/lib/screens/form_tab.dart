import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/exercises.dart';
import '../models/pose.dart';
import '../services/app_store.dart';
import '../services/beeper.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import 'aches_screen.dart';
import 'actions.dart';
import 'exercise_screen.dart';

const spotNames = {
  Spot.neck: 'Neck', Spot.shoulder: 'Shoulders', Spot.elbow: 'Elbows', Spot.wrist: 'Wrists', Spot.back: 'Back',
  Spot.hip: 'Hips', Spot.knee: 'Knees', Spot.foot: 'Feet & shins',
};

/// Mọi lỗi liên quan tới một bộ phận.
List<(Exercise, int)> mistakesAt(Spot s) => [
      for (final e in exercises)
        for (final (i, m) in e.mistakes.indexed)
          if (m.spot == s) (e, i),
    ];

class FormTab extends StatefulWidget {
  const FormTab({super.key});

  @override
  State<FormTab> createState() => _FormTabState();
}

class _FormTabState extends State<FormTab> {
  static Spot? _spot;

  @override
  Widget build(BuildContext context) {
    final look = context.watch<LifeStore>().look, best = context.watch<AppStore>().bestQuiz;
    final squat = exerciseOf('squat'), bad = squat.mistakes.first;
    return Narrow(
      child: ListView(key: const PageStorageKey('form'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Semantics(header: true, child: const Text('Fix my form', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => push(context, ExerciseScreen(squat, mistake: 0)),
          child: Row(children: [
            Expanded(child: Picture(scene: 'park', ratio: .85, border: AppColors.right, labels: const [Positioned(left: 8, top: 8, child: PaperLabel('Right', icon: Icons.check, color: AppColors.right, ink: Colors.white, tilt: -.04))], child: FigureView(squat.move, look: look, guide: squat.guide, label: 'Squat, right way'))),
            const SizedBox(width: 10),
            Expanded(child: Picture(scene: 'park', ratio: .85, border: AppColors.wrong, labels: const [Positioned(left: 8, top: 8, child: PaperLabel('Wrong', icon: Icons.close, color: AppColors.wrong, ink: Colors.white, tilt: .04))], child: FigureView(bad.move, look: look, mark: bad.spot, label: 'Squat, wrong: ${bad.title}'))),
          ]),
        ),
        const SizedBox(height: 18),
        Tile(
            title: 'Spot the mistake',
            subtitle: best > 0 ? 'Best score: $best of 10' : null,
            leading: const IconBox(Icons.quiz_outlined, color: AppColors.goldTint, ink: AppColors.ink),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, const QuizScreen())),
        Tile(
            title: 'Film yourself',
            leading: const IconBox(Icons.videocam_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, const FilmScreen())),
        Tile(
            title: 'Aches and stiffness',
            leading: const IconBox(Icons.healing_outlined, color: AppColors.roseTint, ink: AppColors.rose),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, const AchesScreen())),
        const Heading('Where do you feel it?'),
        const Text('Pick a body part. We show the mistakes that often bother it.', style: mutedText),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final s in Spot.values)
            if (mistakesAt(s).isNotEmpty) ChoiceChip(label: Text(spotNames[s]!), selected: _spot == s, onSelected: (on) => setState(() => _spot = on ? s : null)),
        ]),
        const SizedBox(height: 14),
        if (_spot case final Spot s) ...[
          const Panel(
            color: AppColors.wrongTint,
            child: Bullet('See a doctor, not an app, if pain is sharp, wakes you at night, lasts more than two weeks, or comes with swelling, numbness, weakness, fever, or a fall. Chest pain is an emergency.',
                icon: Icons.medical_services_outlined, color: AppColors.wrong),
          ),
          for (final (e, i) in mistakesAt(s))
            Panel(
              onTap: () => push(context, ExerciseScreen(e, mistake: i)),
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 92, height: 92, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: ColoredBox(color: const Color(0xFFCFE3AE), child: ExcludeSemantics(child: FigureView(e.mistakes[i].move, look: look, mark: s, still: true))))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.name, style: mutedText),
                  Text(e.mistakes[i].title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(e.mistakes[i].fix, style: const TextStyle(height: 1.35)),
                ])),
              ]),
            ),
        ] else ...[
          const Heading('Every day, not only in training'),
          for (final id in const ['desk', 'phone', 'liftbox', 'hinge', 'carry', 'sitstand'])
            Tile(title: exerciseOf(id).name, leading: MoveThumb(exerciseOf(id), look: look, size: 76), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, ExerciseScreen(exerciseOf(id)))),
        ],
      ]),
    );
  }
}

class FilmScreen extends StatefulWidget {
  const FilmScreen({super.key});

  @override
  State<FilmScreen> createState() => _FilmScreenState();
}

class _FilmScreenState extends State<FilmScreen> {
  final _on = <int>{};
  static const _checks = [
    'My whole body is in the picture, head to feet',
    'My back keeps the same shape from start to end',
    'My knees point the same way as my toes',
    'My heels stay down when they should',
    'My head stays in line with my back',
    'I go down as slowly as I come up',
    'The last rep looks like the first',
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Film yourself')),
        body: SafeArea(
          child: Narrow(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              const Panel(
                child: Column(children: [
                  Bullet('Lean your phone on something at hip height, about 3 metres away.', icon: Icons.looks_one_outlined),
                  Bullet('Film 5 reps from the side. For knees, film from the front.', icon: Icons.looks_two_outlined),
                  Bullet('Open the same move in Limbry and compare them side by side.', icon: Icons.looks_3_outlined),
                ]),
              ),
              const Text('Use your normal camera app. Limbry never sees the video.', style: mutedText),
              const Heading('Watch it and check'),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  for (final (i, t) in _checks.indexed)
                    CheckboxListTile(controlAffinity: ListTileControlAffinity.leading, title: Text(t), value: _on.contains(i), onChanged: (v) => setState(() => v! ? _on.add(i) : _on.remove(i))),
                ]),
              ),
              Panel(
                  color: AppColors.goldTint,
                  child: Bullet(
                      _on.length == _checks.length ? 'Everything looks good. You can add a rep or a little weight.' : 'Fix one thing at a time. Use a lighter or easier version until it looks right.',
                      icon: Icons.lightbulb_outline, color: AppColors.ink)),
            ]),
          ),
        ),
      );
}

/// Đố vui: động tác này đúng, hay sai ở đâu?
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, this.random});
  final math.Random? random;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _Question {
  _Question(this.e, this.bad, this.options);
  final Exercise e;

  /// Số thứ tự lỗi đang diễn, null là làm đúng.
  final int? bad;
  final List<String> options;
  static const fine = 'Looks right to me';
  String get answer => bad == null ? fine : e.mistakes[bad!].title;
}

class _QuizScreenState extends State<QuizScreen> {
  late List<_Question> _all;
  int _i = 0, _score = 0;
  String? _picked;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final r = widget.random ?? math.Random();
    final pool = [...exercises]..shuffle(r);
    _all = [
      for (final e in pool.take(10))
        _Question(e, r.nextInt(3) == 0 ? null : r.nextInt(e.mistakes.length), [_Question.fine, for (final m in e.mistakes) m.title]),
    ];
    _i = _score = 0;
    _picked = null;
  }

  void _pick(String o) {
    if (_picked != null) return;
    final ok = o == _all[_i].answer;
    if (context.read<AppStore>().sound) context.read<Beeper>().play(ok ? 'good' : 'miss');
    setState(() {
      _picked = o;
      if (ok) _score++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final look = context.watch<LifeStore>().look;
    if (_i >= _all.length) {
      return Scaffold(
        appBar: AppBar(title: const Text('Spot the mistake')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PaperLabel('$_score of ${_all.length}', size: 40, color: AppColors.gold, tilt: -.04),
              const SizedBox(height: 24),
              Text(_score >= 8 ? 'You have a coach\'s eye.' : _score >= 5 ? 'Good eye. A few more rounds and you will see everything.' : 'These are hard to see at first. Open a few moves and compare them.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.4)),
              const SizedBox(height: 24),
              FilledButton(onPressed: () => setState(_deal), child: const Text('Play again')),
            ]),
          ),
        ),
      );
    }
    final q = _all[_i], m = q.bad == null ? null : q.e.mistakes[q.bad!], done = _picked != null, ok = _picked == q.answer;
    return Scaffold(
      appBar: AppBar(title: Text('Move ${_i + 1} of ${_all.length}')),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: [
                Picture(
                    scene: sceneFor(q.e.move),
                    ratio: 1.35,
                    labels: [if (done) Positioned(left: 12, top: 12, child: PaperLabel(ok ? 'PERFECT!' : 'Not quite', size: 20, tilt: -.05, color: ok ? AppColors.gold : AppColors.paper))],
                    child: FigureView(m?.move ?? q.e.move, look: look, mark: done ? m?.spot : null, guide: done && m == null ? q.e.guide : const [], mood: 0, label: '${q.e.name}. Is this right?')),
                Heading(q.e.name),
                for (final o in q.options)
                  Panel(
                    color: !done ? AppColors.paper : o == q.answer ? AppColors.rightTint : o == _picked ? AppColors.wrongTint : AppColors.paper,
                    onTap: done ? null : () => _pick(o),
                    child: Row(children: [
                      Expanded(child: Text(o, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
                      if (done && o == q.answer) const Icon(Icons.check_circle, color: AppColors.right) else if (done && o == _picked) const Icon(Icons.cancel, color: AppColors.wrong),
                    ]),
                  ),
                if (done) Bullet(m == null ? q.e.cues.join('. ') : m.fix, icon: Icons.lightbulb_outline),
              ]),
            ),
            if (done)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: () {
                          setState(() {
                            _i++;
                            _picked = null;
                          });
                          if (_i >= _all.length) context.read<AppStore>().scored(_score);
                        },
                        child: Text(_i + 1 < _all.length ? 'Next' : 'See my score'))),
              ),
          ]),
        ),
      ),
    );
  }
}
