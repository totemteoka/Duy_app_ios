import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/body_today.dart';
import '../models/muscles.dart';
import '../services/app_store.dart';
import '../theme.dart';

import '../widgets/muscle_map.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'body_screen.dart';
import 'progress_screen.dart';

/// Tổng kết một tuần, lật được về các tuần trước.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  int _back = 1;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppStore>(), key = dayKey(addDays(weekStart(s.now), -7));
    if (s.reportSeen != key) WidgetsBinding.instance.addPostFrameCallback((_) => s.update(() => s.reportSeen = key));
  }

  static String _word(double v, List<String> w) => v < .7 ? w[0] : v < 1.4 ? w[1] : w[2];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), r = WeekReport(s, addDays(weekStart(s.now), -7 * _back));
    final change = r.end.percent - r.before.percent;
    final up = [for (final m in r.end.levels.keys) if (r.end.levels[m]! > r.before.levels[m]!) m];
    final next = ([for (final m in r.end.levels.keys) if (m != Muscle.heart && r.end.levels[m]! < .5) m]..sort((a, b) => r.end.levels[a]!.compareTo(r.end.levels[b]!))).take(3).toList();
    final day = shortDate(r.monday), last = shortDate(addDays(r.monday, 6));
    return Scaffold(
      appBar: AppBar(title: const Text('Body report')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Row(children: [
              IconButton(tooltip: 'Week before', onPressed: _back >= 12 ? null : () => setState(() => _back++), icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text('$day to $last', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
              IconButton(tooltip: 'Week after', onPressed: _back <= 1 ? null : () => setState(() => _back--), icon: const Icon(Icons.chevron_right)),
            ]),
            const SizedBox(height: 8),
            if (r.empty)
              const Panel(child: Text('Nothing was logged this week. That happens. This week is a new one.', style: TextStyle(fontSize: 18, height: 1.4)))
            else ...[
              Panel(
                child: Column(children: [
                  AspectRatio(aspectRatio: 1.05, child: BodyMap(levels: r.end.levels, label: 'Body map at the end of the week')),
                  const SizedBox(height: 10),
                  const LitLegend(),
                  const SizedBox(height: 14),
                  Text('${r.end.percent}% lit on Sunday', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  Text(change == 0 ? 'The same as the Sunday before' : '${change.abs()} points ${change > 0 ? 'more' : 'less'} than the Sunday before', textAlign: TextAlign.center, style: mutedText),
                ]),
              ),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Bullet('${plural(r.days, 'training day')}, ${plural(r.minutes, 'minute')} in total', icon: Icons.fitness_center),
                  Bullet('Heart: ${r.end.minutes} of $heartGoal minutes', icon: Icons.favorite_border),
                  if (up.isNotEmpty) Bullet('Brighter than before: ${joinMuscles(up, 5)}', icon: Icons.light_mode_outlined),
                  if (r.sleep case final double v) Bullet('Sleep was mostly ${_word(v, const ['short', 'okay', 'good'])}, from ${plural(r.feels.length, 'check-in')}', icon: Icons.bedtime_outlined),
                  if (r.energy case final double v) Bullet('Energy was mostly ${_word(v, const ['low', 'okay', 'high'])}', icon: Icons.bolt),
                ]),
              ),
            ],
            if (r.effect case (final double after, final double rest))
              Panel(
                color: AppColors.goldTint,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('What we see in your last 8 weeks', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                      (after - rest).abs() < .2
                          ? 'Your energy is about the same after training days and after rest days.'
                          : after > rest
                              ? 'You report more energy on the day after training than after a rest day.'
                              : 'You report less energy on the day after training. Shorter sessions or more sleep may suit you better.',
                      style: const TextStyle(fontSize: 18, height: 1.4)),
                  const SizedBox(height: 6),
                  Text('Average ${after.toStringAsFixed(1)} after training, ${rest.toStringAsFixed(1)} after rest, on a scale from 0 to 2. A pattern, not proof.', style: mutedText),
                ]),
              )
            else
              const Panel(child: Bullet('Keep checking in. After five training days and five rest days we can show how training changes your energy.', icon: Icons.insights_outlined)),
            if (next.isNotEmpty) ...[
              const Heading('Next up'),
              Panel(child: Text('${upFirst(joinMuscles(next))} could use some work. Body today will bring ${next.length == 1 ? 'that' : 'them'} in for you.', style: const TextStyle(fontSize: 18, height: 1.4))),
            ],
            const SizedBox(height: 4),
            FilledButton(onPressed: () => push(context, const BodyScreen()), child: const Text('Make today\'s session')),
          ]),
        ),
      ),
    );
  }
}
