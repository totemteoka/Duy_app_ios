import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../game/life.dart';
import '../game/poses.dart';
import '../models/badges.dart';
import '../models/body_today.dart';
import '../models/habits.dart';
import '../models/jobs.dart';
import '../models/paths.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import 'aches_screen.dart';
import 'actions.dart';
import 'body_screen.dart';
import 'breath_screen.dart';
import 'check_screen.dart';
import 'jobs_screen.dart';
import 'learn_screen.dart';
import 'path_screen.dart';
import 'progress_screen.dart';
import 'report_screen.dart';
import 'settings_screen.dart';
import 'workout_screen.dart';
import '../models/workouts.dart';

class TodayTab extends StatelessWidget {
  const TodayTab({super.key, required this.onTab});
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), look = context.watch<LifeStore>().look;
    final now = s.now, d = s.today, plan = s.plan, at = s.planDay;
    final next = at == null ? null : plan!.day(at)!;
    final w = next?.$1 ?? workoutOf('start')!;
    final hello = now.hour < 5 ? 'Good night' : now.hour < 12 ? 'Good morning' : now.hour < 18 ? 'Good afternoon' : 'Good evening';
    final active = s.activeDays(now), cups = s.profile.targets()?.cups ?? 7;
    return Narrow(
      child: ListView(key: const PageStorageKey('today'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text(hello, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)))),
          IconButton(tooltip: 'Progress', icon: const Icon(Icons.bar_chart), onPressed: () => push(context, const ProgressScreen())),
          IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings_outlined), onPressed: () => push(context, const SettingsScreen())),
        ]),
        const SizedBox(height: 8),
        Picture(
          scene: now.hour >= 18 || now.hour < 5 ? 'evening' : 'park',
          ratio: 1.9,
          labels: [
            Positioned(
                left: 12, top: 12, right: 12,
                child: Align(
                    alignment: Alignment.topLeft,
                    child: PaperLabel(s.trainedToday ? 'Done for today!' : active >= s.profile.weekly ? 'Weekly goal reached!' : 'Ready when you are',
                        color: s.trainedToday ? AppColors.gold : AppColors.paper, size: 16, tilt: -.03))),
          ],
          child: FigureView(s.trainedToday ? cheer : idle, look: look, mood: 1, label: 'Your character'),
        ),
        const SizedBox(height: 18),
        const BodyPanel(),
        if (_report(s))
          Tile(title: 'Your body report', color: AppColors.goldTint, leading: const IconBox(Icons.insights_outlined), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, const ReportScreen())),
        if (plan != null)
          Tile(
              title: at == null ? '${plan.name}: finished!' : w.name,
              subtitle: at == null ? null : '${(w.secondsFor(next!.$2) / 60).ceil()} minutes, ${s.planDone + 1} of ${plan.sessions}',
              leading: const IconBox(Icons.event_available_outlined),
              trailing: Icon(at == null ? Icons.chevron_right : Icons.play_circle, color: AppColors.teal, size: at == null ? 24 : 32),
              onTap: () => at == null ? onTab(1) : openWorkout(context, w, rounds: next!.$2)),
        if (s.path case final LearnPath p) _path(context, s, p),
        IconGrid([
          (icon: Icons.healing_outlined, label: 'Aches', color: AppColors.roseTint, ink: AppColors.rose, onTap: () => push(context, const AchesScreen())),
          (icon: Icons.work_outline, label: 'My job', color: AppColors.goldTint, ink: AppColors.ink, onTap: () => push(context, jobOf(s.profile.job) == null ? const JobsScreen() : JobScreen(jobOf(s.profile.job)!))),
          (icon: Icons.air, label: 'Breathe', color: const Color(0xFFDCEBF7), ink: const Color(0xFF2B6CA8), onTap: () => push(context, const BreathScreen())),
          (icon: Icons.menu_book_outlined, label: 'Learn', color: AppColors.tealTint, ink: AppColors.teal, onTap: () => push(context, const LearnScreen())),
          (icon: Icons.route_outlined, label: '7 days', color: AppColors.tealTint, ink: AppColors.teal, onTap: () => push(context, const PathsScreen())),
          (icon: Icons.monitor_heart_outlined, label: 'Body check', color: AppColors.goldTint, ink: AppColors.ink, onTap: () => push(context, const CheckScreen())),
        ]),
        Panel(
          onTap: () => push(context, const ProgressScreen()),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$active of ${s.profile.weekly} training days', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            if (s.weekStreak > 1) Text('${plural(s.weekStreak, 'week')} in a row', style: mutedText),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (var i = 0; i < 7; i++) _dot(s, addDays(weekStart(now), i), now),
            ]),
          ]),
        ),
        Panel(
          child: Row(children: [
            const IconBox(Icons.water_drop_outlined, color: Color(0xFFDCEBF7), ink: Color(0xFF2B6CA8)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Water', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            ])),
            PlusMinus(label: 'water', value: '${d.water}/$cups', onMinus: d.water == 0 ? null : () => s.setWater(d.water - 1), onPlus: () => s.setWater(d.water + 1)),
          ]),
        ),
        Fold('Small things', icon: Icons.checklist, badge: '${habitCount(d.habits)} of ${habits.length} today', children: [
          CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('Challenge of the day', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(dailyDares[_n(now) % dailyDares.length], style: const TextStyle(fontSize: 18, height: 1.35, color: AppColors.ink)),
              value: s.dareDone,
              onChanged: (_) => s.toggleDare()),
          for (final h in habits)
            Row(children: [
              Expanded(
                child: CheckboxListTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: Text(h.name),
                    value: d.habits.contains(h.id),
                    onChanged: (_) => s.toggleHabit(h.id)),
              ),
              IconButton(tooltip: 'Why: ${h.name}', icon: const Icon(Icons.info_outline), onPressed: () => _why(context, h)),
            ]),
          Bullet(dailyTips[_n(now) % dailyTips.length], icon: Icons.lightbulb_outline, color: AppColors.ink),
        ]),
      ]),
    );
  }

  /// Tuần trước có gì để kể thì mời xem, xem rồi thì thôi. Xem lại được ở trang Progress.
  static bool _report(AppStore s) {
    final monday = addDays(weekStart(s.now), -7);
    return s.reportSeen != dayKey(monday) && !WeekReport(s, monday).empty;
  }

  /// Số thứ tự của ngày, để nội dung xoay vòng mỗi ngày một cái.
  static int _n(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

  /// Lộ trình 7 ngày: một dòng, chạm vào để thấy việc của hôm nay.
  Widget _path(BuildContext context, AppStore s, LearnPath p) {
    final d = s.pathNext(p), rest = d != null && s.pathRestToday;
    return Tile(
        title: d == null || rest ? p.name : p.days[d].title,
        subtitle: d == null ? 'All seven days done!' : rest ? 'Done for today' : 'Day ${d + 1} of 7',
        leading: IconBox(p.icon),
        trailing: d == null || rest ? const Icon(Icons.check_circle, color: AppColors.teal) : const Icon(Icons.chevron_right),
        onTap: () => push(context, PathScreen(p)));
  }

  Widget _dot(AppStore s, DateTime d, DateTime now) {
    final on = s.day(d).sessions.isNotEmpty, today = dayKey(d) == dayKey(now);
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'], full = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return Semantics(
      label: '${full[d.weekday - 1]}, ${on ? 'trained' : 'no training'}',
      excludeSemantics: true,
      child: Column(children: [
        Container(
            width: 34, height: 34,
            decoration: BoxDecoration(
                color: on ? AppColors.gold : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: on || today ? AppColors.ink : AppColors.line, width: today ? 2.6 : 1.8)),
            child: on ? const Icon(Icons.check, size: 20) : null),
        const SizedBox(height: 4),
        Text(names[d.weekday - 1], style: TextStyle(fontSize: 15, fontWeight: today ? FontWeight.w900 : FontWeight.w500)),
      ]),
    );
  }

  void _why(BuildContext context, Habit h) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Bullet(h.why, icon: h.icon),
              Bullet(h.how, icon: Icons.lightbulb_outline),
            ]),
          ),
        ),
      );
}
