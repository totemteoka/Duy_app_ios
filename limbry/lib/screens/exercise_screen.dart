import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/exercises.dart';
import '../models/muscles.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/muscle_map.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'muscle_screen.dart';

/// Chi tiết một động tác: đúng trước, rồi từng lỗi đặt cạnh bản đúng.
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen(this.exercise, {super.key, this.mistake});
  final Exercise exercise;
  final int? mistake;

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  late int? _bad = widget.mistake;
  bool _slow = false, _play = true, _muscles = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.exercise, look = context.watch<LifeStore>().look, scene = sceneFor(e.move), w = workOf(e.id);
    final speed = _slow ? .4 : 1.0, m = _bad == null ? null : e.mistakes[_bad!];
    return Scaffold(
      appBar: AppBar(title: Text(e.name)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            if (m == null)
              Picture(
                  scene: scene,
                  ratio: 1.3,
                  room: 20,
                  border: AppColors.right,
                  labels: const [Positioned(left: 12, top: 12, child: _Verdict(true))],
                  child: FigureView(e.move, look: look, guide: _muscles ? const [] : e.guide, speed: speed, playing: _play, work: _muscles ? w : null, label: 'Right way to do ${e.name}'))
            else
              Row(children: [
                Expanded(child: Picture(scene: scene, ratio: .82, border: AppColors.right, labels: const [Positioned(left: 8, top: 8, child: _Verdict(true))], child: FigureView(e.move, look: look, guide: e.guide, speed: speed, playing: _play, label: 'Right way'))),
                const SizedBox(width: 10),
                Expanded(child: Picture(scene: scene, ratio: .82, border: AppColors.wrong, labels: const [Positioned(left: 8, top: 8, child: _Verdict(false))], child: FigureView(m.move, look: look, mark: m.spot, speed: speed, playing: _play, label: 'Wrong: ${m.title}'))),
              ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              IconButton.outlined(tooltip: _play ? 'Pause' : 'Play', onPressed: () => setState(() => _play = !_play), icon: Icon(_play ? Icons.pause : Icons.play_arrow)),
              FilterChip(label: const Text('Slow motion'), selected: _slow, onSelected: (v) => setState(() => _slow = v)),
              if (m == null) FilterChip(label: const Text('Show muscles'), selected: _muscles, onSelected: (v) => setState(() => _muscles = v)),
              if (m != null) TextButton(onPressed: () => setState(() => _bad = null), child: const Text('Only the right way')),
            ]),
            if (m != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Bullet(m.feel, icon: Icons.sentiment_dissatisfied, color: AppColors.wrong),
                    Bullet(m.fix, icon: Icons.check_circle, color: AppColors.right),
                  ]),
                ),
              ),
            const Heading('Common mistakes'),
            for (final (i, x) in e.mistakes.indexed)
              Tile(
                  title: x.title,
                  color: i == _bad ? AppColors.goldTint : AppColors.paper,
                  leading: const Icon(Icons.close, color: AppColors.wrong, size: 28),
                  trailing: const Icon(Icons.compare_arrows),
                  onTap: () {
                    setState(() => _bad = i);
                    PrimaryScrollController.maybeOf(context)?.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                  }),
            const SizedBox(height: 4),
            Panel(child: Column(children: [for (final c in e.cues) Bullet(c, icon: Icons.check, color: AppColors.right)])),
            Fold('Step by step', icon: Icons.format_list_numbered, children: [
              for (final (i, s) in e.steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 28, child: Text('${i + 1}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.teal))),
                    Expanded(child: Text(s, style: const TextStyle(fontSize: 18, height: 1.35))),
                  ]),
                ),
            ]),
            Fold('Easier or harder', icon: Icons.tune, children: [_fact('Easier', e.easier), _fact('Harder', e.harder), _fact('Needs', e.gear)]),
            Fold('Why do it', icon: Icons.lightbulb_outline, children: [
              Bullet(e.why),
              Bullet(w.note),
              Bullet(e.view == 'front' ? 'Checking yourself? Film this one from the front.' : 'Checking yourself? Film this one from the side.'),
            ]),
            _musclePanel(w),
          ]),
        ),
      ),
    );
  }

  Widget _musclePanel(MuscleWork w) {
    final (main, help) = muscleColors(w.stretch);
    Widget group(String title, List<Muscle> list, Color color) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final m in list) ActionChip(backgroundColor: color, label: Text(m.label), onPressed: () => push(context, MuscleScreen(m))),
            ]),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Heading(w.stretch ? 'What it stretches' : 'Muscles at work'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(aspectRatio: 1.25, child: BodyMap(main: w.main, help: w.help, stretch: w.stretch, onTap: (m) => push(context, MuscleScreen(m)), label: 'Main: ${w.main.map((m) => m.label).join(', ')}')),
          group(w.stretch ? 'You should feel the stretch here' : 'You should feel it here', w.main, main),
          if (w.help.isNotEmpty) group(w.stretch ? 'Also a little' : 'Helpers', w.help, help),
        ]),
      ),
    ]);
  }

  Widget _fact(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 66, child: Text(k, style: const TextStyle(fontWeight: FontWeight.w800))),
          Expanded(child: Text(v, style: const TextStyle(height: 1.35))),
        ]),
      );
}

class _Verdict extends StatelessWidget {
  const _Verdict(this.ok);
  final bool ok;

  @override
  Widget build(BuildContext context) => PaperLabel(ok ? 'Right' : 'Wrong',
      icon: ok ? Icons.check : Icons.close, color: ok ? AppColors.right : AppColors.wrong, ink: Colors.white, tilt: -.04);
}
