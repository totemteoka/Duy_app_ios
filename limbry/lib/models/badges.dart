import 'package:material_ui/material_ui.dart';

import '../services/app_store.dart';
import 'habits.dart';
import 'sports.dart';

/// Huy hiệu tính thẳng từ nhật ký nên không bao giờ lệch với dữ liệu thật.
class Award {
  const Award(this.name, this.how, this.icon, this.goal, this.value);
  final String name, how;
  final IconData icon;
  final int goal;
  final int Function(AppStore) value;
}

final awards = <Award>[
  Award('First step', 'Finish 1 session', Icons.flag_outlined, 1, (s) => s.totalSessions),
  Award('Getting used to it', 'Finish 10 sessions', Icons.directions_walk, 10, (s) => s.totalSessions),
  Award('Regular', 'Finish 50 sessions', Icons.repeat, 50, (s) => s.totalSessions),
  Award('Hundred club', 'Finish 100 sessions', Icons.workspace_premium_outlined, 100, (s) => s.totalSessions),
  Award('Ten hours', 'Move for 600 minutes in total', Icons.hourglass_bottom, 600, (s) => s.totalMinutes),
  Award('Good month', 'Reach your weekly goal 4 weeks in a row', Icons.calendar_month_outlined, 4, (s) => s.weekStreak),
  Award('Season strong', 'Reach your weekly goal 12 weeks in a row', Icons.emoji_events_outlined, 12, (s) => s.weekStreak),
  Award('Curious', 'Try 5 different workouts', Icons.explore_outlined, 5, (s) => s.sessionIds.where((id) => !_isSport(id) && !RegExp(r'^(way_|ache_|job_|today$)').hasMatch(id)).length),
  Award('All-rounder', 'Log 3 different sports', Icons.sports_soccer, 3, (s) => s.sessionIds.where(_isSport).length),
  Award('Sharp eye', 'Score 9 of 10 in Spot the mistake', Icons.visibility_outlined, 9, (s) => s.bestQuiz),
  Award('Good day', 'Tick 5 habits in one day', Icons.wb_sunny_outlined, 5, (s) => s.bestHabitDay),
  Award('Well watered', 'Log water on 14 days', Icons.water_drop_outlined, 14, (s) => s.waterDays),
  Award('Dare taken', 'Finish 10 daily challenges', Icons.bolt, 10, (s) => s.dareDays),
  Award('Deep breath', 'Finish 5 breathing sessions', Icons.air, 5, (s) => s.breaths),
  Award('Know yourself', 'Try 3 body checks', Icons.monitor_heart_outlined, 3, (s) => s.checks.length),
  Award('Sure of it', 'Answer all questions right in 5 guides', Icons.lightbulb_outline, 5, (s) => s.quizBest.values.where((v) => v >= 3).length),
  Award('Seven days', 'Finish a 7-day path', Icons.route_outlined, 1, (s) => s.pathsFinished),
  Award('Half lit', 'Light up 50% of your body', Icons.light_mode_outlined, 50, (s) => s.bestLit),
  Award('Full glow', 'Light up 90% of your body', Icons.auto_awesome_outlined, 90, (s) => s.bestLit),
  Award('In touch', 'Check in with your body on 14 days', Icons.favorite_border, 14, (s) => s.feelDays),
  Award('Well read', 'Read 10 guides', Icons.menu_book_outlined, 10, (s) => s.guidesRead.length),
];

final _sports = {for (final x in sports) x.id};
bool _isSport(String id) => _sports.contains(id);

/// Số thói quen đã đánh dấu, không tính thử thách trong ngày.
int habitCount(Iterable<String> done) => habits.where((h) => done.contains(h.id)).length;
