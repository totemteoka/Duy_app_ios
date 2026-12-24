import 'dart:math' as math;

import '../models/calc.dart';
import '../models/expense.dart';
import '../models/goal.dart';
import '../models/money.dart';

class Reminder {
  const Reminder(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;
}

/// Lên lịch nhắc cho [days] ngày tới với đúng số tiền của từng ngày.
/// Ngày nào heo đã no (hoặc không còn gì để bỏ) thì không nhắc.
/// iOS giữ tối đa 64 thông báo chờ nên không đặt xa hơn; mỗi lần mở app lịch được đặt lại.
List<Reminder> planReminders(Iterable<Goal> goals, DateTime now, int hour, int minute,
    {int days = 30}) {
  final out = <Reminder>[];
  final active = [for (final g in goals) if (g.finishedAt == null && !g.reached) g];
  for (var i = 0; i < days; i++) {
    final at = DateTime(now.year, now.month, now.day + i, hour, minute);
    if (!at.isAfter(now)) continue;
    final hungry = <(Goal, String)>[];
    for (final g in active) {
      final text = _need(g, at, today: i == 0, now: now);
      if (text != null) hungry.add((g, text));
    }
    if (hungry.isEmpty) continue;
    if (hungry.length == 1) {
      out.add(Reminder(at, 'Your piggy is hungry!', hungry.first.$2));
    } else {
      out.add(Reminder(at, '${hungry.length} piggies are hungry!',
          'Waiting for a coin: ${hungry.map((h) => h.$1.name).join(', ')}.'));
    }
  }
  return out;
}

/// Hết hạn chờ thì hỏi lại xem còn muốn mua không. Giới hạn 15 món để không vượt mức 64 của iOS.
List<Reminder> planWishes(List<Wish> wishes, DateTime now, int hour, int minute) => [
      for (final w in wishes)
        if (DateTime(w.until.year, w.until.month, w.until.day, hour, minute) case final at when at.isAfter(now))
          Reminder(at, 'Still want it?', '${w.name} has waited long enough. Buy it or feed the piggy?')
    ].take(15).toList();

/// Nhắc trước hạn một ngày, chỉ kỳ gần nhất của mỗi hóa đơn và khoản vay.
List<Reminder> planBills(List<Bill> bills, List<Debt> debts, DateTime now, int hour, int minute, Currency cur) => [
      for (final d in debts)
        if (d.balance > 0)
          if (nextDue(d, now) case final day)
            if (DateTime(day.year, day.month, day.day - 1, hour, minute) case final at when at.isAfter(now))
              Reminder(at, '${d.name} is due tomorrow', 'Keep ${cur.format(d.payment)} ready.'),
      for (final b in bills)
        if (b.plan.next case final d)
          if (DateTime(d.year, d.month, d.day - 1, hour, minute) case final at when at.isAfter(now))
            Reminder(at, '${b.name} is due tomorrow', 'Keep ${cur.format(b.plan.amount)} ready.')
    ].take(15).toList();

String? _need(Goal g, DateTime day, {required bool today, required DateTime now}) {
  if (daysBetween(day, g.end) < 0) return null;
  if (today && g.fedToday(now)) return null;
  switch (g.kind) {
    case GoalKind.flexible:
      final n = today ? g.leftToday(now) : g.quotaOn(day);
      return n == 0 ? null : 'Feed it ${g.currency.format(n)} today for ${g.name}.';
    case GoalKind.custom:
      return g.aheadBy(addDays(day, 1)) >= 0 ? null : 'Pick a box for ${g.name} today.';
    case GoalKind.envelope100:
      return 'Pick an envelope for ${g.name} today.';
    case GoalKind.week52 || GoalKind.penny365 || GoalKind.noSpend30:
      final n = g.slotOn(day);
      if (g.filledSlots.contains(n)) return null;
      return '${g.slotName(n)} of ${g.name}: save ${g.currency.format(g.slotValue(n))}.';
  }
}

/// Lần tới phải trả: tháng này nếu chưa trả đủ, không thì tháng sau. Có thể đã quá hạn.
DateTime nextDue(Debt d, DateTime now) {
  final tag = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  final m = d.dueIn(tag) > 0 ? now.month : now.month + 1;
  return DateTime(now.year, m, math.min(d.dueDay, DateTime(now.year, m + 1, 0).day));
}
