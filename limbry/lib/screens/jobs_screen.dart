import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/aches.dart';
import '../models/guides.dart';
import '../models/jobs.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/muscle_map.dart';
import '../widgets/paper.dart';
import 'aches_screen.dart';
import 'actions.dart';
import 'learn_screen.dart';

class JobsScreen extends StatelessWidget {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mine = context.watch<AppStore>().profile.job;
    return Scaffold(
      appBar: AppBar(title: const Text('Body for your job')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            for (final j in jobs)
              Tile(
                  title: j.name, leading: IconBox(j.icon), color: j.id == mine ? AppColors.goldTint : AppColors.paper,
                  trailing: Icon(j.id == mine ? Icons.check_circle : Icons.chevron_right, semanticLabel: j.id == mine ? 'My job' : null),
                  onTap: () => push(context, JobScreen(j))),
          ]),
        ),
      ),
    );
  }
}

class JobScreen extends StatelessWidget {
  const JobScreen(this.job, {super.key});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), j = job, mine = s.profile.job == j.id;
    return Scaffold(
      appBar: AppBar(title: Text(j.name)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Text(j.strain, style: const TextStyle(fontSize: 19, height: 1.4)),
            const SizedBox(height: 14),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('This is my job', style: TextStyle(fontWeight: FontWeight.w800)),
                value: mine,
                onChanged: (v) => s.update(() => s.profile.job = v ? j.id : null)),
            const SizedBox(height: 10),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AspectRatio(aspectRatio: 1.15, child: BodyMap(main: j.build, label: 'Muscles to build: ${j.build.map((m) => m.label).join(', ')}')),
                const SizedBox(height: 10),
                Text.rich(TextSpan(children: [const TextSpan(text: 'Build: ', style: TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: j.build.map((m) => m.label.toLowerCase()).join(', '))]), style: const TextStyle(fontSize: 18, height: 1.4)),
                Text.rich(TextSpan(children: [const TextSpan(text: 'Get tired: ', style: TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: j.tired.map((m) => m.label.toLowerCase()).join(', '))]), style: const TextStyle(fontSize: 18, height: 1.4)),
              ]),
            ),
            WorkoutCard(j.warm, title: 'Before work'),
            Fold.list('During work', j.breaks, icon: Icons.schedule),
            WorkoutCard(j.undo, title: 'After work'),
            Fold.list('Make it easier', j.tips, icon: Icons.lightbulb_outline),
            Fold('If something aches', icon: Icons.healing_outlined, children: [
            for (final id in j.aches)
              Tile(title: acheOf(id)!.name, leading: const IconBox(Icons.healing_outlined, size: 40), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, AcheScreen(acheOf(id)!))),
            ]),
            Fold('Read more', icon: Icons.menu_book_outlined, children: [
            for (final id in j.guides)
              if (guideOf(id) case final Guide g) Tile(title: g.title, leading: IconBox(g.topic.icon, size: 40), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, GuideScreen(g))),
            ]),
          ]),
        ),
      ),
    );
  }
}
