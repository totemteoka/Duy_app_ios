import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:limbry/game/drill_screen.dart';
import 'package:limbry/game/life.dart';
import 'package:limbry/game/life_more.dart';
import 'package:limbry/models/exercises.dart';
import 'package:limbry/models/badges.dart';
import 'package:limbry/models/guide_quiz.dart';
import 'package:limbry/models/guides.dart';
import 'package:limbry/models/muscles.dart';
import 'package:limbry/models/paths.dart';
import 'package:limbry/models/habits.dart';
import 'package:limbry/models/meals.dart';
import 'package:limbry/models/pose.dart';
import 'package:limbry/models/profile.dart';
import 'package:limbry/models/sports.dart';
import 'package:limbry/models/workouts.dart';
import 'package:limbry/screens/form_tab.dart';
import 'package:limbry/screens/fuel_tab.dart';
import 'package:limbry/screens/workout_screen.dart';
import 'package:limbry/services/app_store.dart';
import 'package:limbry/services/notification_service.dart';
import 'package:limbry/widgets/figure.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('nội dung', () {
    test('mọi mã động tác đều tồn tại và không trùng', () {
      final ids = [for (final e in exercises) e.id];
      expect(ids.toSet().length, ids.length);
      for (final w in workouts) {
        for (final s in w.steps) {
          expect(ids, contains(s.id));
        }
      }
      for (final s in sports) {
        expect(ids, containsAll(s.moves));
        if (s.figure != null) expect(ids, contains(s.figure));
      }
      for (final c in careers) {
        expect(ids, contains(c.move));
      }
      for (final p in plans) {
        expect(p.sessions, greaterThan(0));
        for (var i = 0; i < p.days; i++) {
          p.day(i);
        }
      }
    });

    test('bài kiến thức: mã không trùng, động tác có thật, link https; dưới 18 tuổi không thấy chuyện người lớn', () {
      expect({for (final g in guides) g.id}.length, guides.length);
      final ids = {for (final e in exercises) e.id};
      for (final g in guides) {
        expect(ids, containsAll(g.moves), reason: g.id);
        expect(Uri.parse(g.source.$2).isScheme('https'), isTrue, reason: g.id);
        expect(g.parts, isNotEmpty);
      }
      for (final t in Topic.values) {
        expect(guidesFor(true).where((g) => g.topic == t), isNotEmpty, reason: t.name);
      }
      expect(guidesFor(true).where((g) => g.adult), isEmpty);
      for (final c in bodyChecks) {
        if (c.move != null) expect(ids, contains(c.move));
      }
    });

    test('mỗi bài đọc có ba câu hỏi, mỗi câu ba đáp án khác nhau', () {
      expect(guideQuiz.keys.toSet(), {for (final g in guides) g.id});
      for (final e in guideQuiz.entries) {
        expect(e.value.length, 3, reason: e.key);
        for (final q in e.value) {
          expect(q.options.toSet().length, 3, reason: q.question);
          expect(q.why, isNotEmpty);
        }
      }
    });

    test('mỗi động tác có bản đồ cơ, không trùng chính và phụ; cơ nào cũng có bài tập', () {
      expect(muscleWork.keys.toSet(), {for (final e in exercises) e.id});
      for (final e in muscleWork.entries) {
        expect(e.value.main, isNotEmpty, reason: e.key);
        final all = [...e.value.main, ...e.value.help];
        expect(all.toSet().length, all.length, reason: e.key);
      }
      for (final m in Muscle.values) {
        expect(muscleWork.values.where((w) => w.main.contains(m)), isNotEmpty, reason: m.name);
      }
    });

    test('lộ trình: đủ bảy ngày, bài đọc và động tác có thật, đường cho mọi tuổi không dẫn tới bài người lớn', () {
      expect({for (final p in paths) p.id}.length, paths.length);
      final ids = {for (final e in exercises) e.id};
      for (final p in paths) {
        expect(p.days.length, 7, reason: p.id);
        expect(p.care, isNotNull, reason: p.id);
        for (final (d, day) in p.days.indexed) {
          if (day.read != null) {
            final g = guideOf(day.read!);
            expect(g.adult && !p.adult, isFalse, reason: '${p.id} $d');
          }
          for (final s in day.moves) {
            expect(ids, contains(s.id));
          }
          if (day.moves.isNotEmpty) expect(p.workout(d).minutes, lessThanOrEqualTo(12), reason: '${p.id} $d');
          if (day.breath != null) expect(day.breath, inInclusiveRange(0, breathStyles.length - 1));
        }
      }
      expect(pathsFor(true).any((p) => p.adult), isFalse);
    });

    test('tên bài tập, kế hoạch, môn, món ăn không trùng', () {
      for (final l in [
        [for (final w in workouts) w.id], [for (final w in workouts) w.name], [for (final p in plans) p.id], [for (final x in sports) x.id],
        [for (final m in meals) m.name], [for (final e in exercises) e.name], [for (final h in habits) h.id], dailyTips, dailyDares,
      ]) {
        expect(l.toSet().length, l.length, reason: '$l');
      }
      for (final x in sports) {
        expect(x.plan.length, 4, reason: x.id);
      }
    });

    test('gói miễn phí không chứa bài PRO', () {
      for (final p in plans.where((p) => !p.pro)) {
        for (final id in p.week.nonNulls) {
          expect(workoutOf(id)!.pro, isFalse);
        }
      }
    });

    test('mỗi động tác có ít nhất hai lỗi, khác tên nhau; khớp xương luôn hữu hạn và không lún sàn', () {
      for (final e in exercises) {
        expect(e.mistakes.length, greaterThanOrEqualTo(2), reason: e.id);
        expect({for (final m in e.mistakes) m.title}.length, e.mistakes.length);
        for (final m in [e.move, for (final x in e.mistakes) x.move]) {
          for (var i = 0; i <= 40; i++) {
            final j = m.at(m.seconds * i / 40);
            for (final p in [j.hip, j.neck, j.head, j.handN, j.handF, j.footN, j.footF, j.kneeN, j.elbowN]) {
              expect(p.isFinite, isTrue, reason: e.id);
              expect(p.dy, greaterThan(-.03), reason: '${e.id} lún sàn');
            }
          }
        }
      }
      expect(Spot.values.where((s) => mistakesAt(s).isNotEmpty).length, greaterThanOrEqualTo(6));
    });

    test('bữa nào cũng có món, kể cả ăn chay', () {
      for (final g in Goal.values) {
        for (final veg in [true, false]) {
          for (var d = 0; d < 14; d++) {
            final m = menuFor(DateTime(2026, 1, 1 + d), g, veg);
            expect({for (final x in m) x.slot}, Slot.values.toSet());
            if (veg) expect(m.every((x) => x.veg), isTrue);
          }
        }
      }
      expect(shoppingList(meals)['Eggs'], greaterThan(1));
    });
  });

  group('mục tiêu ăn uống an toàn', () {
    test('dưới 18 tuổi không có số calo', () => expect(Profile(age: 16).targets(), isNull));
    test('gầy thì không cắt giảm', () {
      final p = Profile(cm: 170, kg: 48, goal: Goal.lose), keep = Profile(cm: 170, kg: 48);
      expect(p.targets()!.kcal, keep.targets()!.kcal);
      expect(p.targets()!.note, isNotNull);
    });
    test('không xuống dưới mức sàn', () => expect(Profile(sex: Sex.female, age: 80, cm: 145, kg: 45, goal: Goal.lose, activity: Activity.desk).targets()!.kcal, greaterThanOrEqualTo(1200)));
  });

  group('dữ liệu', () {
    test('kế hoạch tiến từng buổi, lưu rồi mở lại vẫn đúng', () async {
      var now = DateTime(2026, 3, 4, 9);
      final s = AppStore(clock: () => now);
      await s.startPlan('zero');
      expect(s.planDay, 0);
      await s.finishWorkout(workoutOf('quick')!, 2, 300);
      expect(s.planDone, 0, reason: 'bài khác thì không tính');
      await s.finishWorkout(workoutOf('start')!, 2, 600, whole: false, part: .3);
      expect(s.planDone, 0, reason: 'bỏ dở thì không tính');
      await s.finishWorkout(workoutOf('start')!, 2, 600);
      expect(s.planDone, 1);
      expect(s.planDay, 2);
      await s.setFood(Portion.veg, 3);
      await s.setWater(5);
      await s.setWeight(64.5);
      await s.toggleHabit('sleep');
      final b = AppStore(clock: () => now);
      await b.load();
      expect(b.planDone, 1);
      expect(b.today.sessions.length, 3);
      expect(b.today.food[Portion.veg], 3);
      expect(b.today.water, 5);
      expect(b.profile.kg, 64.5);
      now = DateTime(2026, 3, 5);
      expect(b.today.water, 0, reason: 'sang ngày mới thì về trống');
      expect(b.activeDays(now), 1);
      await b.erase();
      final c = AppStore(clock: () => now);
      await c.load();
      expect(c.onboarded, isFalse);
      expect(c.weekMinutes(now), 0);
    });

    test('lộ trình: tập trọn buổi thì tự đánh dấu, xong ngày thì nghỉ tới mai, lưu lại và làm lại được', () async {
      var now = DateTime(2026, 3, 4, 9);
      final s = AppStore(clock: () => now)..bestQuiz = 7;
      final p = pathOf('back')!;
      await s.startPath('back');
      expect(s.pathNext(p), 0);
      await s.finishWorkout(p.workout(0), 1, 60, whole: false);
      expect(s.taskDone('back', 0, Task.move), isFalse, reason: 'bỏ dở thì chưa tính');
      await s.finishWorkout(p.workout(0), 1, 120);
      expect(s.taskDone('back', 0, Task.move), isTrue);
      expect(s.pathRestToday, isFalse);
      await s.toggleTask('back', 0, Task.read);
      await s.toggleTask('back', 0, Task.act);
      expect((s.pathNext(p), s.pathRestToday), (1, true));
      await s.toggleTask('back', 0, Task.act);
      expect((s.pathNext(p), s.pathRestToday), (0, false));
      await s.toggleTask('back', 0, Task.act);
      await s.quizzed('backpain', 2);
      await s.quizzed('backpain', 1);
      now = DateTime(2026, 3, 5);
      final b = AppStore(clock: () => now);
      await b.load();
      expect((b.pathId, b.pathNext(p), b.pathRestToday, b.quizBest['backpain'], b.bestQuiz), ('back', 1, false, 2, 7));
      for (var d = 1; d < 7; d++) {
        for (final t in p.days[d].tasks) {
          await b.toggleTask('back', d, t);
        }
      }
      expect((b.pathNext(p), b.pathsFinished), (null, 1));
      await b.restartPath('back');
      expect(b.pathDaysDone(p), 0);
      await b.startPath('two');
      b.profile = b.profile..age = 16;
      expect(b.path, isNull, reason: 'dưới 18 không thấy lộ trình cặp đôi');
      await b.erase();
      expect((b.pathId, b.quizBest.length), (null, 0));
    });

    test('huy hiệu, thử thách, kiểm tra thể lực, tập thở lưu lại được và xóa sạch được', () async {
      var now = DateTime(2026, 3, 4, 9);
      final s = AppStore(clock: () => now);
      int earned(AppStore a) => awards.where((x) => x.value(a) >= x.goal).length;
      expect(earned(s), 0);
      await s.addSession(const Session('run', 'Running', 30, 200));
      await s.toggleDare();
      await s.toggleHabit('sleep');
      expect(s.bestHabitDay, 1, reason: 'thử thách không tính là thói quen');
      await s.addCheck('push', 10);
      await s.addCheck('push', 12);
      now = DateTime(2026, 4, 1);
      await s.addCheck('push', 15);
      await s.breathed();
      await s.markRead('plate');
      final b = AppStore(clock: () => now);
      await b.load();
      expect(b.checks['push'], [('2026-03-04', 12), ('2026-04-01', 15)]);
      expect((b.breaths, b.guidesRead.length, b.dareDays, b.totalSessions), (1, 1, 1, 1));
      expect(earned(b), 1);
      await b.erase();
      final c = AppStore(clock: () => now);
      await c.load();
      expect((c.breaths, c.guidesRead.length, c.checks.length, c.totalSessions), (0, 0, 0, 0));
    });

    test('tuần có đổi giờ mùa hè vẫn đủ 7 ngày', () {
      final m = weekStart(DateTime(2026, 3, 29));
      expect({for (var i = 0; i < 7; i++) dayKey(addDays(m, i))}.length, 7);
    });

    test('file hỏng thì mở app trống chứ không sập', () async {
      SharedPreferences.setMockInitialValues({'limbry_v1': '{oops', 'limbry_life_v1': '[1]'});
      await AppStore().load();
      await LifeStore().load();
    });

    test('lịch nhắc không vượt giới hạn 64 của iOS', () {
      final p = ReminderPrefs()
        ..train = true
        ..water = true
        ..breaks = true;
      expect(planNudges(p).length, inInclusiveRange(1, 60));
      expect(planNudges(ReminderPrefs()), isEmpty);
    });
  });

  test('các đoạn của buổi tập cộng lại đúng thời lượng', () {
    for (final w in workouts) {
      for (final r in [1, 3]) {
        final p = phasesOf(w, r);
        expect(p.first.rest, isTrue);
        expect(p.last.rest, isFalse);
        expect(p.skip(1).fold<int>(0, (s, x) => s + x.seconds), w.secondsFor(r), reason: w.id);
      }
    }
  });

  group('chơi tay', () {
    void run(DrillEngine g, void Function() play) {
      for (var i = 0; i < 60 * 90 && !g.done; i++) {
        g.tick(1 / 60);
        play();
      }
      expect(g.done, isTrue);
      expect(g.hits.length, g.total);
    }

    test('bấm đúng thì điểm tối đa', () {
      for (final d in [Drill.strength, Drill.cardio]) {
        final g = DrillEngine(d);
        run(g, () {
          if ((g.value - DrillEngine.center[d]!).abs() < g.perfect * .9) g.press();
        });
        expect(g.score, 1, reason: d.name);
      }
      final g = DrillEngine(Drill.mobility);
      run(g, () {
        if (!g.holding) g.press();
        if (g.value >= .82) g.release();
      });
      expect(g.score, 1);
    });

    test('không bấm nhịp nào hoặc giữ mãi thì 0 điểm, vẫn kết thúc', () {
      final c = DrillEngine(Drill.cardio);
      run(c, () {});
      expect(c.score, 0);
      final m = DrillEngine(Drill.mobility);
      run(m, m.press);
      expect(m.score, 0);
    });
  });

  group('Life Up', () {
    test('tập liền hai ngày cùng nhóm cơ thì chỉ được một nửa; nghỉ thì hồi', () {
      final l = LifeStore(random: math.Random(1));
      l.train(Drill.strength, 1, realToday: false);
      final first = l.stats[Stat.strength]! - 8;
      final before = l.stats[Stat.strength]!;
      l.train(Drill.strength, 1, realToday: false);
      expect(l.stats[Stat.strength]! - before, lessThan(first * .6));
      l.rest();
      expect(l.sore(Drill.strength), isFalse);
    });

    test('chơi đều thì lên đỉnh cả nghề lẫn tình trong một quãng hợp lý', () {
      final l = LifeStore(random: math.Random(3))..begin(const Look(), const Look(skin: 2));
      var guard = 0;
      while (!(l.jobDone && l.loveDone) && guard++ < 1500) {
        if (l.energy < 30) {
          l.coins >= 6 && guard.isEven ? l.eat(0) : l.rest();
          continue;
        }
        if (l.moment case final Moment m) l.choose(m.choices[guard % 2]);
        for (final g in shop) {
          if (l.coins > g.price + 20) l.buy(g);
        }
        final weak = [Drill.strength, Drill.cardio, Drill.mobility].where((d) => !l.sore(d)).toList()
          ..sort((a, b) => l.stat(a.stat).compareTo(l.stat(b.stat)));
        switch (guard % 3) {
          case 0 when weak.isNotEmpty:
            l.train(weak.first, .8, realToday: false);
          case 1 when !l.jobDone:
            l.work(.8);
          case _ when !l.loveDone:
            l.date(dates.lastWhere(l.dateOpen), 3);
          default:
            l.rest();
        }
        expect(l.energy, inInclusiveRange(0, 100));
        expect(l.coins, greaterThanOrEqualTo(0));
      }
      expect(l.jobDone && l.loveDone, isTrue, reason: 'kẹt ở ngày ${l.day}: cấp ${l.level}, tình ${l.stage}, ${l.stats}');
      expect(l.day, inInclusiveRange(15, 250));
      // ignore: avoid_print
      print('Xong ở ngày ${l.day}');
    });

    test('mua đồ trừ đúng xu, có tác dụng, không mua hai lần; tình huống lưu lại được', () async {
      final l = LifeStore(random: math.Random(5))..begin(const Look(), const Look());
      final bike = shop.firstWhere((g) => g.id == 'bike');
      l.coins = 79;
      expect(l.buy(bike), isFalse);
      l.coins = 200;
      expect(l.buy(bike), isTrue);
      expect((l.coins, l.workCost), (120, 14));
      expect(l.buy(bike), isFalse);
      for (var i = 0; i < 3; i++) {
        l.rest();
      }
      expect(l.moment, isNotNull);
      await l.save();
      final b = LifeStore();
      await b.load();
      expect(b.has('bike'), isTrue);
      expect(b.moment, l.moment);
      expect(b.choose(b.moment!.choices.first), isNotNull);
      expect(b.moment, isNull);
      expect(b.choose(moments.first.choices.first), isNull);
      await b.reset();
      expect(b.owned, isEmpty);
    });

    test('không tập thì không lên chức được mãi', () {
      final l = LifeStore(random: math.Random(3));
      for (var i = 0; i < 60; i++) {
        l.work(.3);
      }
      expect(l.level, lessThan(3));
      expect(l.xp, lessThanOrEqualTo(l.xpNeed));
    });

    test('thưởng tập thật chỉ một lần mỗi ngày, lưu lại được', () async {
      final l = LifeStore();
      expect(l.claimReal('2026-01-01'), isTrue);
      expect(l.claimReal('2026-01-01'), isFalse);
      l.work(1);
      await l.save();
      final b = LifeStore();
      await b.load();
      expect(b.claimReal('2026-01-01'), isFalse);
      expect(b.coins, l.coins);
      expect(b.xp, l.xp);
    });

    test('mỗi câu hẹn hò có đúng một cách trả lời tốt nhất', () {
      for (final d in dates) {
        expect(d.talks.length, 2);
        for (final t in d.talks) {
          expect(t.choices.where((c) => c.$2 == 2).length, 1, reason: t.line);
        }
      }
    });
  });
}
