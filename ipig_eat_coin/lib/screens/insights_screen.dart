import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/goal.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/bars.dart';
import 'paywall_screen.dart';

/// 7 ngày gần nhất miễn phí; 12 tuần và dự đoán ngày xong thuộc PRO.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key, required this.goalId});
  final String goalId;

  static const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>();
    final pro = context.watch<PremiumService>().isPremium;
    final g = store.byId(goalId);
    if (g == null) return const Scaffold();
    final now = store.now(), cur = g.currency;
    final week = [
      for (var i = 6; i >= 0; i--)
        (_wd[addDays(now, -i).weekday - 1], g.depositedOn(addDays(now, -i)))
    ];
    int inWeek(int back) => g.entries.where((e) {
          final d = daysBetween(e.at, now);
          return e.amount > 0 && d >= back * 7 && d < back * 7 + 7;
        }).fold(0, (s, e) => s + e.amount);
    final weeks = [for (var i = 11; i >= 0; i--) (i == 0 ? 'Now' : '-$i', inWeek(i))];
    final perDay = <DateTime, int>{};
    for (final e in g.entries) {
      if (e.amount > 0) perDay.update(dayOf(e.at), (v) => v + e.amount, ifAbsent: () => e.amount);
    }
    final best = perDay.entries.isEmpty ? null : perDay.entries.reduce((a, b) => b.value > a.value ? b : a);
    final end = g.projectedEnd(now);
    final late = end == null ? 0 : daysBetween(g.end, end);
    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            BarsPanel(title: 'Last 7 days', bars: week, money: cur.format),
            if (!pro)
              Panel(
                onTap: () => openPaywall(context, reason: 'See where your savings are heading.'),
                child: const Row(children: [
                  Icon(Icons.insights, color: AppColors.teal),
                  SizedBox(width: 14),
                  Expanded(
                      child: Text('12-week chart, finish date forecast and your best day',
                          style: TextStyle(fontSize: 16, height: 1.3))),
                  ProBadge(),
                ]),
              )
            else ...[
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('At your current pace', style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 4),
                  Text(
                      g.reached
                          ? 'Already there!'
                          : end == null
                              ? 'Feed the piggy to see a forecast'
                              : 'Done by ${dateText(end)}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  if (end != null)
                    Text(
                        late > 0
                            ? '${plural(late, 'day')} later than planned'
                            : late < 0
                                ? '${plural(-late, 'day')} early'
                                : 'Right on time',
                        style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
              BarsPanel(title: 'Last 12 weeks', bars: weeks, money: cur.format),
              Panel(
                child: Column(children: [
                  _row('Still to save', cur.format(g.remaining)),
                  _row('Days with a deposit', '${perDay.length}'),
                  _row('Average deposit day',
                      perDay.isEmpty ? '-' : cur.format(perDay.values.fold(0, (a, b) => a + b) ~/ perDay.length)),
                  _row('Best day', best == null ? '-' : '${cur.format(best.value)}, ${dateText(best.key)}'),
                ]),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(child: Text(a, style: const TextStyle(color: AppColors.muted))),
          Text(b, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        ]),
      );
}
