import '../data/signs.dart';

/// Sinh nội dung tử vi ngay trong app (không cần server).
///
/// Mỗi bài đọc được ghép từ các câu mẫu, chọn bằng bộ số ngẫu nhiên có
/// "hạt giống" là (cung, loại bài, ngày). Vì vậy cùng một cung trong cùng một
/// ngày luôn ra cùng một nội dung, trên mọi máy.
enum Period { yesterday, today, tomorrow, weekly, monthly, yearly, love, career }

extension PeriodX on Period {
  String get label => switch (this) {
        Period.yesterday => 'Yesterday',
        Period.today => 'Today',
        Period.tomorrow => 'Tomorrow',
        Period.weekly => 'Weekly',
        Period.monthly => 'Monthly',
        Period.yearly => 'Yearly',
        Period.love => 'Love+',
        Period.career => 'Career+',
      };
}

class ReadingSection {
  const ReadingSection(this.heading, this.body);
  final String? heading;
  final String body;
}

class Reading {
  const Reading({
    required this.sign,
    required this.period,
    required this.title,
    required this.subtitle,
    required this.sections,
    required this.overall,
    required this.love,
    required this.career,
    required this.money,
    required this.health,
    required this.luckyNumber,
    required this.luckyColor,
    required this.luckyTime,
    required this.mood,
    required this.matchSign,
  });

  final ZodiacSign sign;
  final Period period;
  final String title;
  final String subtitle;
  final List<ReadingSection> sections;

  /// Điểm 1..5.
  final int overall, love, career, money, health;
  final int luckyNumber;
  final String luckyColor;
  final String luckyTime;
  final String mood;
  final int matchSign;

  String get shareText {
    final b = StringBuffer('$title\n$subtitle\n\n');
    for (final s in sections) {
      if (s.heading != null) b.writeln(s.heading);
      b.writeln('${s.body}\n');
    }
    b.write('Lucky number: $luckyNumber · Lucky color: $luckyColor\n\n— Daily Horoscope Plus');
    return b.toString();
  }
}

/// Bộ số ngẫu nhiên mulberry32: cho cùng kết quả trên mọi nền tảng và mọi phiên bản Dart.
class SeededRng {
  SeededRng(String key) : _s = _hash(key);
  int _s;

  static int _hash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }

  int _next() {
    _s = (_s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _s;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF;
    return (t ^ (t >> 14)) & 0xFFFFFFFF;
  }

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;

  int nextInt(int max) => _next() % max;

  T pick<T>(List<T> list) => list[nextInt(list.length)];

  /// Chọn n phần tử khác nhau.
  List<T> pickN<T>(List<T> list, int n) {
    final copy = [...list];
    final out = <T>[];
    for (var i = 0; i < n && copy.isNotEmpty; i++) {
      out.add(copy.removeAt(nextInt(copy.length)));
    }
    return out;
  }
}

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December'
];
const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

String _shortMonth(int m) => _months[m - 1].substring(0, 3);
String formatDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${_shortMonth(d.month)} ${d.day}, ${d.year}';
String _dayMonth(DateTime d) => '${_shortMonth(d.month)} ${d.day}';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime startOfWeek(DateTime d) => _dateOnly(d).subtract(Duration(days: d.weekday - 1));

class HoroscopeEngine {
  const HoroscopeEngine._();

  static Reading reading(ZodiacSign sign, Period period, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    return switch (period) {
      Period.yesterday => _daily(sign, today.subtract(const Duration(days: 1)), period),
      Period.today => _daily(sign, today, period),
      Period.tomorrow => _daily(sign, today.add(const Duration(days: 1)), period),
      Period.weekly => _weekly(sign, today),
      Period.monthly => _monthly(sign, today),
      Period.yearly => _yearly(sign, today),
      Period.love => _love(sign, today),
      Period.career => _career(sign, today),
    };
  }

  // ---------------------------------------------------------------- daily

  static Reading _daily(ZodiacSign sign, DateTime date, Period period) {
    final key = '${sign.index}|d|${date.year}-${date.month}-${date.day}';
    final r = SeededRng(key);
    final f = _Filler(sign, r);
    final text = [
      f.fill(r.pick(_openers)),
      f.fill(r.pick(_events)),
      f.fill(r.pick(_advice)),
      f.fill(r.pick(_closers)),
    ].join(' ');
    final love = f.fill(r.pick(_loveDaily));
    final work = f.fill(r.pick(_workDaily));
    final well = f.fill(r.pick(_wellnessDaily));
    return _build(sign, period, r,
        title: '${sign.name} ${period == Period.today ? 'Daily' : period.label}',
        subtitle: formatDate(date),
        sections: [
          ReadingSection(null, text),
          ReadingSection('Love', love),
          ReadingSection('Work & Money', work),
          ReadingSection('Wellness', well),
        ]);
  }

  // ---------------------------------------------------------------- weekly

  static Reading _weekly(ZodiacSign sign, DateTime today) {
    final start = startOfWeek(today);
    final end = start.add(const Duration(days: 6));
    final r = SeededRng('${sign.index}|w|${start.year}-${start.month}-${start.day}');
    final f = _Filler(sign, r);
    final best = r.pickN(_weekdays, 2)..sort((a, b) => _weekdays.indexOf(a) - _weekdays.indexOf(b));
    return _build(sign, Period.weekly, r,
        title: '${sign.name} Weekly',
        subtitle: 'Week of ${_dayMonth(start)} – ${_dayMonth(end)}, ${end.year}',
        sections: [
          ReadingSection(null, [f.fill(r.pick(_weekOpeners)), f.fill(r.pick(_events)), f.fill(r.pick(_advice))].join(' ')),
          ReadingSection('Love', [f.fill(r.pick(_loveDaily)), f.fill(r.pick(_loveExtra))].join(' ')),
          ReadingSection('Career', [f.fill(r.pick(_workDaily)), f.fill(r.pick(_careerExtra))].join(' ')),
          ReadingSection('Best days', '${best.join(' and ')} are your strongest days this week. '
              '${f.fill(r.pick(_bestDayTips))}'),
        ]);
  }

  // ---------------------------------------------------------------- monthly

  static Reading _monthly(ZodiacSign sign, DateTime today) {
    final r = SeededRng('${sign.index}|m|${today.year}-${today.month}');
    final f = _Filler(sign, r);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final keyDays = r.pickN(List.generate(daysInMonth, (i) => i + 1), 3)..sort();
    final m = _months[today.month - 1];
    return _build(sign, Period.monthly, r,
        title: '${sign.name} Monthly',
        subtitle: '$m ${today.year}',
        sections: [
          ReadingSection(null, [
            f.fill(r.pick(_monthOpeners)).replaceAll('{month}', m),
            f.fill(r.pick(_events)),
            f.fill(r.pick(_advice)),
            f.fill(r.pick(_closers)),
          ].join(' ')),
          ReadingSection('Love & Relationships', [f.fill(r.pick(_loveDaily)), f.fill(r.pick(_loveExtra))].join(' ')),
          ReadingSection('Career & Money', [f.fill(r.pick(_workDaily)), f.fill(r.pick(_careerExtra))].join(' ')),
          ReadingSection('Health & Energy', f.fill(r.pick(_wellnessDaily))),
          ReadingSection(
              'Key dates',
              keyDays.map((d) => '• ${_shortMonth(today.month)} $d: ${f.fill(r.pick(_keyDateNotes))}').join('\n')),
        ]);
  }

  // ---------------------------------------------------------------- yearly

  static Reading _yearly(ZodiacSign sign, DateTime today) {
    final r = SeededRng('${sign.index}|y|${today.year}');
    final f = _Filler(sign, r);
    const quarters = ['January – March', 'April – June', 'July – September', 'October – December'];
    final themes = r.pickN(_yearThemes, 4);
    return _build(sign, Period.yearly, r,
        title: '${sign.name} ${today.year}',
        subtitle: 'Your year ahead',
        sections: [
          ReadingSection(null, [f.fill(r.pick(_yearOpeners)).replaceAll('{year}', '${today.year}'), f.fill(r.pick(_advice))].join(' ')),
          for (var i = 0; i < 4; i++) ReadingSection(quarters[i], f.fill(themes[i])),
          ReadingSection('Love in ${today.year}', [f.fill(r.pick(_loveExtra)), f.fill(r.pick(_loveDaily))].join(' ')),
          ReadingSection('Career in ${today.year}', [f.fill(r.pick(_careerExtra)), f.fill(r.pick(_workDaily))].join(' ')),
        ]);
  }

  // ---------------------------------------------------------------- love+, career+

  static Reading _love(ZodiacSign sign, DateTime date) {
    final r = SeededRng('${sign.index}|l|${date.year}-${date.month}-${date.day}');
    final f = _Filler(sign, r);
    return _build(sign, Period.love, r,
        title: '${sign.name} Love+',
        subtitle: formatDate(date),
        sections: [
          ReadingSection(null, [f.fill(r.pick(_loveDaily)), f.fill(r.pick(_loveExtra))].join(' ')),
          ReadingSection('If you are single', f.fill(r.pick(_loveSingle))),
          ReadingSection('If you are in a relationship', f.fill(r.pick(_loveCouple))),
          ReadingSection('Love tip', f.fill(r.pick(_loveTips))),
        ]);
  }

  static Reading _career(ZodiacSign sign, DateTime date) {
    final r = SeededRng('${sign.index}|c|${date.year}-${date.month}-${date.day}');
    final f = _Filler(sign, r);
    return _build(sign, Period.career, r,
        title: '${sign.name} Career+',
        subtitle: formatDate(date),
        sections: [
          ReadingSection(null, [f.fill(r.pick(_workDaily)), f.fill(r.pick(_careerExtra))].join(' ')),
          ReadingSection('Money', f.fill(r.pick(_moneyNotes))),
          ReadingSection('Productivity tip', f.fill(r.pick(_productivityTips))),
        ]);
  }

  // ---------------------------------------------------------------- shared

  static Reading _build(
    ZodiacSign sign,
    Period period,
    SeededRng r, {
    required String title,
    required String subtitle,
    required List<ReadingSection> sections,
  }) {
    // Câu mẫu viết cho bài ngày; bài tuần/tháng/năm đổi "today" cho đúng kỳ.
    final span = switch (period) {
      Period.weekly => 'this week',
      Period.monthly => 'this month',
      Period.yearly => 'this year',
      _ => null,
    };
    if (span != null) {
      sections = [
        for (final s in sections)
          ReadingSection(s.heading, s.body.replaceAll(RegExp(r'\btoday\b'), span).replaceAll('Today', 'This ${span.split(' ').last}')),
      ];
    }
    int score() => 2 + r.nextInt(4); // 2..5
    final love = score(), career = score(), money = score(), health = score();
    final overall = ((love + career + money + health) / 4).round();
    var match = r.nextInt(12);
    if (match == sign.index) match = sign.bestMatches.first;
    return Reading(
      sign: sign,
      period: period,
      title: title,
      subtitle: subtitle,
      sections: sections,
      overall: overall,
      love: love,
      career: career,
      money: money,
      health: health,
      luckyNumber: 1 + r.nextInt(99),
      luckyColor: r.pick(_colors),
      luckyTime: r.pick(_times),
      mood: r.pick(_moods),
      matchSign: match,
    );
  }
}

/// Điền các chỗ trống {sign}, {trait}... trong câu mẫu.
class _Filler {
  _Filler(this.sign, this.r);
  final ZodiacSign sign;
  final SeededRng r;

  String fill(String s) {
    final traits = r.pickN(sign.traits, 2);
    final areas = r.pickN(_areas, 2);
    return s
        .replaceAll('{sign}', sign.name)
        .replaceAll('{trait}', traits[0])
        .replaceAll('{trait2}', traits.length > 1 ? traits[1] : traits[0])
        .replaceAll('{planet}', sign.planet)
        .replaceAll('{element}', sign.element.label.toLowerCase())
        .replaceAll('{area}', areas[0])
        .replaceAll('{area2}', areas[1])
        .replaceAll('{body}', r.pick(_bodies))
        .replaceAll('{color}', r.pick(_colors).toLowerCase());
  }
}

// =================================================================== text pools

const _areas = [
  'home life', 'friendships', 'finances', 'creative projects', 'communication', 'partnerships',
  'daily routines', 'career goals', 'travel plans', 'self-care', 'family ties', 'studies',
  'social circle', 'long-term plans', 'personal growth', 'hobbies',
];

const _bodies = [
  'the Moon', 'Venus', 'Mercury', 'the Sun', 'Jupiter', 'Mars', 'Saturn', 'Neptune',
];

const _colors = [
  'Gold', 'Ruby Red', 'Emerald', 'Sky Blue', 'Lavender', 'Ivory', 'Coral', 'Turquoise', 'Silver',
  'Rose Pink', 'Navy', 'Amber', 'Olive', 'Violet', 'Peach', 'Teal', 'Burgundy', 'Mint',
];

const _times = [
  '7 AM – 9 AM', '8 AM – 10 AM', '10 AM – 12 PM', '11 AM – 1 PM', '1 PM – 3 PM', '2 PM – 4 PM',
  '4 PM – 6 PM', '5 PM – 7 PM', '7 PM – 9 PM', '8 PM – 10 PM',
];

const _moods = [
  'Optimistic', 'Curious', 'Calm', 'Playful', 'Focused', 'Romantic', 'Confident', 'Reflective',
  'Adventurous', 'Grateful', 'Inspired', 'Determined', 'Cheerful', 'Thoughtful',
];

const _openers = [
  '{body} turns its attention to your {area} today, {sign}, and your {trait} side is ready to respond.',
  'Today begins with a gentle nudge from {body}, {sign}, asking you to look again at your {area}.',
  'Your {trait} nature is your best asset today, {sign}, especially where your {area} is concerned.',
  'With {planet}, your ruling planet, in a supportive mood, you have more influence over your {area} than you think.',
  'A fresh wave of {element} energy lifts your spirits today, {sign}, and puts your {area} in the spotlight.',
  'There is a quiet shift in the air today, {sign}, and it is pointing straight at your {area}.',
  'Today rewards the {trait} side of you, {sign}, so trust your instincts about your {area}.',
  'The stars line up in your favor this morning, {sign}, bringing clarity to your {area}.',
  'You may wake up with a new idea about your {area}, {sign}, and it deserves your attention.',
  '{body} encourages you to slow down today, {sign}, and notice what your {area} really needs.',
  'Your {trait} and {trait2} qualities shine brightly today, {sign}, and others will notice.',
  'Expect a lively, busy rhythm today, {sign}, with your {area} asking for most of your energy.',
  'A small surprise connected to your {area} could set the tone for the day, {sign}.',
  'Today feels like a turning point, {sign}, as {body} highlights your {area} and {area2}.',
  'The cosmic weather is kind to you today, {sign}, especially in matters of {area}.',
  'Your ruling planet {planet} gives you extra courage today, {sign}, to take the lead in your {area}.',
  'It is a good day to listen to your heart, {sign}, because your {area} is ready for a change.',
  'Something you started recently in your {area} begins to show real promise today, {sign}.',
  'A thoughtful, {trait} approach will carry you far today, {sign}, as {body} brightens your {area}.',
  'Today brings a welcome sense of momentum, {sign}, and your {area} is where you will feel it most.',
];

const _events = [
  'A conversation you did not plan could open a door you have been waiting to walk through.',
  'Someone from your past may reach out, and their message could carry more meaning than you expect.',
  'An opportunity linked to your {area2} may appear in an unusual way, so keep your eyes open.',
  'You might find that a problem which felt heavy yesterday is much lighter once you talk it through.',
  'A friend could ask for your advice, and helping them will also help you see your own path more clearly.',
  'News or information arriving today may change your plans, but in a way that works out for the best.',
  'You could feel pulled between duty and pleasure, yet there is room for a little of both.',
  'A small act of kindness from someone nearby will remind you how much support you really have.',
  'An idea that seemed impractical before may suddenly look very possible.',
  'Tension that has been building around your {area2} is ready to ease, as long as you stay patient.',
  'You may discover that the answer you are looking for has been in front of you all along.',
  'A chance encounter could spark a fresh friendship or a valuable connection.',
  'Old habits may try to pull you back, but you are stronger than they are right now.',
  'Your words carry extra weight today, so choose them with care and they will open hearts.',
  'A task you have been avoiding turns out to be easier and more satisfying than expected.',
  'The people around you are more receptive than usual, which makes this a good time to share your plans.',
  'You may feel a strong urge to clear out clutter, both in your space and in your mind.',
  'A creative spark could arrive in the middle of an ordinary moment, so keep a note handy.',
  'Someone may test your patience, but a calm reply will win you more than an argument ever could.',
  'Your intuition is especially sharp, and a gut feeling about your {area2} is worth following.',
];

const _advice = [
  'Take things one step at a time and celebrate each small win along the way.',
  'Be honest about what you want, and do not be afraid to ask for it.',
  'Give yourself permission to rest; your best ideas come when you are not forcing them.',
  'Say yes to an invitation, even if it feels slightly outside your comfort zone.',
  'Focus on what you can control and let the rest unfold in its own time.',
  'Write down your goals tonight; seeing them on paper will make them feel real.',
  'Keep your plans flexible, because a better option may appear later in the day.',
  'Be generous with your time, but remember to protect your own energy too.',
  'Trust your {trait} instincts, but double-check the details before you commit.',
  'A little patience now will save you a lot of effort later.',
  'Reach out to someone you have not spoken to in a while; they will be glad to hear from you.',
  'Let go of the need to be perfect and simply enjoy the process.',
  'Spend a few quiet minutes outdoors; it will help you reset and refocus.',
  'Avoid making big promises today, and keep the ones you have already made.',
  'Lead with warmth and curiosity, and people will meet you halfway.',
  'Make room for fun; laughter is the best medicine on the menu today.',
  'Treat yourself with the same kindness you so easily give to others.',
  'Choose quality over quantity in everything you do today.',
];

const _closers = [
  'By evening, you should feel lighter and more confident about the road ahead.',
  'The day ends on a hopeful note, with a clearer sense of what comes next.',
  'Tonight is perfect for relaxing with people who make you feel at home.',
  'Remember: progress is progress, no matter how small it looks right now.',
  'You are closer to your goals than you realize, so keep going.',
  'A cozy, quiet evening will help you recharge for an exciting tomorrow.',
  'Your positive attitude will turn even an ordinary day into something special.',
  'Before you sleep, take a moment to appreciate how far you have come.',
  'Wearing a touch of {color} may give your mood an extra lift.',
  'Good things are on their way, and you are ready to receive them.',
  'The stars are cheering for you, so give yourself a little credit too.',
  'End the day by doing something that simply makes you happy.',
];

const _weekOpeners = [
  'This week opens with a burst of {element} energy, {sign}, putting your {area} and {area2} at the center of your attention.',
  'The week ahead favors steady progress, {sign}, especially in your {area}.',
  '{body} sets the tone for a productive week, {sign}, encouraging your {trait} side to take the lead.',
  'You may feel a fresh sense of direction this week, {sign}, as your {area} begins to fall into place.',
  'This is a week for connection, {sign}: your {area} benefits from teamwork and open conversations.',
  'Expect a lively week, {sign}, with plenty of chances to show off your {trait} and {trait2} qualities.',
  'A calmer pace this week gives you space to think, {sign}, and your {area} is where the insights land.',
  'This week your ruling planet {planet} gives you extra drive, {sign}, so aim high in your {area}.',
];

const _monthOpeners = [
  '{month} brings a refreshing change of pace, {sign}, with your {area} and {area2} taking center stage.',
  'This {month}, {body} invites you to grow in your {area}, {sign}, and your {trait} side is ready.',
  '{month} is a month of new beginnings for you, {sign}, especially in your {area}.',
  'Expect {month} to be busy but rewarding, {sign}, as {planet} energizes your {area}.',
  'The theme of {month} is balance, {sign}: your {area} and {area2} both need your care.',
  'In {month}, your {trait} instincts lead the way, {sign}, opening doors in your {area}.',
];

const _yearOpeners = [
  '{year} is shaping up to be a year of growth and discovery, {sign}, with your {area} and {area2} as the main stories.',
  'In {year}, {body} encourages you to dream bigger, {sign}, and your {trait} nature will help you get there.',
  '{year} asks you to build strong foundations, {sign}, especially in your {area}, so that the future feels secure.',
  'Change is the keyword for {year}, {sign}: your {area} goes through a positive transformation.',
  'For you, {sign}, {year} is about confidence and connection, as {planet} supports your {area} all year long.',
];

const _yearThemes = [
  'This season is about planning and setting intentions. Your {area} gets a boost from {body}, and a decision you make early on will guide the rest of the year.',
  'Energy rises and you feel ready to act. Projects tied to your {area} pick up speed, and your {trait} approach earns you recognition.',
  'Relationships are the focus here. Old bonds grow deeper, new friendships form easily, and your {area} benefits from the people around you.',
  'A period of reflection helps you understand what you truly want. Slowing down for a while makes your next steps in your {area} wiser and more confident.',
  'Expect movement and change, perhaps travel or a new routine. Staying {trait} and open-minded turns surprises into opportunities.',
  'Hard work starts to pay off. Your {area} shows clear progress, and you may receive a reward, a promotion or long-awaited good news.',
  'Your creativity is at its peak. Hobbies, artistic projects and new ideas in your {area} bring joy and maybe even extra income.',
  'Home and family take priority. You may improve your living space or spend more time with loved ones, and your {area} feels more stable.',
  'This is a time to wrap up unfinished business. Clearing the old makes room for an exciting new chapter in your {area}.',
  'Health and wellbeing come into focus. Small daily habits make a big difference, and you feel stronger in body and mind.',
];

const _loveDaily = [
  'Romance is in the air, and your {trait} charm makes you hard to resist.',
  'Open, honest conversation brings you and someone special closer than ever.',
  'A sweet gesture, even a small one, will mean more to your partner than you think.',
  'If you have been waiting for a sign, a warm message today could be it.',
  'Your heart wants adventure, so plan something fresh and fun together.',
  'Listen as much as you speak; understanding is the key to closeness right now.',
  'Venus brings a soft, affectionate mood that makes it easy to share your feelings.',
  'Old misunderstandings fade when you choose kindness over being right.',
  'A playful, lighthearted approach to love works better than serious plans today.',
  'Someone may be paying more attention to you than you realize.',
  'Make time for quality moments; a quiet evening together can be deeply romantic.',
  'Your natural {trait2} side draws people in, so let it shine.',
];

const _loveExtra = [
  'Shared goals and dreams create a stronger bond than any grand gesture.',
  'Trust grows when you show up consistently, in small ways, every day.',
  'Do not hesitate to say what you need; the right person will be happy to listen.',
  'Laughter is your love language for now, so enjoy the lighter side of romance.',
  'A meaningful talk about the future could bring pleasant surprises.',
  'Give your heart some breathing room; love flows best when nobody feels pressured.',
  'This is a lovely period for rekindling the spark through new shared experiences.',
  'Your warmth and loyalty make others feel safe, which deepens every connection.',
];

const _loveSingle = [
  'Your social life heats up, and a friend of a friend could catch your eye. Say yes to invitations and let your {trait} personality do the talking.',
  'This is a great time to focus on what you truly want in a partner. The clearer you are, the easier it becomes to recognize the right person.',
  'Someone you meet through your {area} could become more than a friend. Keep an open mind and an open heart.',
  'Confidence is your best accessory today. Wear a touch of {color}, smile, and enjoy the attention that follows.',
  'Do not rush. A slow, natural connection may turn out to be the most rewarding one of all.',
  'An online conversation or a message from someone new could feel surprisingly easy and fun.',
];

const _loveCouple = [
  'Plan a small surprise for your partner; it will remind both of you why you fell for each other.',
  'Talk about a shared dream, such as a trip or a home project. Planning together brings you closer.',
  'If tension has been building, a calm and caring conversation will clear the air.',
  'Show appreciation for the little things your partner does. Gratitude is very attractive right now.',
  'Give each other some personal space today, then reconnect tonight with fresh energy.',
  'A cozy night in, with good food and good conversation, is exactly what your relationship needs.',
];

const _loveTips = [
  'Write a short, heartfelt note and leave it where your special someone will find it.',
  'Put the phone away during dinner and give your full attention.',
  'Ask a question you have never asked before; curiosity keeps love exciting.',
  'Compliment something about their character, not just their looks.',
  'Try something new together, even if it is just a new recipe.',
  'Let go of an old grudge; your heart will feel lighter.',
];

const _workDaily = [
  'At work, your {trait} approach helps you solve a problem others have been stuck on.',
  'A colleague may need your help, and supporting them will strengthen your reputation.',
  'This is a good time to present your ideas; people are ready to listen.',
  'Stay organized and tackle the most important task first; momentum will carry you.',
  'Money matters look steady, but think twice before making an impulse purchase.',
  'A small financial win, such as a refund or a good deal, may come your way.',
  'Your focus is sharp, making it a great time for detailed work and planning.',
  'Networking pays off: a quick chat could lead to a valuable opportunity.',
  'Avoid office gossip and keep your energy on your own goals.',
  'Review your budget and look for one small change that saves you money over time.',
  'You may be asked to take on more responsibility; it is a sign of trust.',
  'Creative thinking at work earns you praise and maybe a new project.',
];

const _careerExtra = [
  'Long-term goals become clearer, so take a moment to map out your next steps.',
  'Learning a new skill now will open doors in the months ahead.',
  'Teamwork brings better results than going it alone.',
  'Your hard work has not gone unnoticed, and recognition is on its way.',
  'A change in routine at work could turn out to be a blessing in disguise.',
  'Be patient with slow progress; solid results take time to build.',
  'Speak up about your achievements; modesty should not hide your value.',
  'Keep an eye out for an opportunity connected to your {area}.',
];

const _moneyNotes = [
  'Your finances benefit from careful planning. Set aside a little today and your future self will thank you.',
  'An unexpected expense could appear, but you have the resources to handle it calmly.',
  'This is a favorable day for reviewing subscriptions and bills; you may find easy savings.',
  'A generous impulse feels good, just make sure it fits within your budget.',
  'Money flows more easily when you focus on value rather than price.',
  'Think long term. A small, steady habit beats a big, risky move right now.',
];

const _productivityTips = [
  'Break your biggest task into three small steps and finish the first one before lunch.',
  'Turn off notifications for an hour and enjoy deep, focused work.',
  'Tidy your workspace; a clear desk leads to a clear mind.',
  'Schedule your hardest task during your lucky time window.',
  'Take a five-minute break every hour to keep your energy steady.',
  'End the day by writing tomorrow\'s to-do list; you will start fresh and focused.',
];

const _wellnessDaily = [
  'Your energy is high, so use it for a walk, a workout or a dance around the room.',
  'Rest is just as productive as action today; listen to your body.',
  'Drink more water and choose fresh, colorful food to keep your spirits up.',
  'A few minutes of stretching or deep breathing will melt away stress.',
  'Try to get to bed a little earlier tonight; a good sleep works wonders.',
  'Spending time in nature, even briefly, will calm your mind.',
  'Balance screen time with real-world moments, and you will feel more present.',
  'Your mood improves when you move, so take the stairs and enjoy some fresh air.',
  'Treat yourself to something soothing, such as a warm bath or a favorite song.',
  'Keep things light and simple; your body appreciates a slower pace.',
];

const _bestDayTips = [
  'Use them for important conversations and fresh starts.',
  'They are ideal for meetings, dates and making decisions.',
  'Plan anything social or creative for these days.',
  'Save your boldest moves for these days and watch them pay off.',
  'These days favor travel, learning and trying something new.',
];

const _keyDateNotes = [
  'a great day for new beginnings',
  'good news may arrive',
  'focus on love and connection',
  'ideal for money decisions',
  'take time to rest and recharge',
  'your creativity is at its peak',
  'a helpful conversation clears the air',
  'perfect for social plans',
  'strong energy for work and goals',
  'trust your intuition',
  'a lucky day for small risks',
  'reconnect with family',
];
