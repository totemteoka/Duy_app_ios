import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/guides.dart';
import '../models/paths.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'breath_screen.dart';
import 'learn_screen.dart';
import 'workout_screen.dart';

class PathsScreen extends StatelessWidget {
  const PathsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('7-day paths')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            const Text('Pick one goal. Each day has something short to read, to move or to try, usually under 15 minutes.', style: TextStyle(fontSize: 18, height: 1.4)),
            const SizedBox(height: 14),
            for (final p in pathsFor(s.profile.minor))
              Tile(
                  title: p.name,
                  color: s.pathId == p.id ? AppColors.goldTint : AppColors.paper,
                  leading: IconBox(p.icon, color: p.adult ? AppColors.roseTint : AppColors.tealTint, ink: p.adult ? AppColors.rose : AppColors.teal),
                  trailing: switch (s.pathDaysDone(p)) {
                    7 => const Icon(Icons.check_circle, color: AppColors.teal, semanticLabel: 'Finished'),
                    0 => const Icon(Icons.chevron_right),
                    final int n => Text('$n of 7', style: const TextStyle(fontWeight: FontWeight.w800)),
                  },
                  onTap: () => push(context, PathScreen(p))),
          ]),
        ),
      ),
    );
  }
}

class PathScreen extends StatelessWidget {
  const PathScreen(this.path, {super.key});
  final LearnPath path;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), on = s.pathId == path.id, next = s.pathNext(path);
    return Scaffold(
      appBar: AppBar(title: Text(path.name)),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
                Text(path.about, style: const TextStyle(fontSize: 18, height: 1.4)),
                const SizedBox(height: 4),
                const SizedBox(height: 14),
                if (path.care case final String c) Panel(color: AppColors.wrongTint, child: Bullet(c, icon: Icons.medical_services_outlined, color: AppColors.wrong)),
                if (next == null) const Panel(color: AppColors.goldTint, child: Bullet('Seven days done. Keep the parts you liked and make them a habit.', icon: Icons.emoji_events_outlined, color: AppColors.ink)),
                for (var d = 0; d < path.days.length; d++) _DayPanel(path, d, open: d == next && on),
                if (on || s.pathDaysDone(path) > 0) TextButton(onPressed: () => _reset(context, s), child: const Text('Start this path over')),
                if (on) TextButton(onPressed: () => s.startPath(null), child: const Text('Leave this path')),
              ]),
            ),
            if (!on && next != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: () {
                          s.startPath(path.id);
                          toast(context, '${path.name} started. You will find it on Today.');
                        },
                        child: Text(next == 0 ? 'Start this path' : 'Go on with this path'))),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _reset(BuildContext context, AppStore s) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Start over?'),
              content: const Text('The ticks of this path will be cleared. Your training history stays.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Start over')),
              ],
            ));
    if (ok == true) await s.restartPath(path.id);
  }
}

class _DayPanel extends StatelessWidget {
  const _DayPanel(this.path, this.d, {required this.open});
  final LearnPath path;
  final int d;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), day = path.days[d], done = s.pathDayDone(path, d);
    return Panel(
      color: open ? AppColors.goldTint : AppColors.paper,
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Ngày đang tới thì mở sẵn; đổi ngày thì dựng lại để tự gập ngày cũ.
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: ValueKey('${path.id}$d$open'),
          initiallyExpanded: open,
          leading: Icon(done ? Icons.check_circle : open ? Icons.play_circle : Icons.circle_outlined, color: AppColors.teal, semanticLabel: done ? 'Done' : null),
          title: Text('Day ${d + 1}', style: mutedText),
          subtitle: Text(day.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.ink)),
          children: [for (final t in day.tasks) PathTaskRow(path, d, t)],
        ),
      ),
    );
  }
}

/// Một việc trong ngày: ô vuông để đánh dấu, chạm vào chữ để mở.
class PathTaskRow extends StatelessWidget {
  const PathTaskRow(this.path, this.d, this.task, {super.key});
  final LearnPath path;
  final int d;
  final Task task;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), day = path.days[d], done = s.taskDone(path.id, d, task);
    void toggle() => s.toggleTask(path.id, d, task);
    final (icon, text, open) = switch (task) {
      Task.read => (Icons.menu_book_outlined, 'Read: ${guideOf(day.read!).title}', () {
          if (!done) toggle();
          push(context, GuideScreen(guideOf(day.read!)));
        }),
      Task.move => (Icons.directions_run, 'Move: ${path.workout(d).minutes} min', () => push(context, WorkoutScreen(path.workout(d)))),
      Task.breathe => (Icons.air, 'Breathe: ${breathStyles[day.breath!].name}, ${breathStyles[day.breath!].minutes} min', () async {
          final before = s.breaths;
          await push(context, BreathPlayer(breathStyles[day.breath!]));
          if (s.breaths > before && !s.taskDone(path.id, d, task)) toggle();
        }),
      Task.act => (Icons.lightbulb_outline, day.act, toggle),
    };
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 6, right: 14),
      leading: Checkbox(value: done, semanticLabel: text, onChanged: (_) => toggle()),
      title: Text(text, style: const TextStyle(fontSize: 18, height: 1.3)),
      trailing: Icon(task == Task.act ? icon : Icons.chevron_right),
      onTap: open,
    );
  }
}
