import 'dart:math' as math;

/// Tính toán thiên văn đơn giản, chạy hoàn toàn trên máy:
/// vị trí Mặt trăng (sai số dưới ~0.5°), pha trăng, con giáp.
class Astro {
  const Astro._();

  static double _rad(double d) => d * math.pi / 180;
  static double _norm(double d) => ((d % 360) + 360) % 360;

  /// Số ngày tính từ J2000.0 (2000-01-01 12:00 UTC).
  static double _days(DateTime t) =>
      t.toUtc().difference(DateTime.utc(2000, 1, 1, 12)).inSeconds / 86400.0;

  /// Kinh độ hoàng đạo của Mặt trăng (độ), công thức rút gọn của Meeus.
  static double moonLongitude(DateTime t) {
    final d = _days(t);
    final l = 218.3164477 + 13.17639648 * d;
    final dd = _rad(297.8501921 + 12.19074912 * d);
    final m = _rad(357.5291092 + 0.98560028 * d);
    final mp = _rad(134.9633964 + 13.06499295 * d);
    final f = _rad(93.2720950 + 13.22935024 * d);
    final lon = l +
        6.289 * math.sin(mp) +
        1.274 * math.sin(2 * dd - mp) +
        0.658 * math.sin(2 * dd) -
        0.186 * math.sin(m) -
        0.059 * math.sin(2 * mp - 2 * dd) -
        0.057 * math.sin(mp - 2 * dd + m) +
        0.053 * math.sin(mp + 2 * dd) +
        0.046 * math.sin(2 * dd - m) +
        0.041 * math.sin(mp - m) -
        0.035 * math.sin(dd) -
        0.031 * math.sin(mp + m) -
        0.015 * math.sin(2 * f - 2 * dd) +
        0.011 * math.sin(mp - 4 * dd);
    return _norm(lon);
  }

  /// Kinh độ hoàng đạo của Mặt trời (độ).
  static double sunLongitude(DateTime t) {
    final d = _days(t);
    final m = _rad(357.5291092 + 0.98560028 * d);
    return _norm(280.46646 + 0.98564736 * d + 1.9146 * math.sin(m) + 0.02 * math.sin(2 * m));
  }

  /// Góc Mặt trăng - Mặt trời: 0 = trăng non, 180 = trăng tròn.
  static double elongation(DateTime t) => _norm(moonLongitude(t) - sunLongitude(t));

  /// Phần trăng được chiếu sáng, 0..1.
  static double illumination(DateTime t) => (1 - math.cos(_rad(elongation(t)))) / 2;

  /// 0..7: new, waxing crescent, first quarter, waxing gibbous, full, waning gibbous, last quarter, waning crescent.
  /// Trăng non / bán nguyệt / trăng tròn chỉ tính trong khoảng ±6° (khoảng nửa ngày
  /// quanh thời điểm chính xác), như lịch trăng thông thường; còn lại là pha chuyển tiếp.
  static int phaseIndex(DateTime t) {
    final e = elongation(t);
    for (var q = 0; q < 4; q++) {
      final dist = (_norm(e - q * 90 + 180) - 180).abs();
      if (dist < 6.1) return q * 2;
    }
    return e < 90 ? 1 : (e < 180 ? 3 : (e < 270 ? 5 : 7));
  }

  /// Cung (0 = Aries .. 11 = Pisces) Mặt trăng đang đi qua.
  static int moonSign(DateTime t) => moonLongitude(t) ~/ 30;

  /// Thời điểm gần nhất sau [from] mà góc Mặt trăng - Mặt trời bằng [target] (0 hoặc 180).
  static DateTime nextPhase(DateTime from, double target) {
    double diff(DateTime t) => _norm(elongation(t) - target + 180) - 180; // -180..180
    var a = from;
    var fa = diff(a);
    for (var i = 0; i < 31 * 4; i++) {
      final b = a.add(const Duration(hours: 6));
      final fb = diff(b);
      if (fa < 0 && fb >= 0) {
        var lo = a, hi = b;
        for (var k = 0; k < 20; k++) {
          final mid = lo.add(Duration(seconds: hi.difference(lo).inSeconds ~/ 2));
          if (diff(mid) < 0) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        return hi;
      }
      a = b;
      fa = fb;
    }
    return from.add(const Duration(days: 29));
  }

  static DateTime nextNewMoon(DateTime from) => nextPhase(from, 0);
  static DateTime nextFullMoon(DateTime from) => nextPhase(from, 180);

  // ------------------------------------------------------------- con giáp

  /// 0 = Rat .. 11 = Pig. Năm con giáp tính từ Lập Xuân (4/2), cách dùng trong
  /// tử vi Bát tự; người sinh 1/1–3/2 thuộc năm trước.
  static int chineseAnimal(DateTime birthday) => _mod(_chineseYear(birthday) - 4, 12);

  /// wood, fire, earth, metal, water.
  static String chineseElement(DateTime birthday) =>
      const ['metal', 'metal', 'water', 'water', 'wood', 'wood', 'fire', 'fire', 'earth', 'earth'][
          _chineseYear(birthday) % 10];

  static int _chineseYear(DateTime d) => (d.month < 2 || (d.month == 2 && d.day < 4)) ? d.year - 1 : d.year;

  /// Con giáp của năm dương lịch [year] (tính từ sau Tết).
  static int animalOfYear(int year) => _mod(year - 4, 12);
  static String elementOfYear(int year) =>
      const ['metal', 'metal', 'water', 'water', 'wood', 'wood', 'fire', 'fire', 'earth', 'earth'][year % 10];

  static int _mod(int a, int n) => ((a % n) + n) % n;
}

const moonPhaseNames = [
  'New Moon', 'Waxing Crescent', 'First Quarter', 'Waxing Gibbous',
  'Full Moon', 'Waning Gibbous', 'Last Quarter', 'Waning Crescent',
];
