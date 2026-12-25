import 'dart:math' as math;

import '../services/app_store.dart';
import 'exercises.dart';
import 'jobs.dart';
import 'muscles.dart';
import 'paths.dart';
import 'pose.dart';
import 'workouts.dart';

/// Người dùng thấy thế nào hôm nay. [sleep] và [energy]: 0 kém, 1 vừa, 2 tốt.
class Feel {
  const Feel({this.sleep = 1, this.energy = 1, this.minutes = 10, this.sore = const {}, this.weights = false, this.jumps = false});
  final int sleep, energy, minutes;
  final Set<Spot> sore;
  final bool weights, jumps;

  bool get easy => sleep == 0 || energy == 0;
  bool get rest => sleep == 0 && energy == 0;

  Feel copy({int? sleep, int? energy, int? minutes, Set<Spot>? sore, bool? weights, bool? jumps}) => Feel(
      sleep: sleep ?? this.sleep, energy: energy ?? this.energy, minutes: minutes ?? this.minutes, sore: sore ?? this.sore, weights: weights ?? this.weights, jumps: jumps ?? this.jumps);

  List<Object> toJson() => [sleep, energy, minutes, [for (final s in sore) s.name], weights, jumps];
  static Feel fromJson(List j) => Feel(
      sleep: (j[0] as num).toInt().clamp(0, 2), energy: (j[1] as num).toInt().clamp(0, 2),
      minutes: dayLengths.contains(j[2]) ? j[2] as int : 10,
      sore: {for (final s in j[3] as List) ?Spot.values.asNameMap()[s]}, weights: j[4] == true, jumps: j[5] == true);
}

/// Độ dài chọn được. Từ [paidMinutes] trở lên cần PRO.
const dayLengths = [5, 10, 20, 30], paidMinutes = 20;

/// Khuyến nghị của WHO mà cả phần này dựa vào.
const litSource = ('Physical activity, World Health Organization', 'https://www.who.int/news-room/fact-sheets/detail/physical-activity');
const heartGoal = 150, daysPerMuscle = 2;

/// Môn thể thao làm việc nhóm cơ nào: (chính, phụ). Tim tính riêng theo số phút.
const sportWork = <String, (List<Muscle>, List<Muscle>)>{
  'walk': ([], [Muscle.shins, Muscle.calves, Muscle.glutes, Muscle.hipSide]),
  'run': ([Muscle.calves], [Muscle.shins, Muscle.glutes, Muscle.quads, Muscle.hamstrings, Muscle.hipSide, Muscle.hipFront]),
  'swim': ([Muscle.upperBack, Muscle.shoulders], [Muscle.chest, Muscle.triceps, Muscle.deepCore, Muscle.hipFront]),
  'bike': ([Muscle.quads], [Muscle.glutes, Muscle.hamstrings, Muscle.calves]),
  'badminton': ([Muscle.calves], [Muscle.quads, Muscle.shoulders, Muscle.grip, Muscle.glutes]),
  'football': ([Muscle.quads, Muscle.calves], [Muscle.hamstrings, Muscle.innerThigh, Muscle.hipFront, Muscle.glutes]),
  'box': ([Muscle.shoulders, Muscle.sides], [Muscle.triceps, Muscle.upperBack, Muscle.calves, Muscle.chest]),
  'rope': ([Muscle.calves], [Muscle.quads, Muscle.grip, Muscle.shoulders]),
  'yoga': ([Muscle.deepCore], [Muscle.shoulders, Muscle.hipSide, Muscle.lowerBack]),
  'dance': ([Muscle.calves], [Muscle.quads, Muscle.hipSide, Muscle.sides]),
  'gym': ([Muscle.quads, Muscle.chest, Muscle.upperBack], [Muscle.glutes, Muscle.shoulders, Muscle.biceps, Muscle.triceps, Muscle.grip, Muscle.lowerBack]),
  'hike': ([Muscle.quads, Muscle.glutes], [Muscle.shins, Muscle.calves, Muscle.hipSide, Muscle.hamstrings]),
  'tabletennis': ([], [Muscle.quads, Muscle.shoulders, Muscle.sides, Muscle.grip]),
  'tennis': ([Muscle.shoulders, Muscle.calves], [Muscle.quads, Muscle.sides, Muscle.grip, Muscle.glutes]),
  'pickleball': ([], [Muscle.quads, Muscle.calves, Muscle.shoulders, Muscle.grip]),
  'basketball': ([Muscle.calves, Muscle.quads], [Muscle.glutes, Muscle.shoulders, Muscle.hipSide]),
  'volleyball': ([Muscle.quads, Muscle.shoulders], [Muscle.calves, Muscle.glutes, Muscle.triceps]),
  'climb': ([Muscle.grip, Muscle.upperBack], [Muscle.biceps, Muscle.shoulders, Muscle.belly, Muscle.calves]),
  'martial': ([Muscle.sides, Muscle.hipFront], [Muscle.quads, Muscle.shoulders, Muscle.innerThigh, Muscle.glutes]),
  'taichi': ([], [Muscle.quads, Muscle.hipSide, Muscle.deepCore]),
  'rowing': ([Muscle.upperBack, Muscle.quads], [Muscle.hamstrings, Muscle.glutes, Muscle.biceps, Muscle.grip, Muscle.lowerBack]),
  'skate': ([Muscle.hipSide, Muscle.glutes], [Muscle.quads, Muscle.innerThigh, Muscle.calves]),
  'golf': ([], [Muscle.sides, Muscle.hipSide, Muscle.grip, Muscle.lowerBack]),
  'paddle': ([Muscle.sides, Muscle.upperBack], [Muscle.shoulders, Muscle.deepCore, Muscle.quads]),
  'garden': ([], [Muscle.glutes, Muscle.lowerBack, Muscle.grip, Muscle.quads]),
};

const _posture = {'desk', 'phone'};

/// Động tác của một buổi cũ chưa ghi kèm danh sách động tác.
Iterable<String> movesOf(String id) {
  final way = RegExp(r'^way_(\w+)_(\d)$').firstMatch(id);
  final p = way == null ? null : pathOf(way[1]);
  final w = p != null ? p.workout(int.parse(way![2]!)) : workoutOf(id);
  return [for (final s in w?.steps ?? const <Step>[]) s.id];
}

/// Phần sáng mà một ngày tập mang lại: cơ chính 1, cơ phụ một nửa. Động tác giãn không tính.
Map<Muscle, double> dayCredit(DayLog d) {
  final out = <Muscle, double>{};
  void add(Iterable<Muscle> l, double v) {
    for (final m in l) {
      if (m != Muscle.heart) out[m] = math.max(out[m] ?? 0, v);
    }
  }

  for (final s in d.sessions) {
    if (sportWork[s.id] case (final main, final help)) {
      add(main, 1);
      add(help, .5);
      continue;
    }
    for (final id in s.moves.isEmpty ? movesOf(s.id) : s.moves) {
      final w = muscleWork[id];
      if (w == null || w.stretch || _posture.contains(id)) continue;
      add(w.main, 1);
      add(w.help, .5);
    }
  }
  return out;
}

/// Phút vận động vừa phải của một ngày; vận động mạnh tính gấp đôi như WHO.
double heartMinutes(DayLog d, double kg) => d.sessions.fold(0, (sum, s) {
      final met = s.minutes == 0 ? 0 : s.kcal * 60 / (kg * s.minutes);
      return sum + (met >= 6 ? 2 : met >= 2.8 ? 1 : 0) * s.minutes;
    });

/// Trạng thái cả cơ thể trong 7 ngày kết thúc ở [day].
class BodyState {
  BodyState._(this.levels, this.minutes, this.last);
  final Map<Muscle, double> levels;
  final int minutes;

  /// Số ngày từ lần tập chính gần nhất trong 30 ngày, thiếu là chưa có.
  final Map<Muscle, int> last;

  factory BodyState(AppStore s, DateTime day) {
    final sum = <Muscle, double>{}, last = <Muscle, int>{};
    var minutes = 0.0;
    for (var i = 0; i < 30; i++) {
      final log = s.day(addDays(day, -i)), credit = dayCredit(log);
      credit.forEach((m, v) {
        if (i < 7) sum[m] = (sum[m] ?? 0) + v;
        if (v >= 1) last.putIfAbsent(m, () => i);
      });
      if (i >= 7) continue;
      final h = heartMinutes(log, s.profile.kg);
      if (h > 0) last.putIfAbsent(Muscle.heart, () => i);
      minutes += h;
    }
    return BodyState._({
      for (final m in Muscle.values)
        if (!s.profile.minor || m != Muscle.pelvicFloor) m: m == Muscle.heart ? math.min(1, minutes / heartGoal) : math.min(1, (sum[m] ?? 0) / daysPerMuscle),
    }, minutes.round(), last);
  }

  int get percent => levels.isEmpty ? 0 : (levels.values.fold(0.0, (a, b) => a + b) / levels.length * 100).round();
  List<Muscle> get lit => [for (final e in levels.entries) if (e.value >= 1) e.key];
  List<Muscle> get dark => [for (final e in levels.entries) if (e.value == 0) e.key];

  /// Cơ sẽ tối bớt vào ngày mai nếu hôm nay nghỉ.
  static List<Muscle> fading(AppStore s) {
    final a = BodyState(s, s.now), b = BodyState(s, addDays(s.now, 1));
    return [for (final e in a.levels.entries) if (e.key != Muscle.heart && b.levels[e.key]! < e.value) e.key];
  }
}

/// Động tác nên tránh khi một chỗ đang khó chịu.
const avoid = <Spot, Set<String>>{
  Spot.neck: {'crunch', 'bicycle', 'press', 'superman', 'burpee', 'pike', 'downdog', 'hollow', 'legraise', 'cobra', 'rope', 'squatjump'},
  Spot.shoulder: {'pushup', 'press', 'dip', 'pike', 'lateral', 'incline', 'floorpress', 'burpee', 'plank', 'downdog', 'bear', 'climber', 'jack', 'jab', 'frontraise', 'angel', 'plankreach', 'rope', 'triceps', 'counter', 'superman', 'swing'},
  Spot.elbow: {'pushup', 'dip', 'curl', 'triceps', 'press', 'floorpress', 'row', 'burpee', 'jab', 'pike', 'incline', 'counter', 'climber', 'hinge', 'slrdl', 'swing', 'frontraise'},
  Spot.wrist: {'pushup', 'plank', 'climber', 'bear', 'birddog', 'burpee', 'pike', 'dip', 'downdog', 'cobra', 'incline', 'floorpress', 'curl', 'catcow', 'kickback', 'plankreach', 'rope', 'counter', 'row', 'press', 'triceps', 'hinge', 'slrdl', 'swing'},
  Spot.back: {'hinge', 'slrdl', 'superman', 'legraise', 'bicycle', 'crunch', 'burpee', 'squatjump', 'row', 'goodmorning', 'hamstring', 'angel', 'hollow', 'cobra', 'swing', 'rope', 'jack', 'skater', 'plankreach', 'seatfold', 'knees', 'climber', 'buttkick'},
  Spot.hip: {'lunge', 'sidelunge', 'sumo', 'squatjump', 'skater', 'knees', 'climber', 'legraise', 'burpee', 'stepup', 'slrdl', 'kickback', 'sideleg', 'jack', 'march', 'seatmarch', 'hinge', 'goodmorning', 'swing', 'singlebridge', 'squat', 'wallsit'},
  Spot.knee: {'squat', 'lunge', 'stepup', 'wallsit', 'sidelunge', 'sumo', 'squatjump', 'skater', 'burpee', 'jack', 'knees', 'rope', 'climber', 'bear', 'quad', 'hipflexor', 'child', 'buttkick', 'kickback', 'sitstand', 'slrdl'},
  Spot.foot: {'calf', 'rope', 'jack', 'knees', 'skater', 'squatjump', 'burpee', 'slrdl', 'lunge', 'tree', 'climber', 'downdog', 'toeraise', 'buttkick', 'march', 'stepup', 'sidelunge'},
};

/// Bài khó chỉ đưa ra khi đã tập quen; bài nhảy chỉ khi người dùng cho phép.
const hardMoves = {'squatjump', 'burpee', 'pike', 'skater', 'slrdl', 'legraise', 'dip', 'bear', 'hollow', 'plankreach', 'climber', 'swing'};
const jumpMoves = {'jack', 'rope', 'squatjump', 'burpee', 'skater', 'knees', 'buttkick'};
const _never = {'run', 'desk', 'phone', 'liftbox', 'carry'};
const hardAfter = 12;

/// Mấy buổi đầu chỉ gồm động tác nhẹ, để ai cũng làm được trọn buổi.
const newFor = 4, _notYet = {'pushup', 'lunge', 'plank', 'sidelunge', 'wallsit', 'incline'};

class DayPlan {
  const DayPlan(this.workout, this.warm, this.main, this.sets, this.stretch, this.why);
  final Workout workout;
  final List<Step> warm, main, stretch;
  final int sets;
  final List<String> why;

  Set<Muscle> get works => {for (final s in main) ...workOf(s.id).main};
}

String joinMuscles(Iterable<Muscle> l, [int max = 3]) {
  final n = [for (final m in l.take(max)) m.label.toLowerCase()];
  return n.length < 2 ? n.join() : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';
}

String upFirst(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Ghép buổi tập cho đúng hôm nay. Cùng ngày, cùng câu trả lời thì luôn ra cùng một buổi.
DayPlan planToday(AppStore s, Feel f) {
  final state = BodyState(s, s.now), job = jobOf(s.profile.job);
  final banned = {..._never, for (final x in f.sore) ...avoid[x]!};
  final yesterday = {for (final d in [s.day(addDays(s.now, -1)), s.today]) for (final e in dayCredit(d).entries) if (e.value >= 1) e.key};
  final fresh = s.totalSessions < newFor;
  final skilled = s.totalSessions >= hardAfter && !f.easy;
  bool ok(Exercise e) =>
      !banned.contains(e.id) && !(fresh && (e.level > 1 || _notYet.contains(e.id))) && (f.weights || !e.gear.toLowerCase().contains('dumbbell') || e.gear.contains('optional')) && (f.jumps && !f.easy || !jumpMoves.contains(e.id)) && (skilled || !hardMoves.contains(e.id)) && (e.id != 'pelvic' || !s.profile.minor);

  final need = {for (final e in state.levels.entries) e.key: 1 - e.value + (job != null && job.build.contains(e.key) ? .35 : 0)};
  final pool = [for (final e in exercises) if (ok(e) && !workOf(e.id).stretch) e];
  final n = DateTime.utc(s.now.year, s.now.month, s.now.day).millisecondsSinceEpoch ~/ 86400000;
  double worth(Exercise e) {
    final w = workOf(e.id);
    // Chia cho số cơ để bài "cái gì cũng một chút" không luôn thắng.
    final v = w.main.fold(0.0, (a, m) => a + (need[m] ?? 0) - (yesterday.contains(m) ? .9 : 0)) / math.sqrt(w.main.length) + w.help.fold(0.0, (a, m) => a + (need[m] ?? 0)) * .15;
    final spin = (e.id.codeUnits.fold(n * 31, (a, c) => (a * 33 + c) & 0xFFFFFF) % 100) / 100;
    return v + spin * .35 - (f.easy && e.met > 5 ? 1 : 0);
  }

  Step step(Exercise e) => Step(e.id, (f.easy ? 30 : 40) + (e.sides ? 10 : 0), f.easy ? 30 : 20);
  final warm = [for (final id in const ['march', 'sitstand', 'catcow', 'sidebend', 'chintuck']) if (!banned.contains(id)) Step(id, 40, 10)].take(1).toList();
  final count = f.rest ? math.min(3, f.minutes ~/ 5 + 1) : switch (f.minutes) { 5 => 3, 10 => 4, 20 => 5, _ => 6 };
  final main = <Step>[];
  while (main.length < count) {
    final left = [for (final e in pool) if (!main.any((x) => x.id == e.id) && !warm.any((x) => x.id == e.id)) e];
    if (left.isEmpty) break;
    final best = left.reduce((a, b) => worth(b) > worth(a) ? b : a), w = workOf(best.id);
    main.add(step(best));
    for (final m in w.main) {
      need[m] = (need[m] ?? 0) - .7;
    }
    for (final m in w.help) {
      need[m] = (need[m] ?? 0) - .2;
    }
  }
  final used = {for (final x in main) ...workOf(x.id).main, for (final x in f.sore) ..._around[x]!};
  final loose = [for (final e in exercises) if (ok(e) && workOf(e.id).stretch) e]
    ..sort((a, b) {
      int hits(Exercise e) => workOf(e.id).main.where(used.contains).length * 2 + workOf(e.id).help.where(used.contains).length;
      final d = hits(b).compareTo(hits(a));
      return d != 0 ? d : a.id.compareTo(b.id);
    });
  final stretch = [for (final e in loose.take(f.rest ? 4 : f.minutes < 20 ? 1 : f.minutes < 30 ? 2 : 3)) Step(e.id, e.sides ? 50 : 40, 10)];

  int time(List<Step> l) => l.fold(0, (a, x) => a + x.work + x.rest);
  final room = f.minutes * 60 - time(warm) - time(stretch) + 15;
  final sets = main.isEmpty ? 0 : (room ~/ time(main)).clamp(1, f.rest ? 1 : f.easy ? 3 : 5);
  final steps = [...warm, for (var i = 0; i < sets; i++) ...main, ...stretch];

  final first = [for (final m in state.levels.keys) if (m != Muscle.heart && state.levels[m]! < .5 && main.any((x) => workOf(x.id).main.contains(m))) m]
    ..sort((a, b) => state.levels[a]!.compareTo(state.levels[b]!));
  final spared = [for (final m in yesterday) if (!main.any((x) => workOf(x.id).main.contains(m))) m];
  return DayPlan(
    Workout('today', 'Body today', 'Made for how you are today.', steps.isEmpty ? const [Step('chintuck', 40, 0)] : steps, rounds: 1),
    warm, main, sets, stretch,
    [
      if (fresh) 'Your first sessions use gentle moves. More choice comes after $newFor sessions.',
      if (first.isNotEmpty && s.totalSessions > 0) '${upFirst(joinMuscles(first))} got little work this week, so ${first.length == 1 ? 'that comes' : 'they come'} first.',
      if (spared.isNotEmpty) '${upFirst(joinMuscles(spared))} had their turn in the last day and can rest.',
      if (f.rest) 'Short night and little energy: easy moves, one set and more stretching.'
      else if (f.sleep == 0) 'Short night: shorter sets and longer breaks.'
      else if (f.energy == 0) 'Low energy: shorter sets and longer breaks.',
      if (f.sore.isNotEmpty) 'We left out moves that load your ${[for (final x in f.sore) _spot[x]!].join(', ')}.',
      if (job != null && main.any((x) => workOf(x.id).main.any(job.build.contains))) 'Extra work for muscles your job needs: ${job.name.toLowerCase()}.',
      if (skilled && main.any((x) => hardMoves.contains(x.id))) 'You have trained $hardAfter times or more, so there is a harder move in it.',
    ],
  );
}

const _spot = {Spot.neck: 'neck', Spot.shoulder: 'shoulders', Spot.elbow: 'elbows', Spot.wrist: 'wrists', Spot.back: 'back', Spot.hip: 'hips', Spot.knee: 'knees', Spot.foot: 'feet and shins'};
const _around = <Spot, List<Muscle>>{
  Spot.neck: [Muscle.neck, Muscle.chest], Spot.shoulder: [Muscle.chest], Spot.elbow: [Muscle.biceps], Spot.wrist: [Muscle.grip],
  Spot.back: [Muscle.lowerBack, Muscle.glutes], Spot.hip: [Muscle.glutes, Muscle.lowerBack], Spot.knee: [Muscle.hamstrings, Muscle.calves], Spot.foot: [Muscle.hamstrings],
};

/// Tổng kết tuần bắt đầu từ thứ Hai [monday].
class WeekReport {
  WeekReport(AppStore s, this.monday)
      : days = s.activeDays(monday), minutes = s.weekMinutes(monday), end = BodyState(s, addDays(monday, 6)), before = BodyState(s, addDays(monday, -1)),
        feels = [for (var i = 0; i < 7; i++) ?s.day(addDays(monday, i)).feel],
        effect = _effect(s, addDays(monday, 6));
  final DateTime monday;
  final int days, minutes;
  final BodyState end, before;
  final List<Feel> feels;

  /// Năng lượng trung bình (0-2) của ngày sau khi tập và ngày sau khi nghỉ, null là chưa đủ dữ liệu.
  final (double, double)? effect;

  bool get empty => days == 0 && feels.isEmpty;
  double? get sleep => _mean([for (final f in feels) f.sleep]);
  double? get energy => _mean([for (final f in feels) f.energy]);

  static double? _mean(List<int> l) => l.isEmpty ? null : l.fold(0, (a, b) => a + b) / l.length;

  /// Nhìn lại 8 tuần; mỗi bên cần ít nhất 5 ngày mới nói.
  static (double, double)? _effect(AppStore s, DateTime last) {
    final after = <int>[], rest = <int>[];
    for (var i = 0; i < 56; i++) {
      final f = s.day(addDays(last, -i)).feel;
      if (f != null) (s.day(addDays(last, -i - 1)).sessions.isEmpty ? rest : after).add(f.energy);
    }
    return after.length < 5 || rest.length < 5 ? null : (_mean(after)!, _mean(rest)!);
  }
}
