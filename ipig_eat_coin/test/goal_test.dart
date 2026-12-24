import 'package:flutter_test/flutter_test.dart';
import 'package:ipig_eat_coin/models/goal.dart';
import 'package:ipig_eat_coin/models/money.dart';
import 'package:ipig_eat_coin/services/goal_store.dart';
import 'package:ipig_eat_coin/services/reminder_planner.dart';
import 'package:shared_preferences/shared_preferences.dart';

final d0 = DateTime(2027, 3, 1, 9);
Goal goal({int target = 10000, int days = 10, List<Entry> e = const [], GoalKind kind = GoalKind.flexible, int unit = 0}) =>
    Goal(id: 'g', name: 'Trip', target: target, currencyCode: 'USD', start: d0, end: addDays(d0, days - 1), entries: e, kind: kind, unitAmount: unit);
Entry dep(int a, DateTime at, {int? slot}) => Entry(id: '$a$at$slot', amount: a, at: at, slot: slot);

void main() {
  group('money', () {
    final usd = Currency.of('USD'), vnd = Currency.of('VND');
    test('format', () {
      expect(usd.format(123450), r'$1,234.50');
      expect(usd.format(100000000), r'$1,000,000');
      expect(usd.format(-5), r'-$0.05');
      expect(vnd.format(50000), '50,000 ₫');
    });
    test('parse', () {
      expect(usd.parse('1,234.50'), 123450);
      expect(usd.parse('1.234,5'), 123450);
      expect(usd.parse('1,234'), 123400);
      expect(usd.parse('.5'), 50);
      expect(usd.parse('12.'), 1200);
      expect(vnd.parse('50.000'), 50000);
      for (final bad in ['', '0', 'abc', '-5', '.', '999999999999999']) {
        expect(usd.parse(bad), isNull, reason: bad);
      }
    });
  });

  group('daily amount', () {
    test('even split, missing a day raises it, saving more lowers it', () {
      expect(goal().leftToday(d0), 1000);
      expect(goal().leftToday(addDays(d0, 1)), 1112); // 10000 / 9, làm tròn lên
      final more = goal(e: [dep(5500, d0)]);
      expect(more.leftToday(d0), 0);
      expect(more.leftToday(addDays(d0, 1)), 500);
    });
    test('partial deposit today keeps the same quota', () {
      final g = goal(e: [dep(400, d0)]);
      expect(g.quotaToday(d0), 1000);
      expect(g.leftToday(d0), 600);
      expect(g.fedToday(d0), isFalse);
    });
    test('following the plan every day always finishes on time', () {
      for (final (target, days) in [(10000, 10), (10001, 7), (3, 10), (999999, 365), (1, 1)]) {
        var g = goal(target: target, days: days);
        for (var i = 0; i < days; i++) {
          final n = addDays(d0, i);
          final x = g.leftToday(n);
          if (x > 0) g = g.copyWith(entries: [...g.entries, dep(x, n)]);
          expect(g.leftToday(n), 0);
        }
        expect(g.saved, target);
      }
    });
    test('after the deadline everything left is due', () {
      expect(goal().leftToday(addDays(d0, 30)), 10000);
      expect(goal().daysLeft(addDays(d0, 10)), 0);
    });
    test('withdrawal is spread over the remaining days', () {
      final g = goal(e: [dep(2000, d0), dep(-1000, addDays(d0, 1))]);
      expect(g.leftToday(addDays(d0, 1)), 1000);
    });
  });

  test('streak survives until the end of the next day', () {
    final g = goal(e: [dep(1, d0), dep(1, addDays(d0, 1))]);
    expect(g.streak(addDays(d0, 1)), 2);
    expect(g.streak(addDays(d0, 2)), 2);
    expect(g.streak(addDays(d0, 3)), 0);
  });

  test('challenge totals', () {
    expect(Goal.challengeTarget(GoalKind.week52, 100), 137800);
    expect(Goal.challengeTarget(GoalKind.envelope100, 100), 505000);
    final g = goal(kind: GoalKind.week52, unit: 100, target: 137800, days: 364, e: [dep(100, d0, slot: 1)]);
    expect(g.fedToday(d0), isTrue);
    expect(g.slotOn(addDays(d0, 7)), 2);
    expect(g.fedToday(addDays(d0, 7)), isFalse);
    expect(g.aheadBy(addDays(d0, 7)), 0);
    expect(g.slotOn(addDays(d0, 363)), 52);
  });

  group('reminders', () {
    test('right amount for each day, stop at the deadline', () {
      final r = planReminders([goal()], d0, 20, 0);
      expect(r.length, 10);
      expect(r[0].body, r'Feed it $10 today for Trip.');
      expect(r[1].body, r'Feed it $11.12 today for Trip.');
      expect(r.last.body, r'Feed it $100 today for Trip.');
    });
    test('no reminder today when fed or the hour has passed', () {
      expect(planReminders([goal(e: [dep(1000, d0)])], d0, 20, 0).first.at.day, 2);
      expect(planReminders([goal()], d0, 8, 0).first.at.day, 2);
      expect(planReminders([goal(e: [dep(10000, d0)])], d0, 20, 0), isEmpty);
    });
    test('several piggies share one notification', () {
      final r = planReminders([goal(), goal()], d0, 20, 0);
      expect(r.length, 10);
      expect(r.first.title, '2 piggies are hungry!');
    });
  });

  group('store', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    GoalStore make() => GoalStore(clock: () => d0, schedule: (_) async {});

    test('survives a restart', () async {
      final s = make();
      final g = await s.create(name: 'Bike', target: 5000, currencyCode: 'EUR', end: addDays(d0, 5));
      await s.addEntry(g.id, 700, note: 'lunch');
      final t = make();
      await t.load();
      expect(t.selected!.toJson(), s.selected!.toJson());
      expect(t.selected!.saved, 700);
    });
    test('never goes below zero', () async {
      final s = make();
      final g = await s.create(name: 'Bike', target: 5000, currencyCode: 'EUR', end: addDays(d0, 5));
      await s.addEntry(g.id, 700);
      await s.addEntry(g.id, -701);
      expect(s.selected!.saved, 700);
      await s.addEntry(g.id, -500);
      expect(await s.removeEntry(g.id, s.selected!.entries.first.id), isFalse);
      expect(s.selected!.saved, 200);
    });
    test('a slot can only be filled once', () async {
      final s = make();
      final g = await s.create(name: '52', target: 137800, currencyCode: 'USD', end: addDays(d0, 363), kind: GoalKind.week52, unitAmount: 100);
      await s.addEntry(g.id, 100, slot: 1);
      await s.addEntry(g.id, 100, slot: 1);
      expect(s.selected!.saved, 100);
    });
    test('unreadable data is kept aside, not lost', () async {
      SharedPreferences.setMockInitialValues({'goals_v1': '[{"broken":1}]'});
      final s = make();
      await s.load();
      expect(s.active, isEmpty);
      expect((await SharedPreferences.getInstance()).getString('goals_v1_unreadable'), '[{"broken":1}]');
    });
    test('breaking a finished piggy moves it to the finished list', () async {
      final s = make();
      final g = await s.create(name: 'Bike', target: 500, currencyCode: 'EUR', end: addDays(d0, 5));
      await s.breakPiggy(g.id);
      expect(s.active.length, 1);
      await s.addEntry(g.id, 500);
      await s.breakPiggy(g.id);
      expect(s.active, isEmpty);
      expect(s.finished.length, 1);
    });
  });
}
