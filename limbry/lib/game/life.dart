import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/figure.dart';
import 'life_more.dart';

enum Stat {
  strength('Strength'), stamina('Stamina'), flexibility('Flexibility'), focus('Focus'), charm('Charm');

  const Stat(this.label);
  final String label;
}

/// Ba kiểu tập cũng là ba kiểu chơi tay.
enum Drill {
  strength('Strength', Stat.strength, 'Tap when the marker is in the green zone'),
  cardio('Cardio', Stat.stamina, 'Tap when the ring meets the circle'),
  mobility('Mobility', Stat.flexibility, 'Hold to breathe in, let go in the green zone');

  const Drill(this.label, this.stat, this.how);
  final String label, how;
  final Stat stat;
}

class Career {
  const Career(this.id, this.name, this.titles, this.needs, this.drill, this.move, this.lesson, {this.pro = false});
  final String id, name, move, lesson;
  final List<String> titles;

  /// Hai chỉ số nghề này dựa vào.
  final (Stat, Stat) needs;
  final Drill drill;
  final bool pro;

  /// Chỉ số cần có để lên cấp [level] (1..4).
  int need(int level) => 10 + level * 13;
}

const careers = [
  Career('office', 'Office', ['Intern', 'Assistant', 'Specialist', 'Team lead', 'Director'], (Stat.focus, Stat.flexibility), Drill.mobility, 'desk',
      'Feet flat, screen at eye level, and a short break every hour.'),
  Career('fire', 'Firefighter', ['Trainee', 'Firefighter', 'Engineer', 'Lieutenant', 'Captain'], (Stat.strength, Stat.stamina), Drill.strength, 'liftbox',
      'Lift with your legs and keep the load close to your body.'),
  Career('teacher', 'Teacher', ['Trainee', 'Teacher', 'Class lead', 'Deputy head', 'Head teacher'], (Stat.focus, Stat.charm), Drill.mobility, 'carry',
      'Your voice is a muscle, too. Drink water and breathe low.'),
  Career('nurse', 'Nurse', ['Student', 'Nurse', 'Senior nurse', 'Ward lead', 'Head of nursing'], (Stat.stamina, Stat.charm), Drill.cardio, 'march',
      'Move patients with a colleague and a sliding sheet, never with your back alone.', pro: true),
  Career('builder', 'Builder', ['Apprentice', 'Skilled worker', 'Foreperson', 'Site manager', 'Master builder'], (Stat.strength, Stat.focus), Drill.strength, 'hinge',
      'Two trips with half the load beat one trip and a week off.', pro: true),
  Career('chef', 'Chef', ['Kitchen helper', 'Line cook', 'Station chef', 'Sous chef', 'Head chef'], (Stat.stamina, Stat.focus), Drill.cardio, 'knees',
      'Long hours standing are easier with strong calves and good shoes.', pro: true),
  Career('coach', 'Fitness coach', ['Assistant', 'Class coach', 'Personal coach', 'Head coach', 'Studio owner'], (Stat.strength, Stat.charm), Drill.strength, 'squat',
      'Good coaches show the easier version first.', pro: true),
  Career('dance', 'Dancer', ['Student', 'Ensemble', 'Soloist', 'Principal', 'Choreographer'], (Stat.flexibility, Stat.charm), Drill.cardio, 'jack',
      'Dancers warm up before they stretch, never the other way round.', pro: true),
];

Career careerOf(String? id) => careers.firstWhere((c) => c.id == id, orElse: () => careers.first);

/// Một câu trong buổi hẹn: lựa chọn nào cũng được chơi tiếp, nhưng có cách tốt hơn.
class Talk {
  const Talk(this.line, this.choices);
  final String line;

  /// (câu trả lời, điểm 0..2, phản ứng)
  final List<(String, int, String)> choices;
}

class DateIdea {
  const DateIdea(this.name, this.about, this.stat, this.scene, this.talks, {this.stage = 0});
  final String name, about, scene;
  final Stat stat;
  final int stage;
  final List<Talk> talks;
}

const stages = ['Just met', 'Good friends', 'Dating', 'In love', 'Partners for life'];

const dates = [
  DateIdea('Morning jog', 'Two laps of the park, then lemonade.', Stat.stamina, 'park', [
    Talk('"Wait, my legs are done. You go ahead!"', [
      ('Slow down and walk together', 2, 'You catch your breath side by side. This is the nice part.'),
      ('Cheer from ten metres ahead', 1, 'It is sweet, but shouting makes it hard to talk.'),
      ('Finish your laps first', 0, 'You set a good time. The bench looks a bit lonely.'),
    ]),
    Talk('"Work was awful this week."', [
      ('"That sounds hard. What happened?"', 2, 'Listening first is often all that is needed.'),
      ('"You should just quit."', 0, 'Quick fixes can feel like nobody listened.'),
      ('"Mine too! Let me tell you..."', 1, 'You share something, though the turn was not yours yet.'),
    ]),
  ]),
  DateIdea('Market and cooking', 'Buy fresh things and cook dinner together.', Stat.focus, 'street', [
    Talk('The sauce burns. "Oh no, that was my fault."', [
      ('Laugh and order extra bread', 2, 'Mistakes are lighter when they are shared.'),
      ('"I told you to stir it."', 0, 'You were right. It did not help.'),
      ('Quietly start again alone', 1, 'Dinner is saved. Cooking together was the point, though.'),
    ]),
    Talk('"I do not really like mushrooms."', [
      ('"Thanks for telling me. What do you like?"', 2, 'Small honest answers make big ones easier later.'),
      ('"Try them, you will love mine!"', 0, 'A no about mushrooms is still a no.'),
      ('Pick them out of the pan', 1, 'Kind. Next time you will ask first.'),
    ]),
  ]),
  DateIdea('Dance night', 'Slow songs under the lights.', Stat.flexibility, 'evening', stage: 1, [
    Talk('A slow song starts. They look at the dance floor.', [
      ('"Would you like to dance?"', 2, 'Asking is confident, and the smile is real.'),
      ('Pull them onto the floor', 0, 'They step back. Asking first matters every time.'),
      ('Wait for them to ask', 1, 'You both wait. Half the song is gone.'),
    ]),
    Talk('"I am tired. Can we go home early?"', [
      ('"Of course. I will walk you home."', 2, 'Feeling safe with someone starts right here.'),
      ('"Just one more song, please."', 0, 'The second no should never be needed.'),
      ('"Okay..." with a long face', 1, 'You leave, but the mood leaves with you.'),
    ]),
  ]),
  DateIdea('Hill picnic', 'Carry the basket up, enjoy the view.', Stat.strength, 'park', stage: 1, [
    Talk('The basket is heavy. "Shall I take a side?"', [
      ('"Yes, let us share it."', 2, 'Being strong includes accepting help.'),
      ('"No, I can do it alone!"', 0, 'Your back disagrees by the second bend.'),
      ('Carry it halfway, then swap', 1, 'Fair and practical.'),
    ]),
    Talk('"Where do you see yourself in five years?"', [
      ('Answer honestly and ask back', 2, 'Now you know if you are walking the same way.'),
      ('Change the subject', 0, 'The question will come back.'),
      ('"With you, obviously."', 1, 'Charming, but they were asking about you.'),
    ]),
  ]),
  DateIdea('Lantern walk', 'A long talk through the old town.', Stat.charm, 'evening', stage: 2, [
    Talk('"I like being close to you. Can we take it slowly?"', [
      ('"Yes. Your pace is my pace."', 2, 'Trust grows when both people set the speed.'),
      ('"Why? Is something wrong?"', 1, 'Nothing is wrong. You ask, and then you listen.'),
      ('"But we have been dating for weeks."', 0, 'Time together is never a debt.'),
    ]),
    Talk('You forgot an important day.', [
      ('Say sorry and plan how to remember', 2, 'A real apology comes with a change.'),
      ('Buy a big present', 1, 'Lovely. The words were still missing.'),
      ('"You could have reminded me."', 0, 'That lantern just went out.'),
    ]),
  ]),
  DateIdea('Quiet evening in', 'Phones off, tea on, feet up.', Stat.focus, 'home', stage: 3, [
    Talk('"Lately we only talk about chores."', [
      ('"You are right. Friday is ours."', 2, 'Protected time keeps couples close.'),
      ('"There are a lot of chores."', 0, 'True, and not the point.'),
      ('Do the dishes at once', 1, 'Helpful. Now sit down and talk, too.'),
    ]),
    Talk('You disagree about money.', [
      ('Make tea and look at the numbers together', 2, 'Same side of the table, same side of the problem.'),
      ('Go silent until tomorrow', 0, 'Silence makes small numbers grow.'),
      ('"Let us each keep our own budget."', 1, 'It can work, once you have both agreed.'),
    ]),
  ]),
  ...moreDates,
];

/// Kết quả một hành động, để màn chơi đọc lên.
class Outcome {
  const Outcome(this.title, this.lines, {this.good = true});
  final String title;
  final List<String> lines;
  final bool good;
}

/// Trạng thái trò chơi Life Up. Một ngày có ba buổi, hết ba buổi thì ngủ.
class LifeStore extends ChangeNotifier {
  LifeStore({math.Random? random}) : _r = random ?? math.Random();
  final math.Random _r;
  static const _key = 'limbry_life_v1', slots = 3;
  static const slotNames = ['Morning', 'Afternoon', 'Evening'];

  Look _look = const Look();
  Look partner = const Look(skin: 2, hair: 2, hairColor: 1, shirt: 5);
  bool started = false;
  int day = 1, slot = 0, energy = 80, coins = 20;
  final stats = {for (final s in Stat.values) s: 8.0};
  String careerId = 'office';
  final _xp = <String, int>{}, _level = <String, int>{};
  int stage = 0, love = 0;

  /// Ngày trong game tập kiểu này gần nhất, để cơ bắp có thời gian hồi phục.
  final _last = <Drill, int>{};
  String? _bonusDay;
  final owned = <String>{};

  /// Tình huống đang chờ chọn, theo thứ tự trong [moments].
  int? _moment;
  Moment? get moment => _moment == null ? null : moments[_moment!];
  Future<void> _saving = Future.value();

  /// Thân hình nở dần theo sức mạnh.
  Look get look => _look.copyWith(build: .15 + stat(Stat.strength) / 100 * .85);
  Look get baseLook => _look;
  set baseLook(Look v) {
    _look = v;
    save();
  }

  int stat(Stat s) => stats[s]!.round();
  Career get career => careerOf(careerId);
  int get level => _level[careerId] ?? 0;
  int get xp => _xp[careerId] ?? 0;
  int get xpNeed => 60 + level * 45;
  int get loveNeed => 8 + stage * 5;
  bool get jobDone => level == career.titles.length - 1;
  bool get loveDone => stage == stages.length - 1;
  bool sore(Drill d) => _last[d] == day - 1 || _last[d] == day;

  static const trainCost = 22, dateCost = 14;
  bool has(String id) => owned.contains(id);
  int get workCost => has('bike') ? 14 : 18;
  int costOf(Drill d) => trainCost - (d == Drill.cardio && has('shoes') ? 5 : 0);

  void _add(Stat s, double v) => stats[s] = (stats[s]! + v).clamp(0, 100);

  /// Càng giỏi càng tăng chậm. Tập lại đúng nhóm cơ còn mỏi thì chỉ được một nửa.
  Outcome train(Drill d, double score, {required bool realToday}) {
    final tired = sore(d);
    var gain = (3 + 6 * score) * (1 - stats[d.stat]! / 130);
    if (tired) gain *= .5;
    if (realToday) gain *= 1.5;
    if (has(switch (d) { Drill.strength => 'bells', Drill.mobility => 'mat', _ => '' })) gain *= 1.15;
    _add(d.stat, gain);
    if (d == Drill.mobility) _add(Stat.focus, gain * .5);
    if (d == Drill.cardio) _add(Stat.charm, gain * .2);
    _last[d] = day;
    _spend(costOf(d) + (tired ? 6 : 0));
    return Outcome(score >= .8 ? 'Great session!' : score >= .5 ? 'Good work' : 'Rough session', [
      '${d.stat.label} +${gain.toStringAsFixed(1)}',
      if (d == Drill.mobility) 'Focus +${(gain * .5).toStringAsFixed(1)}',
      if (realToday) 'You really trained today: gains x1.5',
      if (tired) 'Still sore from last time, so only half the gain. Rest a day between similar sessions.',
    ], good: score >= .5);
  }

  Outcome work(double score) {
    final c = career, before = level;
    final fit = (stat(c.needs.$1) + stat(c.needs.$2)) / 200;
    final got = (14 + 22 * score + 24 * fit).round(), pay = 8 + level * 6 + (score * 8).round();
    _xp[careerId] = xp + got;
    coins += pay;
    _add(c.needs.$1, .6);
    var held = false;
    if (!jobDone && xp >= xpNeed) {
      final n = c.need(level + 1);
      if (stat(c.needs.$1) >= n && stat(c.needs.$2) >= n) {
        _xp[careerId] = xp - xpNeed;
        _level[careerId] = level + 1;
      } else {
        _xp[careerId] = xpNeed;
        held = true;
      }
    }
    _spend(workCost);
    return Outcome(level > before ? 'Promoted!' : score >= .5 ? 'Good shift' : 'Hard shift', [
      if (level > before) 'You are now ${c.titles[level]}',
      'Experience +$got, coins +$pay',
      if (held) 'Next level needs ${c.needs.$1.label} and ${c.needs.$2.label} at ${c.need(level + 1)}. Train them!',
      c.lesson,
    ], good: score >= .5 || level > before);
  }

  bool dateOpen(DateIdea d) => d.stage <= stage;

  /// [talk] là tổng điểm hai câu, 0..4.
  Outcome date(DateIdea d, int talk) {
    final fit = stat(d.stat) >= 12 + stage * 11, before = stage;
    final got = talk + (fit ? 2 : 0);
    love += got;
    _add(Stat.charm, 1 + talk * .5);
    if (!loveDone && love >= loveNeed) {
      love -= loveNeed;
      stage++;
    }
    _spend(dateCost);
    return Outcome(stage > before ? stages[stage] : talk >= 3 ? 'Lovely time' : talk >= 2 ? 'Nice time' : 'A bit awkward', [
      'Closeness +$got, charm +${(1 + talk * .5).toStringAsFixed(1)}',
      if (stage > before) 'You grew closer: ${stages[stage].toLowerCase()}',
      if (fit) 'Your ${d.stat.label.toLowerCase()} made it easy to enjoy' else 'More ${d.stat.label.toLowerCase()} would help you enjoy this one',
    ], good: talk >= 2);
  }

  static const meals = [
    ('Balanced plate', 'Protein, grains and two fists of vegetables', 26, 6),
    ('Quick snack', 'Fruit and nuts', 12, 0),
    ('Big fried dinner', 'Tasty now, sleepy later', 8, 0),
  ];

  Outcome eat(int i) {
    final m = meals[i];
    if (coins < m.$4) return const Outcome('Not enough coins', ['Work a shift first, or have a snack.'], good: false);
    coins -= m.$4;
    final got = m.$3 + (i == 0 && has('book') ? 10 : 0);
    energy = (energy + got).clamp(0, 100);
    if (i == 0) _add(Stat.focus, 1.5);
    _next();
    return Outcome(m.$1, ['Energy +$got', if (i == 0) 'Focus +1.5', if (i == 2) 'Heavy food slows you down for a while']);
  }

  Outcome rest() {
    energy = (energy + 34).clamp(0, 100);
    _last.clear();
    _add(Stat.focus, 1);
    _next();
    return const Outcome('Well rested', ['Energy +34, focus +1', 'Sore muscles are ready again. Muscle grows while you rest.']);
  }

  bool buy(Gear g) {
    if (has(g.id) || coins < g.price) return false;
    coins -= g.price;
    owned.add(g.id);
    if (g.id == 'outfit') _add(Stat.charm, 5);
    save();
    return true;
  }

  /// Chọn trong tình huống bất chợt. Không tốn buổi nào.
  Outcome? choose(Option o) {
    if (_moment == null) return null;
    _moment = null;
    energy = (energy + o.energy).clamp(5, 100);
    final paid = o.coins < 0 ? -math.min(coins, -o.coins) : o.coins;
    coins += paid;
    if (o.stat case final Stat s) _add(s, o.gain);
    save();
    String signed(num v) => v > 0 ? '+$v' : '$v';
    return Outcome(o.energy < -8 ? 'Hmm...' : 'Good call', [
      o.result,
      if (o.energy != 0) 'Energy ${signed(o.energy)}',
      if (paid != 0) 'Coins ${signed(paid)}',
      if (o.stat case final Stat s) '${s.label} +${o.gain.toStringAsFixed(0)}',
    ], good: o.energy >= -8);
  }

  /// Hôm nay tập thật ngoài đời thì được cộng năng lượng một lần.
  bool claimReal(String dayKey) {
    if (_bonusDay == dayKey) return false;
    _bonusDay = dayKey;
    energy = (energy + 25).clamp(0, 100);
    save();
    return true;
  }

  void _spend(int cost) {
    energy = (energy - cost).clamp(0, 100);
    _next();
  }

  String? news;

  /// Mỗi lượt chơi bắt đầu ở một tình huống khác nhau.
  int _seed = 0;
  static const _events = [
    ('You slept badly. A dark, cool room helps.', -12, null),
    ('You slept like a stone.', 12, null),
    ('A friend invites you for a walk.', 4, Stat.charm),
    ('Rainy morning. You stretch by the window.', 0, Stat.flexibility),
    ('You take the stairs all day.', -3, Stat.stamina),
    ('Your neighbour needs help with a sofa.', -5, Stat.strength),
    ('You finish a good book.', 0, Stat.focus),
    ('Clean sheets and an open window. Bliss.', 10, null),
    ('You drank coffee at eight in the evening. Never again.', -10, null),
    ('A child asks you to show a cartwheel.', -2, Stat.flexibility),
    ('You carry a pram up the stairs for a stranger.', -4, Stat.strength),
    ('Someone says your laugh is lovely.', 3, Stat.charm),
    ('You miss the bus and jog to the next stop.', -4, Stat.stamina),
    ('You plan your week with a cup of tea.', 0, Stat.focus),
    ('Warm evening. You dance while cooking.', 2, Stat.flexibility),
  ];

  void _next() {
    news = null;
    if (++slot >= slots) {
      slot = 0;
      day++;
      energy = (energy + (has('bed') ? 52 : 42)).clamp(0, 100);
      if (has('garden')) _add(Stat.focus, 1);
      if (day % 2 == 0) _moment = (day ~/ 2 * 5 + _seed) % moments.length;
      if (_r.nextDouble() < .6) {
        final e = _events[_r.nextInt(_events.length)];
        energy = (energy + e.$2).clamp(10, 100);
        if (e.$3 case final Stat s) _add(s, 1.5);
        news = '${e.$1}${e.$3 == null ? '' : ' ${e.$3!.label} +1.5'}';
      }
    }
    save();
  }

  void setCareer(String id) {
    careerId = id;
    save();
  }

  void begin(Look me, Look other) {
    _look = me;
    partner = other;
    started = true;
    _seed = _r.nextInt(moments.length);
    save();
  }

  Map<String, dynamic> toJson() => {
        'look': _look.toJson(), 'partner': partner.toJson(), 'started': started, 'day': day, 'slot': slot, 'energy': energy, 'coins': coins,
        'stats': {for (final e in stats.entries) e.key.name: e.value},
        'career': careerId, 'xp': _xp, 'level': _level, 'stage': stage, 'love': love,
        'last': {for (final e in _last.entries) e.key.name: e.value}, 'bonus': _bonusDay,
        'owned': owned.toList(), 'moment': _moment, 'seed': _seed,
      };

  void _read(Map<String, dynamic> j) {
    int n(String k, int or) => (j[k] as num?)?.toInt() ?? or;
    _look = Look.fromJson(j['look']);
    partner = Look.fromJson(j['partner']);
    started = j['started'] == true;
    day = math.max(1, n('day', 1));
    slot = n('slot', 0).clamp(0, slots - 1);
    energy = n('energy', 80).clamp(0, 100);
    coins = math.max(0, n('coins', 20));
    (j['stats'] as Map? ?? const {}).forEach((k, v) {
      final s = Stat.values.asNameMap()[k];
      if (s != null) stats[s] = (v as num).toDouble().clamp(0, 100);
    });
    careerId = careerOf(j['career'] as String?).id;
    for (final c in careers) {
      _xp[c.id] = ((j['xp'] as Map?)?[c.id] as num?)?.toInt() ?? 0;
      _level[c.id] = (((j['level'] as Map?)?[c.id] as num?)?.toInt() ?? 0).clamp(0, c.titles.length - 1);
    }
    stage = n('stage', 0).clamp(0, stages.length - 1);
    love = math.max(0, n('love', 0));
    (j['last'] as Map? ?? const {}).forEach((k, v) {
      final d = Drill.values.asNameMap()[k];
      if (d != null) _last[d] = (v as num).toInt();
    });
    _bonusDay = j['bonus'] as String?;
    owned
      ..clear()
      ..addAll((j['owned'] as List? ?? const []).cast<String>());
    final m = (j['moment'] as num?)?.toInt();
    _moment = m != null && m >= 0 && m < moments.length ? m : null;
    _seed = n('seed', 0);
  }

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      _read(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('LifeStore load: $e');
    }
    notifyListeners();
  }

  Future<void> save() {
    notifyListeners();
    final text = jsonEncode(toJson());
    return _saving = _saving.then((_) async => (await SharedPreferences.getInstance()).setString(_key, text));
  }

  Future<void> reset() {
    for (final s in Stat.values) {
      stats[s] = 8;
    }
    _xp.clear();
    _level.clear();
    _last.clear();
    day = 1;
    slot = stage = love = 0;
    energy = 80;
    coins = 20;
    careerId = 'office';
    started = false;
    _bonusDay = news = null;
    _moment = null;
    owned.clear();
    return save();
  }
}
