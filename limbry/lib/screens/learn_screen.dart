import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/guides.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'exercise_screen.dart';
import 'guide_quiz_screen.dart';
import 'muscle_screen.dart';
import 'path_screen.dart';

/// Thư viện bài kiến thức.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, this.topic});
  final Topic? topic;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), all = guidesFor(s.profile.minor);
    return Scaffold(
      appBar: AppBar(title: const Text('Learn')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            IconGrid([
              (icon: Icons.route_outlined, label: '7-day paths', color: AppColors.goldTint, ink: AppColors.ink, onTap: () => push(context, const PathsScreen())),
              (icon: Icons.accessibility_new, label: 'Muscle map', color: AppColors.goldTint, ink: AppColors.ink, onTap: () => push(context, const MuscleMapScreen())),
            ]),
            for (final t in Topic.values)
              if ([for (final g in all) if (g.topic == t) g] case final List<Guide> list when list.isNotEmpty)
                Fold(t.label, icon: t.icon, open: t == (topic ?? Topic.train), badge: '${list.where((g) => s.guidesRead.contains(g.id)).length} of ${list.length} read', children: [
                  for (final g in list)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(g.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        trailing: s.guidesRead.contains(g.id) ? const Icon(Icons.check_circle, color: AppColors.teal, semanticLabel: 'Read') : const Icon(Icons.chevron_right),
                        onTap: () => push(context, GuideScreen(g))),
                ]),
          ]),
        ),
      ),
    );
  }
}

class GuideScreen extends StatefulWidget {
  const GuideScreen(this.guide, {super.key});
  final Guide guide;

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppStore>().markRead(widget.guide.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.guide, look = context.watch<LifeStore>().look, store = context.watch<AppStore>(), p = store.profile, best = store.quizBest[g.id];
    // Nhịp tim tối đa ước lượng theo tuổi, cùng công thức với nguồn dẫn của bài.
    final top = 220 - p.age;
    return Scaffold(
      appBar: AppBar(title: Text(g.topic.label)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Semantics(header: true, child: Text(g.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.2))),
            const SizedBox(height: 8),
            Text(g.intro, style: const TextStyle(fontSize: 19, height: 1.4)),
            const SizedBox(height: 16),
            if (g.id == 'heart')
              Panel(
                color: AppColors.goldTint,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your estimate at age ${p.age}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Bullet('Moderate: ${(top * .5).round()} to ${(top * .7).round()} beats a minute', icon: Icons.directions_walk),
                  Bullet('Hard: ${(top * .7).round()} to ${(top * .85).round()} beats a minute', icon: Icons.directions_run),
                ]),
              ),
            for (final (i, (h, lines)) in g.parts.indexed) Fold.list(h, lines, open: i == 0),
            if (g.doctor case final String d) Panel(color: AppColors.wrongTint, child: Bullet(d, icon: Icons.medical_services_outlined, color: AppColors.wrong)),
            if (g.moves.isNotEmpty) ...[
              const Heading('Moves to try'),
              MoveStrip(g.moves, look: look, onTap: (e) => push(context, ExerciseScreen(e))),
              const SizedBox(height: 18),
            ],
            Panel(
              color: AppColors.goldTint,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Quick check', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(best == null ? 'Three questions about this guide.' : 'Your best: $best of 3.', style: const TextStyle(fontSize: 18)),
                const SizedBox(height: 10),
                FilledButton(onPressed: () => push(context, GuideQuizScreen(g)), child: Text(best == null ? 'Test yourself' : 'Test yourself again')),
              ]),
            ),
            Tile(title: g.source.$1, leading: const IconBox(Icons.link, size: 40), trailing: const Icon(Icons.open_in_new), onTap: () => openLink(context, g.source.$2)),
            const Text('General information for healthy people. It does not replace advice from your doctor.', style: mutedText),
          ]),
        ),
      ),
    );
  }
}
