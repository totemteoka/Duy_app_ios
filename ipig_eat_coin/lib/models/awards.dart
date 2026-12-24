import 'package:material_ui/material_ui.dart';

import 'goal.dart';
import 'lessons.dart';

/// Đồ cho heo mặc. Số thứ tự được lưu trong dữ liệu nên chỉ thêm vào cuối.
class Outfit {
  const Outfit(this.name, this.days);
  final String name;

  /// Cho ăn bao nhiêu ngày thì được tặng. PRO mặc được hết ngay.
  final int days;

  static const all = [
    Outfit('Nothing', 0),
    Outfit('Bow', 3),
    Outfit('Party hat', 7),
    Outfit('Scarf', 14),
    Outfit('Sunglasses', 30),
    Outfit('Flower', 60),
    Outfit('Top hat', 100),
    Outfit('Crown', 180),
    Outfit('Headphones', 365),
  ];
}

/// Cấp của heo (từ 1), tăng theo số ngày có cho ăn.
int levelFor(int feedDays) => Outfit.all.where((o) => feedDays >= o.days).length;

Outfit? nextOutfit(int feedDays) => Outfit.all.where((o) => feedDays < o.days).firstOrNull;

class SaverStats {
  const SaverStats({
    this.feedDays = 0,
    this.bestStreak = 0,
    this.finished = 0,
    this.halfway = false,
    this.reached = false,
    this.challengeDone = false,
    this.expenses = 0,
    this.keptABudget = false,
    this.lessons = 0,
    this.items = 0,
    this.quests = 0,
    this.debtPaid = false,
  });
  final int feedDays, bestStreak, finished, expenses, lessons, items, quests;
  final bool halfway, reached, challengeDone, keptABudget, debtPaid;

  static SaverStats from(Iterable<Goal> goals,
          {int expenses = 0,
          bool keptABudget = false,
          int lessons = 0,
          int items = 0,
          int quests = 0,
          bool debtPaid = false}) =>
      SaverStats(
        feedDays: feedDaysOf(goals).length,
        bestStreak: bestStreakOf(goals),
        finished: goals.where((g) => g.finishedAt != null).length,
        halfway: goals.any((g) => g.saved * 2 >= g.target),
        reached: goals.any((g) => g.reached),
        challengeDone: goals.any((g) => g.isChallenge && g.reached),
        expenses: expenses,
        keptABudget: keptABudget,
        lessons: lessons,
        items: items,
        quests: quests,
        debtPaid: debtPaid,
      );
}

Set<DateTime> feedDaysOf(Iterable<Goal> goals) => {
      for (final g in goals)
        for (final e in g.entries)
          if (e.amount > 0) dayOf(e.at)
    };

int bestStreakOf(Iterable<Goal> goals) => bestStreakIn(feedDaysOf(goals));

int bestStreakIn(Set<DateTime> set) {
  final days = set.toList()..sort();
  var best = 0, run = 0;
  DateTime? last;
  for (final d in days) {
    run = last != null && daysBetween(last, d) == 1 ? run + 1 : 1;
    if (run > best) best = run;
    last = d;
  }
  return best;
}

class Award {
  const Award(this.id, this.name, this.how, this.icon, this.earned);
  final String id, name, how;
  final IconData icon;
  final bool Function(SaverStats) earned;

  static final all = [
    Award('first', 'First coin', 'Feed the piggy once', Icons.savings, (s) => s.feedDays >= 1),
    Award('streak3', 'Warming up', '3 days in a row', Icons.local_fire_department, (s) => s.bestStreak >= 3),
    Award('streak7', 'Full week', '7 days in a row', Icons.local_fire_department, (s) => s.bestStreak >= 7),
    Award('streak30', 'Iron habit', '30 days in a row', Icons.local_fire_department, (s) => s.bestStreak >= 30),
    Award('streak100', 'Unstoppable', '100 days in a row', Icons.whatshot, (s) => s.bestStreak >= 100),
    Award('days10', 'Regular', 'Feed on 10 days', Icons.event_available, (s) => s.feedDays >= 10),
    Award('days50', 'Dedicated', 'Feed on 50 days', Icons.event_available, (s) => s.feedDays >= 50),
    Award('half', 'Halfway', 'Fill a piggy to 50%', Icons.star_half, (s) => s.halfway),
    Award('reached', 'Goal!', 'Fill a piggy to 100%', Icons.star, (s) => s.reached),
    Award('finish3', 'Collector', 'Finish 3 piggies', Icons.emoji_events, (s) => s.finished >= 3),
    Award('challenge', 'Challenger', 'Complete a challenge', Icons.military_tech, (s) => s.challengeDone),
    Award('spend1', 'Eyes open', 'Write down 10 expenses', Icons.edit_note, (s) => s.expenses >= 10),
    Award('spend100', 'Bookkeeper', 'Write down 100 expenses', Icons.menu_book, (s) => s.expenses >= 100),
    Award('budget', 'On budget', 'End a month within budget', Icons.verified, (s) => s.keptABudget),
    Award('debt', 'Lighter', 'Pay off a debt', Icons.trending_down, (s) => s.debtPaid),
    Award('learn1', 'Curious', 'Finish a lesson', Icons.lightbulb, (s) => s.lessons >= 1),
    Award('learnAll', 'Graduate', 'Finish every lesson', Icons.school, (s) => s.lessons >= Chapter.lessonCount),
    Award('quest10', 'Helper', 'Complete 10 daily tasks', Icons.task_alt, (s) => s.quests >= 10),
    Award('quest100', 'Busy pig', 'Complete 100 daily tasks', Icons.task_alt, (s) => s.quests >= 100),
    Award('room3', 'Cozy', 'Own 3 things for the room', Icons.chair, (s) => s.items >= 3),
    Award('room15', 'Decorator', 'Own 15 things for the room', Icons.cottage, (s) => s.items >= 15),
  ];
}
