import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Số thứ tự các điểm trên lưới mặt 468 điểm. "L" là phía trái tấm ảnh.
const ovalIdx = [
  10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, //
  148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109,
];
const lipsOut = [61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291, 375, 321, 405, 314, 17, 84, 181, 91, 146];
const lipsIn = [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308, 324, 318, 402, 317, 14, 87, 178, 88, 95];

/// Mí trên và mí dưới, từ đuôi mắt vào đầu mắt.
const upperL = [33, 246, 161, 160, 159, 158, 157, 173, 133];
const lowerL = [33, 7, 163, 144, 145, 153, 154, 155, 133];
const upperR = [263, 466, 388, 387, 386, 385, 384, 398, 362];
const lowerR = [263, 249, 390, 373, 374, 380, 381, 382, 362];

/// Chân mày: mép trên rồi mép dưới, từ đuôi vào đầu.
const browTopL = [70, 63, 105, 66, 107], browLowL = [46, 53, 52, 65, 55];
const browTopR = [300, 293, 334, 296, 336], browLowR = [276, 283, 282, 295, 285];

/// Một khuôn mặt đã dò xong. Tọa độ 0..1 theo ảnh nên dùng được cho mọi cỡ ảnh.
class BeautyFace {
  BeautyFace(this.points, {this.irises = const [], this.skin = const Color(0xFFD9A78C)});
  final List<Offset> points;

  /// Tâm hai tròng mắt (trái ảnh, phải ảnh).
  final List<Offset> irises;
  final Color skin;

  FaceGeo at(Size s) => FaceGeo(
      [for (final p in points) Offset(p.dx * s.width, p.dy * s.height)],
      [for (final p in irises) Offset(p.dx * s.width, p.dy * s.height)], skin);

  /// Đo màu da và tìm tròng mắt từ điểm ảnh RGBA.
  static BeautyFace measure(List<Offset> points, Uint8List rgba, int w, int h) {
    final g = BeautyFace(points).at(Size(w.toDouble(), h.toDouble()));
    int px(double x, double y) => (y.round().clamp(0, h - 1) * w + x.round().clamp(0, w - 1)) * 4;
    // Lấy trung vị trên trán, má và cằm: một chỗ có tóc hay bóng cũng không làm lệch.
    final spots = <int>[];
    for (final i in const [151, 9, 50, 280, 205, 425, 117, 346, 199, 101, 330]) {
      for (var a = -1; a <= 1; a++) {
        for (var b = -1; b <= 1; b++) {
          spots.add(px(g.p[i].dx + a * g.unit * .02, g.p[i].dy + b * g.unit * .02));
        }
      }
    }
    int mid(int c) => (spots.map((i) => rgba[i + c]).toList()..sort())[spots.length * 6 ~/ 10];
    final skin = Color.fromARGB(255, mid(0), mid(1), mid(2));

    Offset iris(List<int> up, List<int> low) {
      final eye = g.eyePath(up, low);
      final r = g.irisRadius(up);
      final box = eye.getBounds();
      final c0 = box.center;
      var best = double.infinity, at = c0;
      for (var dx = -0.32; dx <= 0.321; dx += 0.04) {
        for (var dy = -0.2; dy <= 0.21; dy += 0.1) {
          final c = c0 + g.u * (box.width * dx) + g.v * (box.height * dy);
          var sum = 0.0, n = 0;
          for (var i = 0; i < 24; i++) {
            final q = c + Offset.fromDirection(i * math.pi / 12, r * (i.isEven ? 0.45 : 0.85));
            if (!eye.contains(q)) continue;
            final k = px(q.dx, q.dy);
            sum += rgba[k] * .3 + rgba[k + 1] * .59 + rgba[k + 2] * .11;
            n++;
          }
          if (n < 8) continue;
          // Hơi ưu tiên giữa mắt, để mi dày ở đuôi mắt không bị nhầm là tròng.
          final score = sum / n + (dx.abs() + dy.abs()) * 30;
          if (score < best) {
            best = score;
            at = c;
          }
        }
      }
      return Offset(at.dx / w, at.dy / h);
    }

    return BeautyFace(points, irises: [iris(upperL, lowerL), iris(upperR, lowerR)], skin: skin);
  }
}

/// Khuôn mặt tính theo điểm ảnh, cùng hệ trục riêng: [u] sang phải, [v] xuống cằm.
class FaceGeo {
  FaceGeo(this.p, this.irises, this.skin) {
    final e = p[263] - p[33];
    u = e.distance < 1e-6 ? const Offset(1, 0) : e / e.distance;
    v = Offset(-u.dy, u.dx);
    if (dot(p[152] - p[10], v) < 0) v = -v;
    // Mặt quay nghiêng thì bề ngang co lại, nên lấy thêm chiều cao làm chuẩn.
    unit = math.max((p[454] - p[234]).distance, (p[152] - p[10]).distance * 0.72);
  }
  final List<Offset> p, irises;
  final Color skin;
  late final Offset u;
  late Offset v;
  late final double unit;

  static double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  /// Cùng khuôn mặt, tính theo tấm ảnh cắt ở [box] rồi co về cỡ [size].
  FaceGeo within(Rect box, Size size) {
    Offset f(Offset q) => Offset((q.dx - box.left) * size.width / box.width, (q.dy - box.top) * size.height / box.height);
    return FaceGeo([for (final q in p) f(q)], [for (final q in irises) f(q)], skin);
  }

  List<Offset> all(List<int> i) => [for (final k in i) p[k]];
  Offset mean(List<int> i) => all(i).reduce((a, b) => a + b) / i.length.toDouble();
  Offset get center => mean(const [10, 152, 234, 454]);

  /// Điểm cách [o] một đoạn tính theo bề ngang mặt.
  Offset move(Offset o, double du, double dv) => o + u * (du * unit) + v * (dv * unit);

  Path eyePath(List<int> up, List<int> low) => smooth([...all(up), ...all(low).reversed.skip(1).take(low.length - 2)]);
  double irisRadius(List<int> up) => (p[up.first] - p[up.last]).distance * 0.205;

  late final Path oval = smooth(all(ovalIdx));
  late final Path lips = Path.combine(PathOperation.difference, smooth(all(lipsOut)), mouth);
  late final Path mouth = smooth(all(lipsIn));
  late final Path eyeL = eyePath(upperL, lowerL), eyeR = eyePath(upperR, lowerR);
  late final Path eyes = Path()..addPath(eyeL, Offset.zero)..addPath(eyeR, Offset.zero);
  Path brow(List<int> top, List<int> low) => smooth([...all(top), ...all(low).reversed]);
}

/// Gộp nhiều hình rời nhau để tô một lần: mỗi lần tô có làm mờ là vài lượt GPU.
Path join(Iterable<Path> all) => all.fold(Path(), (out, p) => out..addPath(p, Offset.zero));

/// Đường cong khép kín đi qua mọi điểm (Catmull-Rom).
Path smooth(List<Offset> k, {bool close = true}) {
  final n = k.length;
  final path = Path()..moveTo(k[0].dx, k[0].dy);
  Offset at(int i) => close ? k[(i + n) % n] : k[i.clamp(0, n - 1)];
  for (var i = 0; i < (close ? n : n - 1); i++) {
    final a = at(i), b = at(i + 1);
    final c1 = a + (b - at(i - 1)) / 6, c2 = b - (at(i + 2) - a) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, b.dx, b.dy);
  }
  return close ? (path..close()) : path;
}
