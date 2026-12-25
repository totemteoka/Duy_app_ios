import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/aches.dart';
import '../models/exercises.dart';
import '../models/workouts.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'exercise_screen.dart';
import 'workout_screen.dart';

class AchesScreen extends StatelessWidget {
  const AchesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Aches and stiffness')),
        body: SafeArea(
          child: Narrow(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              const Panel(color: AppColors.wrongTint, child: Bullet('Chest pain, sudden weakness, trouble breathing or an injury after an accident: call emergency services, not an app.', icon: Icons.medical_services_outlined, color: AppColors.wrong)),
              for (final a in aches) Tile(title: a.name, leading: MoveThumb(exerciseOf(a.now.first.id), look: context.watch<LifeStore>().look, size: 52), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, AcheScreen(a))),
            ]),
          ),
        ),
      );
}

class AcheScreen extends StatelessWidget {
  const AcheScreen(this.ache, {super.key});
  final Ache ache;

  @override
  Widget build(BuildContext context) {
    final a = ache;
    return Scaffold(
      appBar: AppBar(title: Text(a.name)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Text(a.feel, style: const TextStyle(fontSize: 19, height: 1.4)),
            const SizedBox(height: 14),
            Panel(color: AppColors.wrongTint, child: Bullet(a.doctor, icon: Icons.medical_services_outlined, color: AppColors.wrong)),
            Fold.list('Do this today', a.today, icon: Icons.today_outlined, open: true),
            WorkoutCard(a.ease, title: 'Ease it now'),
            Fold.list('Better to pause', a.pause, icon: Icons.pause_circle_outline),
            Fold.list('Where it comes from', a.often, icon: Icons.help_outline),
            WorkoutCard(a.strong, title: 'Later: build it up'),
            Tile(title: a.source.$1, leading: const IconBox(Icons.link, size: 40), trailing: const Icon(Icons.open_in_new), onTap: () => openLink(context, a.source.$2)),
            const Text('General information. We cannot tell you what causes your pain. A doctor or physiotherapist can.', style: mutedText),
          ]),
        ),
      ),
    );
  }
}

/// Thẻ một buổi ngắn: nói làm gì, xem từng động tác, bấm là tập.
class WorkoutCard extends StatelessWidget {
  const WorkoutCard(this.workout, {super.key, required this.title});
  final Workout workout;
  final String title;

  @override
  Widget build(BuildContext context) {
    final look = context.watch<LifeStore>().look, w = workout;
    return Panel(
      color: AppColors.goldTint,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        const SizedBox(height: 8),
        MoveStrip({for (final x in w.steps) x.id}, look: look, onTap: (e) => push(context, ExerciseScreen(e))),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: () => openWorkout(context, w), icon: const Icon(Icons.play_arrow), label: Text(plural(w.minutes, 'minute'))),
      ]),
    );
  }
}
