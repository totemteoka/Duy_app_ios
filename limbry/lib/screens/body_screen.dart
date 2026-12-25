import 'package:material_ui/material_ui.dart' hide Step;
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../models/aches.dart';
import '../models/body_today.dart';
import '../models/muscles.dart';
import '../models/workouts.dart';
import '../services/app_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/muscle_map.dart';
import '../widgets/paper.dart';
import '../widgets/profile_form.dart';
import 'aches_screen.dart';
import 'actions.dart';
import 'exercise_screen.dart';
import 'form_tab.dart';
import 'muscle_screen.dart';
import 'paywall_screen.dart';
import 'workout_screen.dart';

/// Người chưa có PRO chỉ dùng được buổi ngắn, kể cả khi gói vừa hết hạn.
Feel usable(Feel f, bool pro) => pro || f.minutes < paidMinutes ? f : f.copy(minutes: 10);

/// Thẻ lớn ở trang Hôm nay: cơ thể đang sáng tới đâu và việc nên làm ngay.
class BodyPanel extends StatelessWidget {
  const BodyPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), state = BodyState(s, s.now), fading = BodyState.fading(s);
    final asked = s.today.feel != null;
    final (line, button) = s.trainedToday
        ? (fading.isEmpty ? 'Nice work today.' : 'Fading tomorrow: ${joinMuscles(fading, 2)}', 'Do a little more')
        : s.totalSessions == 0
            ? ('Train a muscle and it lights up.', 'Light up the first ones')
            : (fading.isEmpty ? 'Nothing fades tomorrow.' : 'Fading tomorrow: ${joinMuscles(fading, 2)}', asked ? 'See today\'s session' : 'How are you today?');
    return Panel(
      onTap: () => push(context, const LitScreen()),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: const Text('Body today', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(flex: 6, child: AspectRatio(aspectRatio: 1, child: BodyMap(levels: state.levels, label: 'Body map. ${state.lit.length} of ${state.levels.length} muscle groups are lit'))),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(child: Text('${state.percent}%', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, height: 1))),
              const Text('of your body is lit', style: TextStyle(fontSize: 17, height: 1.3)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(line, style: const TextStyle(fontSize: 18, height: 1.35)),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => push(context, const BodyScreen()), child: Text(button)),
      ]),
    );
  }
}

/// Hỏi nhanh về hôm nay, rồi ghép buổi tập ngay bên dưới.
class BodyScreen extends StatelessWidget {
  const BodyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), pro = context.watch<PremiumService>().isPremium, look = context.watch<LifeStore>().look;
    final f = usable(s.lastFeel, pro), plan = planToday(s, f);
    const head = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);
    Widget moves(String title, List<Step> l) => l.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              MoveStrip([for (final x in l) x.id], look: look, onTap: (e) => push(context, ExerciseScreen(e))),
            ]),
          );

    return Scaffold(
      appBar: AppBar(title: const Text('How are you today?')),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                const Text('Sleep', style: head),
                const SizedBox(height: 8),
                Choices(items: const [0, 1, 2], value: f.sleep, label: (v) => const ['Short', 'Okay', 'Good'][v], onChanged: (v) => s.setFeel(f.copy(sleep: v))),
                const SizedBox(height: 16),
                const Text('Energy', style: head),
                const SizedBox(height: 8),
                Choices(items: const [0, 1, 2], value: f.energy, label: (v) => const ['Low', 'Okay', 'High'][v], onChanged: (v) => s.setFeel(f.copy(energy: v))),
                const SizedBox(height: 16),
                const Text('Sore today?', style: head),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final x in avoid.keys)
                    FilterChip(label: Text(spotNames[x]!), selected: f.sore.contains(x), onSelected: (on) => s.setFeel(f.copy(sore: on ? {...f.sore, x} : ({...f.sore}..remove(x))))),
                ]),
                const SizedBox(height: 16),
                const Text('Time', style: head),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final m in dayLengths)
                    ChoiceChip(
                        avatar: !pro && m >= paidMinutes ? const Icon(Icons.lock_outline, size: 18) : null,
                        label: Text('$m min'), selected: f.minutes == m,
                        onSelected: (_) => !pro && m >= paidMinutes ? openPaywall(context, reason: 'Unlock longer Body today sessions') : s.setFeel(f.copy(minutes: m))),
                ]),
                const SizedBox(height: 16),
                const Text('I can use', style: head),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  FilterChip(label: const Text('Weights or bottles'), selected: f.weights, onSelected: (v) => s.setFeel(f.copy(weights: v))),
                  FilterChip(label: const Text('Jumping'), selected: f.jumps, onSelected: (v) => s.setFeel(f.copy(jumps: v))),
                ]),
                const SizedBox(height: 8),
                if (f.sore.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Panel(color: AppColors.wrongTint, child: Bullet('Sharp or strong pain, swelling, numbness or chest pain is not for training. Please see a doctor.', icon: Icons.medical_services_outlined, color: AppColors.wrong)),
                  for (final a in aches)
                    if (f.sore.contains(a.spot))
                      Tile(title: a.name, leading: const IconBox(Icons.healing_outlined, size: 40), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, AcheScreen(a))),
                ],
                const Heading('Your session for today'),
                Panel(
                  color: AppColors.goldTint,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${plan.workout.minutes} minutes', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    moves('Warm up', plan.warm),
                    moves(plan.sets == 1 ? 'Main part' : 'Main part, ${plan.sets} times', plan.main),
                    moves('Stretch', plan.stretch),
                  ]),
                ),
                Fold('Why this session?', icon: Icons.lightbulb_outline, children: [
                  if (plan.why.isEmpty) const Bullet('A balanced mix, because nothing special came up.'),
                  for (final w in plan.why) Bullet(w),
                ]),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                    onPressed: () {
                      if (s.today.feel == null) s.setFeel(f);
                      Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => PlayerScreen(plan.workout, 1)));
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Giải thích màu trên bản đồ sáng.
class LitLegend extends StatelessWidget {
  const LitLegend({super.key});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 14, runSpacing: 6, alignment: WrapAlignment.center, children: [
        for (final v in const [0.0, .25, .5, 1.0])
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 16, height: 16, decoration: BoxDecoration(color: litColor(v), shape: BoxShape.circle, border: Border.all(color: AppColors.ink, width: 1.4))),
            const SizedBox(width: 6),
            Flexible(child: Text(litName(v))),
          ]),
      ]);
}

/// Bản đồ sáng lớn và tình trạng từng nhóm cơ, tối nhất đứng trước.
class LitScreen extends StatelessWidget {
  const LitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), state = BodyState(s, s.now), fading = BodyState.fading(s);
    final list = state.levels.keys.toList()..sort((a, b) => state.levels[a] == state.levels[b] ? a.index.compareTo(b.index) : state.levels[a]!.compareTo(state.levels[b]!));
    String when(Muscle m) {
      if (m == Muscle.heart) return '${state.minutes} of $heartGoal minutes in 7 days';
      final d = state.last[m];
      final base = d == null ? 'Not yet' : d == 0 ? 'Trained today' : d == 1 ? 'Trained yesterday' : 'Trained $d days ago';
      return fading.contains(m) ? '$base. Fades tomorrow' : base;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Body today')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Panel(
              child: Column(children: [
                AspectRatio(aspectRatio: .92, child: BodyMap(levels: state.levels, onTap: (m) => push(context, MuscleScreen(m)), label: 'Body map, ${state.percent} percent lit. All muscles are listed below.')),
                const SizedBox(height: 10),
                const LitLegend(),
                const SizedBox(height: 14),
                Text('${state.percent}% lit', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                if (s.bestLit > state.percent) Text('Your best so far: ${s.bestLit}%', style: mutedText),
              ]),
            ),
            FilledButton(onPressed: () => push(context, const BodyScreen()), child: const Text('Make today\'s session')),
            const SizedBox(height: 18),
            Fold('Every muscle', icon: Icons.accessibility_new, badge: 'Darkest first', children: [
            for (final m in list)
                Tile(
                  title: m.label,
                  subtitle: when(m),
                  leading: Semantics(label: litName(state.levels[m]!), child: Container(width: 26, height: 26, decoration: BoxDecoration(color: litColor(state.levels[m]!), shape: BoxShape.circle, border: Border.all(color: AppColors.ink, width: 2)))),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => push(context, MuscleScreen(m))),
            ]),
            Fold('How the light works', icon: Icons.help_outline, children: [
              const Bullet('We look at the last seven days.'),
              const Bullet('Main work for a muscle on two days lights it up fully. Helping counts half.'),
              const Bullet('Your heart lights up with 150 minutes of moderate movement. Hard minutes count double.'),
              const Bullet('Stretching feels good and is worth doing, but it does not light a muscle.'),
              const Bullet('Biceps and grip need something to hold. Two full bottles or a bag are enough.'),
              const Bullet('100% is not a duty. Rest days are part of training.'),
              Tile(title: litSource.$1, leading: const IconBox(Icons.link, size: 40), trailing: const Icon(Icons.open_in_new), onTap: () => openLink(context, litSource.$2)),
            ]),
          ]),
        ),
      ),
    );
  }
}
