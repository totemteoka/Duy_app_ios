import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../game/poses.dart';
import '../models/profile.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import '../widgets/profile_form.dart';

const safetyNote = 'Limbry gives general fitness and wellness information. It is not medical advice. '
    'Talk to a doctor first if you are pregnant, recovering from surgery or injury, take regular medicine, or have a heart, joint or long-term condition. '
    'Stop if you feel chest pain, dizziness, numbness or sharp pain.';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _page = 0;
  late Look _look = context.read<LifeStore>().baseLook;
  late final Profile _p = Profile.fromJson(context.read<AppStore>().profile.toJson());

  void _next() {
    if (_page < 3) {
      setState(() => _page++);
      return;
    }
    context.read<LifeStore>().baseLook = _look;
    context.read<AppStore>().update(() {
      final s = context.read<AppStore>();
      s.profile = _p;
      s.onboarded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    void redraw() => setState(() {
          if (_p.minor && _p.goal == Goal.lose) _p.goal = Goal.keep;
        });
    final (title, body) = switch (_page) {
      0 => ('Learn to move right', const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Bullet('See the right and the wrong way of every exercise', icon: Icons.accessibility_new),
          Bullet('Short workouts and 4-week plans', icon: Icons.timer_outlined),
          Bullet('Food, water, sleep and daily habits', icon: Icons.restaurant_outlined),
          Bullet('A little game where fitness helps your job and love life', icon: Icons.sports_esports_outlined),
        ])),
      1 => ('Pick your character', LookForm(_look, (l) => setState(() => _look = l))),
      2 => ('About you', BodyForm(_p, redraw)),
      _ => ('Your week', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GoalForm(_p, redraw),
          const SizedBox(height: 12),
          const Panel(color: AppColors.goldTint, child: Bullet(safetyNote, icon: Icons.health_and_safety_outlined)),
        ])),
    };
    return Scaffold(
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(
                key: ValueKey(_page),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                children: [
                  if (_page < 2)
                    Picture(scene: 'park', ratio: 1.25, labels: [if (_page == 0) const Positioned(left: 14, top: 14, child: PaperLabel('Limbry', size: 26, tilt: -.05, color: AppColors.gold))], child: FigureView(_page == 0 ? cheer : wave, look: _look, mood: 1, label: 'Your character')),
                  const SizedBox(height: 18),
                  Semantics(header: true, child: Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900))),
                  const SizedBox(height: 14),
                  body,
                  if (_page == 2) const Padding(padding: EdgeInsets.only(top: 18), child: Text('This stays on your phone. We never see it.', style: mutedText)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Row(children: [
                if (_page > 0) TextButton(onPressed: () => setState(() => _page--), child: const Text('Back')),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(onPressed: _next, child: Text(_page < 3 ? 'Continue' : 'I understand, start'))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
