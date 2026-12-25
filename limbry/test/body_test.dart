// Phần "Body today": sáng, tối dần, ghép buổi tập, chỗ đau, nghề, tổng kết tuần.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:limbry/models/aches.dart';
import 'package:limbry/models/body_today.dart';
import 'package:limbry/models/exercises.dart';
import 'package:limbry/models/guides.dart';
import 'package:limbry/models/jobs.dart';
import 'package:limbry/models/muscles.dart';
import 'package:limbry/models/pose.dart';
import 'package:limbry/models/sports.dart';
import 'package:limbry/services/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kho dữ liệu với đồng hồ chỉnh được, ghi buổi tập vào một ngày bất kỳ.
class Lab {
  static final base = DateTime(2026, 5, 13, 10);
  DateTime time = base;
  late final s = AppStore(clock: () => time);

  Future<void> on(DateTime day, Future<void> Function() f) async {
    time = day.add(const Duration(hours: 10));
    await f();
    time = base;
  }

  Future<void> train(DateTime day, List<String> moves, {String id = 'x', int minutes = 10, int kcal = 40}) => on(day, () => s.addSession(Session(id, id, minutes, kcal, moves)));
  Future<void> feel(DateTime day, Feel f) => on(day, () => s.setFeel(f));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final ids = {for (final e in exercises) e.id};

  test('mọi mã trong phần mới đều có thật', () {
    for (final e in avoid.entries) {
      expect(ids, containsAll(e.value), reason: e.key.name);
    }
    expect(ids, containsAll(hardMoves));
    expect(ids, containsAll(jumpMoves));
    expect(sportWork.keys.toSet(), {for (final x in sports) x.id});
    expect({for (final a in aches) a.id}.length, aches.length);
    for (final a in aches) {
      expect(a.source.$2, startsWith('https://'));
      expect(a.doctor, isNotEmpty, reason: a.id);
      expect(avoid.keys, contains(a.spot));
      for (final w in [a.ease, a.strong]) {
        expect(ids, containsAll({for (final x in w.steps) x.id}), reason: w.id);
        expect(w.minutes, inInclusiveRange(1, 12), reason: w.id);
      }
    }
    expect({for (final j in jobs) j.id}.length, jobs.length);
    for (final j in jobs) {
      for (final w in [j.warm, j.undo]) {
        expect(ids, containsAll({for (final x in w.steps) x.id}), reason: w.id);
        expect(w.minutes, inInclusiveRange(1, 12), reason: w.id);
      }
      for (final a in j.aches) {
        expect(acheOf(a), isNotNull, reason: '${j.id} $a');
      }
      for (final g in j.guides) {
        expect(guideOf(g).adult, isFalse, reason: '${j.id} $g');
      }
    }
  });

  test('bài dịu một chỗ đau không chứa động tác cần tránh ở chỗ đó', () {
    // Chân nặng không phải chấn thương: nhấc chân và nhón mũi chính là việc cần làm.
    for (final a in aches.where((a) => a.id != 'heavylegs')) {
      final bad = {for (final x in a.ease.steps) x.id}.intersection(avoid[a.spot]!);
      expect(bad, isEmpty, reason: a.id);
    }
  });

  test('tập hai ngày thì cơ sáng hẳn, nghỉ đủ lâu thì tối; giãn cơ không làm sáng', () async {
    final l = Lab(), s = l.s, now = addDays(s.now, 0);
    expect(BodyState(s, now).percent, 0);
    await l.train(now, ['squat']);
    expect(BodyState(s, now).levels[Muscle.quads], .5);
    await l.train(now, ['squat']);
    expect(BodyState(s, now).levels[Muscle.quads], .5, reason: 'hai buổi cùng ngày vẫn là một ngày');
    await l.train(addDays(now, -6), ['squat']);
    expect(BodyState(s, now).lit, contains(Muscle.quads));
    expect(BodyState.fading(s), contains(Muscle.quads));
    expect(BodyState(s, addDays(now, 1)).levels[Muscle.quads], .5);
    expect(BodyState(s, addDays(now, 7)).levels[Muscle.quads], 0);
    final t = Lab();
    await t.train(now, ['calfstretch', 'child'], kcal: 15);
    expect(t.s.today.sessions, isNotEmpty);
    expect(BodyState(t.s, now).percent, 0);
  });

  test('tim: 150 phút vừa hoặc 75 phút mạnh là đủ', () async {
    final l = Lab(), m = Lab(), now = addDays(l.s.now, 0), kg = l.s.profile.kg;
    await l.train(now, [], id: 'walk', minutes: 150, kcal: (4 * kg * 150 / 60).round());
    await m.train(now, [], id: 'run', minutes: 75, kcal: (9 * kg * 75 / 60).round());
    expect(BodyState(l.s, now).levels[Muscle.heart], 1);
    expect(BodyState(m.s, now).levels[Muscle.heart], 1);
  });

  test('buổi tập theo ngày: mọi cách chọn chỗ mỏi, thời gian, tuổi, dụng cụ đều ra buổi đúng luật', () async {
    final spots = avoid.keys.toList();
    for (final trained in [false, true]) {
      for (final minor in [false, true]) {
        final l = Lab(), s = l.s;
        s.profile.age = minor ? 15 : 30;
        if (trained) {
          for (var i = 1; i < 20; i++) {
            await l.train(addDays(addDays(s.now, 0), -i), ['squat', 'pushup']);
          }
        }
        for (var mask = 0; mask < 1 << spots.length; mask++) {
          final sore = {for (var i = 0; i < spots.length; i++) if (mask >> i & 1 == 1) spots[i]};
          final f = Feel(sleep: mask % 3, energy: mask ~/ 3 % 3, minutes: dayLengths[mask ~/ 2 % 4], sore: sore, weights: mask % 5 == 0, jumps: mask % 2 == 0);
          final p = planToday(s, f), used = {for (final x in p.workout.steps) x.id};
          expect(p.workout.steps, isNotEmpty);
          expect(ids, containsAll(used));
          for (final x in sore) {
            expect(used.intersection(avoid[x]!), isEmpty, reason: '$sore');
          }
          if (minor) expect(used, isNot(contains('pelvic')));
          if (!f.jumps || f.easy) expect(used.intersection(jumpMoves), isEmpty);
          if (!trained || f.easy) expect(used.intersection(hardMoves), isEmpty);
          if (!trained) expect([for (final id in used) if (exerciseOf(id).level > 1) id], isEmpty);
          if (!f.weights) expect(used.intersection({'curl', 'press', 'lateral', 'frontraise', 'swing'}), isEmpty);
          expect({for (final x in p.main) x.id}.length, p.main.length);
          expect(p.workout.minutes, lessThanOrEqualTo(f.minutes + 2), reason: '${f.toJson()}');
          expect([for (final x in planToday(s, f).workout.steps) x.id], [for (final x in p.workout.steps) x.id]);
        }
      }
    }
  });

  test('không có gì đau thì buổi đủ dài, và tập theo đúng gợi ý một tuần sẽ sáng gần hết', () async {
    final l = Lab(), s = l.s, now = addDays(s.now, 0);
    for (final m in dayLengths) {
      expect(planToday(s, Feel(minutes: m)).workout.minutes, greaterThanOrEqualTo((m * .75).floor()), reason: '$m');
    }
    for (final weights in [false, true]) {
      final w = Lab();
      for (var i = 6; i >= 0; i--) {
        await w.on(addDays(now, -i), () => w.s.finishWorkout(planToday(w.s, Feel(weights: weights)).workout, 1, 600));
      }
      expect(BodyState(w.s, now).percent, greaterThan(70));
    }
  });

  test('chọn nghề thì buổi tập có việc cho cơ nghề đó cần', () async {
    final l = Lab(), s = l.s;
    for (var i = 0; i < newFor; i++) {
      await l.train(addDays(addDays(s.now, 0), -10), [], id: 'taichi');
    }
    for (final j in jobs) {
      s.profile.job = j.id;
      final p = planToday(s, const Feel(minutes: 30, weights: true));
      final used = {for (final x in p.main) ...[...workOf(x.id).main, ...workOf(x.id).help]};
      expect(used.where(j.build.contains).length, greaterThanOrEqualTo(2), reason: j.id);
      expect(p.why.join(), contains(j.name.toLowerCase()));
    }
  });

  test('lưu và mở lại: cảm giác, động tác, nghề, kỷ lục; bản cũ vẫn đọc được', () async {
    final a = AppStore()..onboarded = true;
    a.profile.job = 'nurse';
    await a.setFeel(const Feel(sleep: 0, energy: 2, minutes: 5, sore: {Spot.back, Spot.knee}, weights: true));
    await a.finishWorkout(planToday(a, a.lastFeel).workout, 1, 300);
    final b = AppStore();
    await b.load();
    expect(b.today.feel!.toJson(), a.today.feel!.toJson());
    expect(b.profile.job, 'nurse');
    expect(b.today.sessions.single.moves, isNotEmpty);
    expect(b.bestLit, a.bestLit);
    expect(b.bestLit, greaterThan(0));
    expect(BodyState(b, b.now).percent, BodyState(a, a.now).percent);
    final old = Session.fromJson(jsonDecode('["start","Start here",10,50]') as List);
    expect(old.moves, isEmpty);
    expect(dayCredit(DayLog()..sessions.add(old)), isNotEmpty);
    expect(Feel.fromJson([9, -1, 7, ['back', 'tail'], 1, true]).toJson(), [2, 0, 10, ['back'], false, true]);
  });

  test('tổng kết tuần: chỉ nói về năng lượng khi đủ dữ liệu', () async {
    final l = Lab(), s = l.s, monday = addDays(weekStart(s.now), -7);
    expect(WeekReport(s, monday).empty, isTrue);
    await l.train(monday, ['squat', 'row'], minutes: 20, kcal: 80);
    await l.feel(addDays(monday, 1), const Feel(energy: 2));
    final r = WeekReport(s, monday);
    expect((r.days, r.minutes, r.energy, r.effect), (1, 20, 2.0, null));
    expect(r.end.percent, greaterThan(r.before.percent));
    for (var i = 2; i < 22; i++) {
      final d = addDays(monday, -i);
      if (i.isEven) await l.train(d, ['squat']);
      await l.feel(d, Feel(energy: i.isEven ? 0 : 2));
    }
    final (after, rest) = WeekReport(s, monday).effect!;
    expect(after, greaterThan(rest));
  });
}
