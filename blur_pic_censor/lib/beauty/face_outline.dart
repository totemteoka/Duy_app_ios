import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'face_mesh.dart';

/// Dựng lưới 468 điểm từ các đường nét khuôn mặt.
///
/// Apple Vision (iOS) chỉ cho đường viền mắt, mày, mũi, môi, hàm, còn phần làm đẹp cần đủ lưới như ML Kit (Android).
/// Cách làm: xoay một khuôn mặt mẫu 3D cho khớp các nét tìm được, rồi kéo từng vùng về đúng nét.
/// Không dựa vào thứ tự điểm hay bên trái/phải mà Vision đặt, chỉ cần các điểm nằm lần lượt dọc theo nét.
class FaceOutline {
  const FaceOutline({required this.eyes, required this.brows, required this.outerLips, required this.innerLips,
      required this.nose, required this.contour});

  final (List<Offset>, List<Offset>) eyes, brows;
  final List<Offset> outerLips, innerLips, nose;

  /// Đường hàm từ thái dương bên này qua cằm sang bên kia.
  final List<Offset> contour;

  /// Đọc trả lời của phía iOS: mỗi nét là [x, y, ...] tỉ lệ 0..1. Trả về null nếu thiếu nét.
  static FaceOutline? parse(Map<Object?, Object?> m, Size size) {
    List<Offset> line(String k) {
      final v = (m[k] as List?)?.cast<num>() ?? const [];
      return [for (var i = 0; i + 1 < v.length; i += 2) Offset(v[i] * size.width, v[i + 1] * size.height)];
    }

    final o = FaceOutline(eyes: (line('leftEye'), line('rightEye')), brows: (line('leftBrow'), line('rightBrow')),
        outerLips: line('outerLips'), innerLips: line('innerLips'), nose: line('nose'), contour: line('contour'));
    final all = [o.eyes.$1, o.eyes.$2, o.outerLips, o.innerLips, o.brows.$1, o.brows.$2, o.nose, o.contour];
    if (all.any((l) => l.length < 3 || l.any((p) => !p.isFinite))) return null;
    return (_mean(o.eyes.$1) - _mean(o.eyes.$2)).distance < 2 ? null : o;
  }

  /// Lưới 468 điểm, cùng đơn vị với các nét.
  List<Offset> mesh() => _Fit(this).run();
}

/// Lưới từ một phần tử trong trả lời của máy: Android gửi thẳng lưới, iOS gửi các nét. null nếu không dùng được.
List<Offset>? meshFrom(Object? face, Size size) {
  if (face is Map) {
    return FaceOutline.parse(face, size)?.mesh().map((p) => Offset(p.dx / size.width, p.dy / size.height)).toList();
  }
  final f = face! as List;
  if (f.length < 936) return null;
  return [for (var i = 0; i < 936; i += 2) Offset(f[i] as double, f[i + 1] as double)];
}

Offset _mean(List<Offset> l) => l.reduce((a, b) => a + b) / l.length.toDouble();
double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

const _lipUp = [61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291];
const _lipLow = [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291];
const _innerUp = [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308];
const _innerLow = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308];
const _jaw = [234, 93, 132, 58, 172, 136, 150, 149, 176, 148, 152, 377, 400, 378, 379, 365, 397, 288, 361, 323, 454];

/// Môi dưới và cằm đi theo miệng, nên không nói lên nhiều về hướng của đầu.
const _loose = {
  146, 91, 181, 84, 17, 314, 405, 321, 375, 95, 88, 178, 87, 14, 317, 402, 318, 324, //
  172, 136, 150, 149, 176, 148, 152, 377, 400, 378, 379, 365, 397,
};

/// Độ dài cộng dồn dọc theo nét, chia về 0..1.
List<double> _along(List<Offset> k) {
  final out = [0.0];
  for (var i = 1; i < k.length; i++) {
    out.add(out.last + (k[i] - k[i - 1]).distance);
  }
  final all = math.max(out.last, 1e-9);
  return [for (final v in out) v / all];
}

/// Đường cong mềm qua các điểm (Catmull-Rom), chia mỗi đoạn thành [n] phần.
List<Offset> _curve(List<Offset> k, int n) {
  Offset at(int i) => k[i.clamp(0, k.length - 1)];
  final out = <Offset>[];
  for (var i = 0; i < k.length - 1; i++) {
    final a = at(i), b = at(i + 1), c1 = a + (b - at(i - 1)) / 6, c2 = b - (at(i + 2) - a) / 6;
    for (var j = 0; j < n; j++) {
      final t = j / n, s = 1 - t;
      out.add(a * (s * s * s) + c1 * (3 * s * s * t) + c2 * (3 * s * t * t) + b * (t * t * t));
    }
  }
  return out..add(k.last);
}

/// Các điểm trên nét tại những vị trí [at] (0..1, tăng dần).
List<Offset> _sample(List<Offset> line, List<double> at) {
  final k = _curve(line, 8), s = _along(k), out = <Offset>[];
  var i = 0;
  for (final t in at) {
    while (i < k.length - 2 && s[i + 1] < t) {
      i++;
    }
    final d = s[i + 1] - s[i];
    out.add(Offset.lerp(k[i], k[i + 1], d <= 0 ? 0 : ((t - s[i]) / d).clamp(0.0, 1.0))!);
  }
  return out;
}

class _Fit {
  _Fit(this.o) {
    final a = _mean(o.eyes.$1), b = _mean(o.eyes.$2), down = _mean(o.outerLips) - (a + b) / 2;
    v = down / math.max(down.distance, 1e-9);
    u = Offset(v.dy, -v.dx);
    // "Trái" là phía trái khi mặt đứng thẳng, dù máy đặt tên thế nào.
    (Offset, Offset) sides((List<Offset>, List<Offset>) k) => (_mean(k.$1), _mean(k.$2));
    bool swap((Offset, Offset) k) => _dot(k.$1, u) > _dot(k.$2, u);
    final e = swap(sides(o.eyes)), w = swap(sides(o.brows));
    eyeL = e ? o.eyes.$2 : o.eyes.$1;
    eyeR = e ? o.eyes.$1 : o.eyes.$2;
    browL = w ? o.brows.$2 : o.brows.$1;
    browR = w ? o.brows.$1 : o.brows.$2;
    jaw = _curve(o.contour, 4);
  }
  final FaceOutline o;
  late final Offset u, v;
  late final List<Offset> eyeL, eyeR, browL, browR, jaw;

  /// Các mốc: điểm số mấy trên lưới phải tới đâu, tin tới mức nào.
  final _id = <int>[], _to = <Offset>[], _w = <double>[];

  void _hook(int i, Offset to, double w) {
    _id.add(i);
    _to.add(to);
    _w.add(w);
  }

  List<Offset> run() {
    var m = [for (var i = 0; i < 468; i++) u * _x(i) + v * _y(i)];
    _curves(m);
    m = _pose();
    // Mỗi vòng chia nét theo hướng đầu vừa tìm được, nên khớp dần cả khi mặt quay nghiêng.
    for (var k = 0; k < 4; k++) {
      _id.clear();
      _to.clear();
      _w.clear();
      _curves(m);
      _brow(browTopL, browLowL, browL, m);
      _brow(browTopR.reversed.toList(), browLowR.reversed.toList(), browR, m);
      _contour(m);
      m = _pose();
    }
    return _pull(m);
  }

  /// Tách nét khép kín tại hai khóe thành mép trên và mép dưới, đều đi từ trái sang phải.
  (List<Offset>, List<Offset>) _split(List<Offset> p) {
    var i = 0, j = 0;
    for (var k = 1; k < p.length; k++) {
      if (_dot(p[k], u) < _dot(p[i], u)) i = k;
      if (_dot(p[k], u) > _dot(p[j], u)) j = k;
    }
    final n = p.length;
    final a = [for (var k = 0; k <= (j - i + n) % n; k++) p[(i + k) % n]];
    final b = [for (var k = 0; k <= (i - j + n) % n; k++) p[(i - k + n) % n]];
    return _dot(_mean(a), v) < _dot(_mean(b), v) ? (a, b) : (b, a);
  }

  void _curves(List<Offset> m) {
    void both(List<int> up, List<int> low, List<Offset> ring) {
      final (a, b) = _split(ring);
      for (final (ids, line) in [(up, a), (low, b)]) {
        final q = _sample(line, _along([for (final i in ids) m[i]]));
        for (var k = 0; k < ids.length; k++) {
          _hook(ids[k], q[k], k == 0 || k == ids.length - 1 ? .7 : 1);
        }
      }
    }

    both(upperL, lowerL, eyeL);
    both(upperR.reversed.toList(), lowerR.reversed.toList(), eyeR);
    both(_lipUp, _lipLow, o.outerLips);
    both(_innerUp, _innerLow, o.innerLips);
    // Mũi: chỉ dùng hai điểm rộng nhất, vì các điểm giữa mỗi đời Vision đặt một khác.
    const side = [129, 98, 2, 327, 358];
    for (final s in const [1.0, -1.0]) {
      double at(Offset q) => _dot(q, u) * s;
      _hook(side.reduce((a, b) => at(m[a]) <= at(m[b]) ? a : b), o.nose.reduce((a, b) => at(a) <= at(b) ? a : b), .5);
    }
  }

  /// Mày: Vision có thể cho một đường giữa hoặc cả viền, nên dùng đường cong bậc hai đi giữa các điểm.
  void _brow(List<int> top, List<int> low, List<Offset> line, List<Offset> m) {
    final x = [for (final q in line) _dot(q, u)];
    final from = x.reduce(math.min), wide = math.max(x.reduce(math.max) - from, 1e-6);
    final a = List.generate(3, (_) => Float64List(3)), b = List.generate(3, (_) => Float64List(1));
    for (var i = 0; i < line.length; i++) {
      final t = (x[i] - from) / wide - .5, p = [1.0, t, t * t], y = _dot(line[i], v);
      for (var r = 0; r < 3; r++) {
        for (var c = 0; c < 3; c++) {
          a[r][c] += p[r] * p[c];
        }
        b[r][0] += p[r] * y;
      }
    }
    a[2][2] += 1e-6;
    a[1][1] += 1e-6;
    _solve(a, b);
    final mid = [for (var k = 0; k < 5; k++) (m[top[k]] + m[low[k]]) / 2], at = _along(mid);
    for (var k = 0; k < 5; k++) {
      final t = at[k] - .5;
      final d = u * (from + at[k] * wide) + v * (b[0][0] + b[1][0] * t + b[2][0] * t * t) - mid[k];
      _hook(top[k], m[top[k]] + d, .7);
      _hook(low[k], m[low[k]] + d, .7);
    }
  }

  /// Hàm: kéo từng điểm ra tới nét theo tia từ chân mũi. Điểm nào nằm ngoài tầm của nét thì bỏ qua.
  void _contour(List<Offset> m) {
    final c = m[2];
    for (final i in _jaw) {
      final d = m[i] - c;
      double? far;
      for (var k = 0; k < jaw.length - 1; k++) {
        final e = jaw[k + 1] - jaw[k], r = jaw[k] - c, den = d.dx * e.dy - d.dy * e.dx;
        if (den.abs() < 1e-9) continue;
        final t = (r.dx * e.dy - r.dy * e.dx) / den, s = (r.dx * d.dy - r.dy * d.dx) / den;
        if (t > 0 && s >= 0 && s <= 1) far = t;
      }
      if (far != null) _hook(i, c + d * far, .7);
    }
  }

  /// Hướng, cỡ và độ nghiêng của đầu: phép chiếu mặt mẫu 3D khớp các mốc nhất.
  List<Offset> _pose() {
    final a = List.generate(4, (_) => Float64List(4)), b = List.generate(4, (_) => Float64List(2));
    for (var k = 0; k < _id.length; k++) {
      final i = _id[k], w = _w[k] * (_loose.contains(i) ? .4 : 1), p = [_x(i), _y(i), _z(i), 1.0];
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 4; c++) {
          a[r][c] += w * w * p[r] * p[c];
        }
        b[r][0] += w * w * p[r] * _to[k].dx;
        b[r][1] += w * w * p[r] * _to[k].dy;
      }
    }
    a[2][2] += .0003 * _id.length;
    _solve(a, b);
    double at(int i, int c) => b[0][c] * _x(i) + b[1][c] * _y(i) + b[2][c] * _z(i) + b[3][c];
    return [for (var i = 0; i < 468; i++) Offset(at(i, 0), at(i, 1))];
  }

  /// Kéo lưới về đúng các mốc; chỗ xa mốc thì giữ theo hướng đầu.
  List<Offset> _pull(List<Offset> m) {
    final n = _id.length;
    final a = [for (final i in _id) Float64List.fromList([for (final j in _id) _near(i)[j]])];
    final b = [for (var k = 0; k < n; k++) Float64List.fromList([_to[k].dx - m[_id[k]].dx, _to[k].dy - m[_id[k]].dy])];
    for (var k = 0; k < n; k++) {
      a[k][k] += .02 / (_w[k] * _w[k]);
    }
    _solve(a, b);
    final dx = Float64List(468), dy = Float64List(468);
    for (var k = 0; k < n; k++) {
      final f = _near(_id[k]);
      for (var i = 0; i < 468; i++) {
        dx[i] += f[i] * b[k][0];
        dy[i] += f[i] * b[k][1];
      }
    }
    return [for (var i = 0; i < 468; i++) m[i] + Offset(dx[i], dy[i])];
  }

  static final _table = <int, Float64List>{};

  /// Mức ảnh hưởng của mốc [i] lên từng điểm, theo khoảng cách trên mặt mẫu.
  static Float64List _near(int i) => _table[i] ??= Float64List.fromList([
        for (final q in _flat) () {
          final r = (q - _flat[i]).distance / .55;
          return r >= 1 ? 0.0 : math.pow(1 - r, 4) * (4 * r + 1);
        }(),
      ]);

  /// Mặt mẫu trải phẳng. Mặt mẫu ngậm miệng, nên tách môi dưới ra để hai môi không kéo lẫn nhau.
  static final List<Offset> _flat = () {
    final wide = _x(61).abs() * 1.05, up = {..._lipUp, ..._innerUp}, low = {..._lipLow, ..._innerLow}.difference(up);
    double line(double x) {
      double mx(int k) => (_x(_innerUp[k]) + _x(_innerLow[k])) / 2;
      double my(int k) => (_y(_innerUp[k]) + _y(_innerLow[k])) / 2;
      if (x <= mx(0)) return my(0);
      for (var k = 1; k < _innerUp.length; k++) {
        if (x <= mx(k)) return my(k - 1) + (my(k) - my(k - 1)) * (x - mx(k - 1)) / (mx(k) - mx(k - 1));
      }
      return my(_innerUp.length - 1);
    }

    return [
      for (var i = 0; i < 468; i++)
        Offset(_x(i), _y(i) +
            (_x(i).abs() < wide && !up.contains(i) && (low.contains(i) || _y(i) > line(_x(i)))
                ? .3 * math.sqrt(1 - math.pow(_x(i) / wide, 2))
                : 0)),
    ];
  }();

  static double _x(int i) => _face[i * 3] / 1000;
  static double _y(int i) => _face[i * 3 + 1] / 1000;
  static double _z(int i) => _face[i * 3 + 2] / 1000;
}

/// Giải hệ a·x = b tại chỗ (a đối xứng, xác định dương); kết quả nằm trong b.
void _solve(List<Float64List> a, List<Float64List> b) {
  final n = a.length, w = b[0].length;
  for (var k = 0; k < n; k++) {
    final p = a[k][k].abs() < 1e-12 ? 1e-12 : a[k][k];
    for (var i = k + 1; i < n; i++) {
      final f = a[i][k] / p;
      if (f == 0) continue;
      for (var j = k; j < n; j++) {
        a[i][j] -= f * a[k][j];
      }
      for (var j = 0; j < w; j++) {
        b[i][j] -= f * b[k][j];
      }
    }
  }
  for (var i = n - 1; i >= 0; i--) {
    for (var j = 0; j < w; j++) {
      var s = b[i][j];
      for (var k = i + 1; k < n; k++) {
        s -= a[i][k] * b[k][j];
      }
      b[i][j] = s / (a[i][i].abs() < 1e-12 ? 1e-12 : a[i][i]);
    }
  }
}

/// Khuôn mặt mẫu: x, y, z của 468 điểm, 1000 = bề ngang mặt, gốc giữa hai mắt, z âm là phía trước.
const _face = [
  0, 343, -200, 0, 196, -298, 0, 247, -195, -34, 70, -235, 0, 153, -309, 0, 101, -289, 0, -13, -174, -278, 10, -14, //
  0, -102, -143, 0, -158, -148, 0, -372, -90, 0, 359, -196, 0, 375, -184, 0, 387, -166, 0, 388, -162, 0, 405, -169, //
  0, 425, -180, 0, 447, -177, 0, 494, -144, 0, 220, -278, -37, 225, -222, -464, -134, 187, -169, 41, -58, -208, 44, //
  -55, -247, 41, -43, -300, 22, -8, -136, 30, -53, -223, -74, -65, -178, -71, -65, -265, -66, -51, -293, -49, -36, //
  -340, 46, 11, -153, 580, -100, -294, 0, 0, -487, 51, 195, -392, 24, 53, -209, 185, -103, -55, 335, -194, -48, 374, //
  -177, -107, 350, -170, -148, 368, -139, -89, 377, -160, -127, 384, -130, -189, 425, -77, -33, 196, -294, -38, 154, //
  -304, -354, -80, -26, -121, 85, -103, -124, 194, -192, -127, 175, -178, -342, 188, -52, -36, 107, -277, -247, -128, //
  -94, -307, -111, -64, -417, -219, 110, -75, -101, -131, -141, -53, -54, -225, 388, -65, -448, 460, 280, -94, 219, //
  -178, -63, 231, -182, -189, 400, -70, -177, 398, -81, -334, -134, -43, -127, 212, -170, -172, -127, -117, -178, //
  -160, -124, -241, -341, -40, -380, -185, 24, -211, -262, -84, -386, -95, 10, -430, -116, 93, -53, 356, -190, -98, //
  365, -167, -137, 372, -139, -85, 227, -170, -181, 399, -73, -162, 406, -99, -169, 397, -82, -75, 202, -235, -119, //
  393, -126, -82, 387, -144, -43, 386, -160, -54, 492, -141, -55, 445, -174, -53, 422, -176, -49, 403, -164, -44, //
  387, -156, -120, 391, -121, -129, 398, -128, -134, 407, -135, -142, 420, -128, -178, 320, -123, -494, 261, 353, 0, //
  235, -224, -144, 394, -98, -153, 400, -102, -50, 246, -184, -115, 239, -141, -56, 239, -184, -165, 110, -90, -237, //
  137, -81, -135, 194, -155, -346, -291, 30, -311, -235, -33, -263, -158, -85, -154, 452, -102, -86, -153, -144, //
  -112, -271, -113, -130, -367, -80, -280, 35, -25, -390, 75, 33, -114, 20, -47, -339, -29, -4, -91, 58, -117, -100, //
  177, -232, -446, 110, 77, -356, 97, -5, -299, 106, -43, -218, 99, -61, -162, 83, -69, -120, 64, -79, -38, -1, -159, //
  -444, 193, 62, -377, -33, 15, -20, 219, -276, -117, 122, -122, -503, 66, 332, -88, 43, -85, -140, 202, -114, -315, //
  0, 8, -101, 152, -214, -479, 362, 328, -114, 9, -37, -69, 125, -253, -348, 517, 60, -345, 579, 126, -489, 231, 208, //
  -408, 473, 114, -460, -38, 156, -162, 631, -80, -16, 234, -221, -155, 153, -109, -433, 35, 94, -239, 24, -40, -206, //
  27, -50, -172, 410, -95, -440, 281, 70, -85, 691, -77, -213, 649, 10, -273, 621, 61, 0, -271, -122, 0, 697, -90, //
  -174, 24, -52, -144, 17, -46, -125, 13, -38, -414, -37, 57, -146, -23, -49, -179, -34, -55, -213, -35, -53, -246, //
  -28, -44, -268, -18, -31, -491, -42, 269, -262, 18, -26, 0, 280, -187, -135, 296, -146, -94, 212, -193, -56, 281, //
  -183, 0, -56, -143, -283, 563, 16, -224, 598, -29, -87, 652, -123, -401, 532, 206, -124, -4, -42, -64, 61, -174, 0, //
  658, -134, -152, 673, -42, -477, 324, 196, -82, 388, -140, -91, 400, -148, -99, 415, -157, -104, 435, -153, -109, //
  475, -127, -153, 389, -104, -162, 386, -104, -172, 384, -104, -211, 351, -94, -383, 286, -14, -64, 26, -135, -85, //
  -28, -63, -109, -21, -48, -143, 395, -102, -389, 397, 41, -46, -39, -116, -133, 528, -112, 0, 62, -249, -36, 36, //
  -202, 0, 26, -211, -91, 123, -176, 0, 608, -154, 0, 548, -149, -68, 546, -140, -230, 456, -58, -177, 235, -105, //
  -184, 498, -83, -283, 235, -90, -221, 277, -99, -323, 306, -60, -82, 603, -142, -116, 149, -148, -267, 502, -25, //
  -210, 545, -57, -268, 406, -50, -430, 355, 80, -327, 428, -13, -454, 406, 173, -258, 329, -82, -90, 91, -146, -87, //
  194, -242, -112, 207, -197, -71, 164, -269, -113, -65, -73, -175, -90, -79, -231, -94, -77, -281, -84, -60, -317, //
  -63, -36, -348, 11, 23, -493, 140, 205, -314, 60, -10, -271, 69, -35, -216, 69, -52, -165, 60, -59, -127, 46, -60, //
  -100, 33, -62, -499, 165, 357, -111, 219, -178, -64, 93, -207, -60, 192, -274, -40, 214, -258, -60, 202, -255, //
  -102, 231, -164, -33, 216, -269, -28, 231, -222, -100, 8, -42, -79, 11, -67, -64, 12, -96, -282, -9, -18, -313, //
  -28, -14, 34, 70, -235, 278, 10, -14, 37, 225, -222, 464, -134, 187, 169, 41, -58, 208, 44, -55, 247, 41, -43, 300, //
  22, -8, 136, 30, -53, 223, -74, -65, 178, -71, -65, 265, -66, -51, 293, -49, -36, 340, 46, 11, 153, 580, -100, 294, //
  0, 0, 487, 51, 195, 392, 24, 53, 209, 185, -103, 55, 335, -194, 48, 374, -177, 107, 350, -170, 137, 372, -139, 89, //
  377, -160, 116, 384, -131, 189, 425, -77, 33, 196, -294, 38, 154, -304, 354, -80, -26, 121, 85, -103, 124, 194, //
  -192, 127, 175, -178, 342, 188, -52, 36, 107, -277, 247, -128, -94, 307, -111, -64, 417, -219, 110, 75, -101, -131, //
  141, -53, -54, 225, 388, -65, 448, 460, 280, 94, 219, -178, 63, 231, -182, 181, 399, -73, 169, 397, -82, 334, -134, //
  -43, 127, 212, -170, 172, -127, -117, 178, -160, -124, 241, -341, -40, 380, -185, 24, 211, -262, -84, 386, -95, 10, //
  430, -116, 93, 53, 356, -190, 98, 365, -167, 126, 375, -139, 85, 227, -170, 172, 398, -76, 153, 400, -102, 161, //
  397, -83, 75, 202, -235, 108, 389, -124, 82, 387, -144, 43, 386, -160, 54, 492, -141, 55, 445, -174, 53, 422, -176, //
  49, 403, -164, 44, 387, -156, 108, 390, -121, 119, 393, -126, 134, 407, -135, 142, 420, -128, 178, 320, -123, 494, //
  261, 353, 133, 394, -99, 143, 395, -102, 50, 246, -184, 115, 239, -141, 56, 239, -184, 165, 110, -90, 237, 137, //
  -81, 135, 194, -155, 346, -291, 30, 311, -235, -33, 263, -158, -85, 154, 452, -102, 86, -153, -144, 112, -271, //
  -113, 130, -367, -80, 280, 35, -25, 390, 75, 33, 114, 20, -47, 339, -29, -4, 91, 58, -117, 100, 177, -232, 446, //
  110, 77, 356, 97, -5, 299, 106, -43, 218, 99, -61, 162, 83, -69, 120, 64, -79, 38, -1, -159, 444, 193, 62, 377, //
  -33, 15, 20, 219, -276, 117, 122, -122, 503, 66, 332, 88, 43, -85, 140, 202, -114, 315, 0, 8, 101, 152, -214, 479, //
  362, 328, 114, 9, -37, 69, 125, -253, 348, 517, 60, 345, 579, 126, 489, 231, 208, 408, 473, 114, 460, -38, 156, //
  162, 631, -80, 16, 234, -221, 155, 153, -109, 433, 35, 94, 239, 24, -40, 206, 27, -50, 162, 406, -99, 440, 281, 70, //
  85, 691, -77, 213, 649, 10, 273, 621, 61, 174, 24, -52, 144, 17, -46, 125, 13, -38, 414, -37, 57, 146, -23, -49, //
  179, -34, -55, 213, -35, -53, 246, -28, -44, 268, -18, -31, 491, -42, 269, 262, 18, -26, 135, 296, -146, 94, 212, //
  -193, 56, 281, -183, 283, 563, 16, 224, 598, -29, 87, 652, -123, 401, 532, 206, 124, -4, -42, 64, 61, -174, 152, //
  673, -42, 477, 324, 196, 82, 388, -140, 91, 400, -148, 99, 415, -157, 104, 435, -153, 109, 475, -127, 142, 390, //
  -105, 153, 389, -104, 162, 386, -104, 211, 351, -94, 383, 286, -14, 64, 26, -135, 85, -28, -63, 109, -21, -48, 133, //
  393, -101, 389, 397, 41, 46, -39, -116, 133, 528, -112, 36, 36, -202, 91, 123, -176, 68, 546, -140, 230, 456, -58, //
  177, 235, -105, 184, 498, -83, 283, 235, -90, 221, 277, -99, 323, 306, -60, 82, 603, -142, 116, 149, -148, 267, //
  502, -25, 210, 545, -57, 268, 406, -50, 430, 355, 80, 327, 428, -13, 454, 406, 173, 258, 329, -82, 90, 91, -146, //
  87, 194, -242, 112, 207, -197, 71, 164, -269, 113, -65, -73, 175, -90, -79, 231, -94, -77, 281, -84, -60, 317, -63, //
  -36, 348, 11, 23, 493, 140, 205, 314, 60, -10, 271, 69, -35, 216, 69, -52, 165, 60, -59, 127, 46, -60, 100, 33, //
  -62, 499, 165, 357, 111, 219, -178, 64, 93, -207, 60, 192, -274, 40, 214, -258, 60, 202, -255, 102, 231, -164, 33, //
  216, -269, 28, 231, -222, 100, 8, -42, 79, 11, -67, 64, 12, -96, 282, -9, -18, 313, -28, -14,
];
