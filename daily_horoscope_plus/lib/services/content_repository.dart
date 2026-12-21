import 'dart:convert';

import 'package:flutter/services.dart';

/// Nội dung mở rộng đọc từ file JSON trong assets/content/.
///
/// Muốn thêm/sửa nội dung (lá tarot, dự báo năm mới của con giáp, ...) chỉ cần
/// sửa file JSON, không phải sửa code. Mỗi file có trường "version".
class Content {
  Content._();
  static final Content instance = Content._();

  List<TarotCard> tarot = const [];
  List<ChineseAnimal> animals = const [];
  Map<String, String> chineseElements = const {};
  Map<String, AnimalPair> animalPairs = const {};
  List<MoonPhaseInfo> moonPhases = const [];
  List<MoonSignInfo> moonSigns = const [];
  List<MoonTransitInfo> moonTransits = const [];

  Future<void> load() async {
    final major = await _json('tarot_major.json');
    final minor = await _json('tarot_minor.json');
    tarot = [
      for (final src in [major, minor])
        for (final c in (src?['cards'] as List? ?? const [])) TarotCard.fromJson(_map(c)),
    ];

    final cz = await _json('chinese_zodiac.json');
    if (cz != null) {
      animals = [for (final a in cz['animals'] as List? ?? const []) ChineseAnimal.fromJson(_map(a))];
      chineseElements = {
        for (final e in _map(cz['elements']).entries) e.key: '${e.value}',
      };
      animalPairs = {
        for (final e in _map(cz['pairs']).entries) e.key: AnimalPair.fromJson(_map(e.value)),
      };
    }

    final moon = await _json('moon.json');
    if (moon != null) {
      moonPhases = [for (final p in moon['phases'] as List? ?? const []) MoonPhaseInfo.fromJson(_map(p))];
      moonSigns = [for (final p in moon['moon_signs'] as List? ?? const []) MoonSignInfo.fromJson(_map(p))];
      moonTransits = [for (final p in moon['transits'] as List? ?? const []) MoonTransitInfo.fromJson(_map(p))];
    }
  }

  AnimalPair? pair(int a, int b) {
    if (animals.length < 12) return null;
    final x = a <= b ? a : b, y = a <= b ? b : a;
    return animalPairs['${animals[x].id}-${animals[y].id}'];
  }

  static Future<Map<String, dynamic>?> _json(String name) async {
    try {
      return _map(jsonDecode(await rootBundle.loadString('assets/content/$name')));
    } catch (_) {
      return null; // thiếu file hoặc lỗi JSON: tính năng đó chỉ ẩn nội dung, app không crash
    }
  }

  static Map<String, dynamic> _map(Object? o) => o is Map ? Map<String, dynamic>.from(o) : <String, dynamic>{};
}

List<String> _strings(Object? o) => [for (final e in o is List ? o : const []) '$e'];
String _s(Object? o) => o == null ? '' : '$o';

class TarotCard {
  const TarotCard({
    required this.id,
    required this.name,
    required this.arcana,
    required this.suit,
    required this.number,
    required this.numeral,
    required this.keywords,
    required this.reversedKeywords,
    required this.upright,
    required this.reversed,
    required this.love,
    required this.career,
    required this.advice,
    required this.yesNo,
  });

  factory TarotCard.fromJson(Map<String, dynamic> j) => TarotCard(
        id: _s(j['id']),
        name: _s(j['name']),
        arcana: _s(j['arcana']),
        suit: j['suit'] == null ? null : _s(j['suit']),
        number: (j['number'] as num?)?.toInt() ?? 0,
        numeral: _s(j['numeral']),
        keywords: _strings(j['keywords']),
        reversedKeywords: _strings(j['reversed_keywords']),
        upright: _s(j['upright']),
        reversed: _s(j['reversed']),
        love: _s(j['love']),
        career: _s(j['career']),
        advice: _s(j['advice']),
        yesNo: _s(j['yes_no']),
      );

  final String id, name, arcana;
  final String? suit;
  final int number;
  final String numeral;
  final List<String> keywords, reversedKeywords;
  final String upright, reversed, love, career, advice, yesNo;

  bool get isMajor => arcana == 'major';
}

class ChineseAnimal {
  const ChineseAnimal({
    required this.id,
    required this.name,
    required this.yinYang,
    required this.fixedElement,
    required this.traits,
    required this.summary,
    required this.strengths,
    required this.challenges,
    required this.love,
    required this.career,
    required this.luckyNumbers,
    required this.luckyColors,
    required this.bestMatches,
    required this.challengingMatches,
    required this.yearForecast,
  });

  factory ChineseAnimal.fromJson(Map<String, dynamic> j) => ChineseAnimal(
        id: _s(j['id']),
        name: _s(j['name']),
        yinYang: _s(j['yin_yang']),
        fixedElement: _s(j['fixed_element']),
        traits: _strings(j['traits']),
        summary: _s(j['summary']),
        strengths: _strings(j['strengths']),
        challenges: _strings(j['challenges']),
        love: _s(j['love']),
        career: _s(j['career']),
        luckyNumbers: _strings(j['lucky_numbers']),
        luckyColors: _strings(j['lucky_colors']),
        bestMatches: _strings(j['best_matches']),
        challengingMatches: _strings(j['challenging_matches']),
        yearForecast: {
          for (final e in Content._map(j['year_forecast']).entries) int.tryParse(e.key) ?? 0: '${e.value}',
        },
      );

  final String id, name, yinYang, fixedElement;
  final List<String> traits;
  final String summary;
  final List<String> strengths, challenges;
  final String love, career;
  final List<String> luckyNumbers, luckyColors, bestMatches, challengingMatches;

  /// Năm -> dự báo. Thêm năm mới vào JSON là app tự hiện.
  final Map<int, String> yearForecast;
}

class AnimalPair {
  const AnimalPair({required this.score, required this.title, required this.text});
  factory AnimalPair.fromJson(Map<String, dynamic> j) =>
      AnimalPair(score: (j['score'] as num?)?.toInt() ?? 60, title: _s(j['title']), text: _s(j['text']));
  final int score;
  final String title, text;
}

class MoonPhaseInfo {
  const MoonPhaseInfo(
      {required this.id, required this.name, required this.meaning, required this.todo, required this.avoid, required this.ritual});
  factory MoonPhaseInfo.fromJson(Map<String, dynamic> j) => MoonPhaseInfo(
        id: _s(j['id']),
        name: _s(j['name']),
        meaning: _s(j['meaning']),
        todo: _strings(j['do']),
        avoid: _strings(j['avoid']),
        ritual: _s(j['ritual']),
      );
  final String id, name, meaning;
  final List<String> todo, avoid;
  final String ritual;
}

class MoonSignInfo {
  const MoonSignInfo(
      {required this.id, required this.name, required this.summary, required this.needs, required this.love, required this.selfCare});
  factory MoonSignInfo.fromJson(Map<String, dynamic> j) => MoonSignInfo(
        id: _s(j['id']),
        name: _s(j['name']),
        summary: _s(j['summary']),
        needs: _s(j['needs']),
        love: _s(j['love']),
        selfCare: _s(j['self_care']),
      );
  final String id, name, summary, needs, love, selfCare;
}

class MoonTransitInfo {
  const MoonTransitInfo({required this.id, required this.text, required this.goodFor});
  factory MoonTransitInfo.fromJson(Map<String, dynamic> j) =>
      MoonTransitInfo(id: _s(j['id']), text: _s(j['text']), goodFor: _strings(j['good_for']));
  final String id, text;
  final List<String> goodFor;
}
