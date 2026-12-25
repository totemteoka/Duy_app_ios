import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/exercises.dart';
import '../models/muscles.dart';
import '../theme.dart';
import '../widgets/muscle_map.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'exercise_screen.dart';

/// Chạm vào người hoặc chọn tên để mở một nhóm cơ.
class MuscleMapScreen extends StatelessWidget {
  const MuscleMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Muscle m) => push(context, MuscleScreen(m));
    return Scaffold(
      appBar: AppBar(title: const Text('Muscle map')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            const Text('Tap a muscle to see what it does and how to train it.', style: TextStyle(fontSize: 18, height: 1.4)),
            const SizedBox(height: 12),
            Panel(
              child: Column(children: [
                AspectRatio(aspectRatio: .92, child: BodyMap(onTap: open, label: 'Body map, front and back. All muscles are also listed below.')),
                const Row(children: [
                  Expanded(child: Text('Front', textAlign: TextAlign.center, style: mutedText)),
                  Expanded(child: Text('Back', textAlign: TextAlign.center, style: mutedText)),
                ]),
              ]),
            ),
            const Heading('All muscles'),
            for (final m in Muscle.values)
              Tile(title: m.label, trailing: const Icon(Icons.chevron_right), onTap: () => open(m)),
          ]),
        ),
      ),
    );
  }
}

class MuscleScreen extends StatelessWidget {
  const MuscleScreen(this.muscle, {super.key});
  final Muscle muscle;

  @override
  Widget build(BuildContext context) {
    final look = context.watch<LifeStore>().look;
    List<Exercise> pick(bool Function(MuscleWork) test) => [for (final e in exercises) if (test(workOf(e.id))) e];
    final sections = [
      ('Main work', pick((w) => !w.stretch && w.main.contains(muscle))),
      ('Helps in', pick((w) => !w.stretch && w.help.contains(muscle))),
      ('Stretch it', pick((w) => w.stretch && (w.main.contains(muscle) || w.help.contains(muscle)))),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(muscle.label)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Panel(child: AspectRatio(aspectRatio: 1.15, child: BodyMap(main: [muscle], label: 'Where your ${muscle.label.toLowerCase()} are'))),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(muscle.job, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.35)),
                const SizedBox(height: 8),
                Bullet('In daily life: ${muscle.daily}', icon: Icons.wb_sunny_outlined),
                Text('Doctors say: ${muscle.latin}', style: mutedText),
              ]),
            ),
            for (final (title, list) in sections)
              if (list.isNotEmpty) ...[
                Heading(title),
                for (final e in list)
                  Tile(title: e.name, leading: MoveThumb(e, look: look), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, ExerciseScreen(e))),
              ],
            const Heading('Source and further reading'),
            Tile(title: Muscle.source.$1, leading: const IconBox(Icons.link, size: 40), trailing: const Icon(Icons.open_in_new), onTap: () => openLink(context, Muscle.source.$2)),
          ]),
        ),
      ),
    );
  }
}
