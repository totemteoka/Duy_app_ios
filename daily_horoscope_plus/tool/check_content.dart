// Kiểm tra nhanh nội dung sinh tự động: chạy `dart run tool/check_content.dart`.
import 'package:daily_horoscope_plus/data/compatibility_data.dart';
import 'package:daily_horoscope_plus/data/numerology_data.dart';
import 'package:daily_horoscope_plus/data/signs.dart';
import 'package:daily_horoscope_plus/services/horoscope_engine.dart';

void check(bool ok, String msg) {
  if (!ok) throw StateError(msg);
}

void main() {
  var n = 0;
  for (var day = 0; day < 40; day++) {
    final now = DateTime(2026, 12, 1).add(Duration(days: day * 9));
    for (final s in zodiacSigns) {
      for (final p in Period.values) {
        final t = HoroscopeEngine.reading(s, p, now: now).shareText;
        check(!t.contains('{'), t);
        check(HoroscopeEngine.reading(s, p, now: now).shareText == t, 'unstable');
        n++;
      }
    }
  }
  for (var a = 0; a < 12; a++) {
    for (var b = 0; b < 12; b++) {
      check(pairText(a, b).isNotEmpty && pairTitle(a, b) == pairTitle(b, a), 'pair $a $b');
    }
  }
  check(signForDate(DateTime(2000, 1, 5)).name == 'Capricorn', 'cap1');
  check(signForDate(DateTime(2000, 12, 25)).name == 'Capricorn', 'cap2');
  check(signForDate(DateTime(2000, 3, 21)).name == 'Aries', 'aries');
  for (var d = 0; d < 400; d++) {
    check(personalDayMeanings.containsKey(personalDayNumber(DateTime(1990, 2, 28), DateTime(2026).add(Duration(days: d)))), 'pd');
  }
  for (var y = 1950; y < 2020; y++) {
    check(lifePathMeanings.containsKey(lifePathNumber(DateTime(y, (y % 12) + 1, (y % 28) + 1))), 'lp $y');
  }
  print('OK: $n readings');
  print(HoroscopeEngine.reading(zodiacSigns[0], Period.today, now: DateTime(2026, 12, 21)).shareText);
  print('---');
  print(HoroscopeEngine.reading(zodiacSigns[7], Period.monthly, now: DateTime(2026, 12, 21)).shareText);
}
