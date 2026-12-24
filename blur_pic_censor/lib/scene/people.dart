import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../beauty/beauty_engine.dart' show drawImage, scaleImage;
import '../engine/effects.dart';
import '../engine/photo.dart';
import '../services/vision.dart';
import 'inpaint.dart';

/// Một người trong ảnh. Khung tính theo tỉ lệ 0..1.
class Person {
  const Person(this.id, this.box, this.area, this.face);
  final int id;
  final ui.Rect box;
  final double area;
  final ui.Rect? face;
}

/// Bản đồ người: [alpha] là mức thuộc về người, [labels] là số thứ tự người (0 = nền).
class PeopleMap {
  PeopleMap(this.w, this.h, this.alpha, this.labels, this.people);
  PeopleMap.none(this.w, this.h) : alpha = Uint8List(w * h), labels = Uint8List(w * h), people = const [];
  final int w, h;
  final Uint8List alpha, labels;

  /// Người chính (to nhất) đứng đầu.
  final List<Person> people;

  /// Mặt nạ của những người có số trong [ids] (null = tất cả).
  Uint8List only(Set<int>? ids) {
    if (ids == null) return alpha;
    final o = Uint8List(alpha.length);
    for (var i = 0; i < o.length; i++) {
      if (ids.contains(labels[i])) o[i] = alpha[i];
    }
    return o;
  }

  /// Tính lại khung sau khi sửa [alpha]/[labels].
  PeopleMap measured() => PeopleMap(w, h, alpha, labels, _measure(w, h, alpha, labels, {for (final p in people) p.id: p.face}));
}

Future<ui.Image> maskImage(Uint8List alpha, int w, int h) {
  final o = Uint32List(alpha.length);
  for (var i = 0; i < o.length; i++) {
    o[i] = alpha[i] * 0x01010101;
  }
  return imageFromRgba(o.buffer.asUint8List(), w, h);
}

const _side = 768.0;

Future<PeopleMap> findPeople(ui.Image image) async {
  final img = scaleImage(image, _side);
  final w = img.width, h = img.height;
  try {
    final alpha = Uint8List(w * h);
    final whole = await Vision.instance.subjectAlpha(img);
    if (whole != null) _merge(alpha, w, h, whole.alpha, whole.w, whole.h, 0, 0, w, h);
    final photo = Photo(image.clone());
    final List<Detection> found;
    try {
      found = await Vision.instance.detect(photo, {Target.faces});
    } finally {
      photo.dispose();
    }
    final faces = [for (final d in found) ui.Rect.fromPoints(d.corners[0], d.corners[2])];
    // Người ở xa hay bị bỏ sót khi nhìn cả tấm: cắt riêng vùng quanh họ rồi tách lại.
    for (final f in faces.take(12)) {
      if (f.width > .2 && _covered(alpha, w, h, f) > .6) continue;
      final box = ui.Rect.fromLTRB(f.center.dx - f.width * 2.6, f.top - f.height * .9, f.center.dx + f.width * 2.6, f.top + f.height * 8)
          .intersect(const ui.Rect.fromLTWH(0, 0, 1, 1));
      final src = ui.Rect.fromLTRB(box.left * image.width, box.top * image.height, box.right * image.width, box.bottom * image.height);
      final k = 512 / math.max(src.width, src.height);
      final size = ui.Size((src.width * k).roundToDouble(), (src.height * k).roundToDouble());
      if (size.width < 16 || size.height < 16) continue;
      final crop = drawImage(size, (c) => c.drawImageRect(image, src, ui.Offset.zero & size, ui.Paint()..filterQuality = ui.FilterQuality.medium));
      try {
        final r = await Vision.instance.subjectAlpha(crop);
        if (r != null) {
          _merge(alpha, w, h, r.alpha, r.w, r.h, (box.left * w).round(), (box.top * h).round(), (box.right * w).round(), (box.bottom * h).round());
        }
      } finally {
        crop.dispose();
      }
    }
    final rgba = (await img.toByteData())!.buffer.asUint8List();
    return await _split(rgba, alpha, w, h, faces);
  } finally {
    img.dispose();
  }
}

Future<PeopleMap> _split(Uint8List rgba, Uint8List alpha, int w, int h, List<ui.Rect> faces) =>
    Isolate.run(() => splitPeople(rgba, refineAlpha(rgba, alpha, w, h), w, h, faces));

double _covered(Uint8List a, int w, int h, ui.Rect f) {
  var s = 0, n = 0;
  for (var y = (f.top * h).round(); y < f.bottom * h && y < h; y += 2) {
    for (var x = (f.left * w).round(); x < f.right * w && x < w; x += 2) {
      if (x < 0 || y < 0) continue;
      if (a[y * w + x] > 127) s++;
      n++;
    }
  }
  return n == 0 ? 0 : s / n;
}

/// Đắp mặt nạ m (mw x mh) vào khung [l,t,r,b] của [a], giữ giá trị lớn hơn.
void _merge(Uint8List a, int w, int h, Uint8List m, int mw, int mh, int l, int t, int r, int b) {
  for (var y = math.max(0, t); y < math.min(h, b); y++) {
    final v = ((y - t + .5) * mh / (b - t) - .5).clamp(0.0, mh - 1.0), y0 = v.floor(), y1 = math.min(mh - 1, y0 + 1), dy = v - y0;
    for (var x = math.max(0, l); x < math.min(w, r); x++) {
      final u = ((x - l + .5) * mw / (r - l) - .5).clamp(0.0, mw - 1.0), x0 = u.floor(), x1 = math.min(mw - 1, x0 + 1), dx = u - x0;
      final top = m[y0 * mw + x0] * (1 - dx) + m[y0 * mw + x1] * dx, low = m[y1 * mw + x0] * (1 - dx) + m[y1 * mw + x1] * dx;
      final p = (top * (1 - dy) + low * dy).round();
      if (p > a[y * w + x]) a[y * w + x] = p;
    }
  }
}

/// Kéo mép mặt nạ về đúng đường viền có trong ảnh (guided filter).
Uint8List refineAlpha(Uint8List rgba, Uint8List alpha, int w, int h) {
  final n = w * h, r = math.max(3, (math.max(w, h) * .009).round());
  final i3 = [for (var c = 0; c < 3; c++) Float32List(n)], a = Float32List(n);
  for (var i = 0; i < n; i++) {
    a[i] = alpha[i] / 255;
    for (var c = 0; c < 3; c++) {
      i3[c][i] = rgba[i * 4 + c] / 255;
    }
  }
  final tmp = Float32List(n);
  Float32List mul(Float32List x, Float32List y) {
    for (var i = 0; i < n; i++) {
      tmp[i] = x[i] * y[i];
    }
    return _box(tmp, w, h, r);
  }

  final m = [for (final c in i3) _box(c, w, h, r)], ma = _box(a, w, h, r);
  final ca = [for (final c in i3) mul(c, a)];
  final rr = mul(i3[0], i3[0]), rg = mul(i3[0], i3[1]), rb = mul(i3[0], i3[2]);
  final gg = mul(i3[1], i3[1]), gb = mul(i3[1], i3[2]), bb = mul(i3[2], i3[2]);
  final k = [for (var c = 0; c < 4; c++) Float32List(n)];
  const eps = .0015;
  for (var i = 0; i < n; i++) {
    final x = m[0][i], y = m[1][i], z = m[2][i], t = ma[i];
    if (t < .002 || t > .998) {
      k[3][i] = t;
      continue;
    }
    final p = ca[0][i] - x * t, q = ca[1][i] - y * t, s = ca[2][i] - z * t;
    final xx = rr[i] - x * x + eps, xy = rg[i] - x * y, xz = rb[i] - x * z;
    final yy = gg[i] - y * y + eps, yz = gb[i] - y * z, zz = bb[i] - z * z + eps;
    final c0 = yy * zz - yz * yz, c1 = xz * yz - xy * zz, c2 = xy * yz - xz * yy;
    final det = xx * c0 + xy * c1 + xz * c2;
    final u = (c0 * p + c1 * q + c2 * s) / det;
    final v = (c1 * p + (xx * zz - xz * xz) * q + (xy * xz - xx * yz) * s) / det;
    final e = (c2 * p + (xy * xz - xx * yz) * q + (xx * yy - xy * xy) * s) / det;
    k[0][i] = u;
    k[1][i] = v;
    k[2][i] = e;
    k[3][i] = t - u * x - v * y - e * z;
  }
  final mk = [for (final c in k) _box(c, w, h, r)], o = Uint8List(n);
  for (var i = 0; i < n; i++) {
    // Chỗ mặt nạ đã chắc chắn thì giữ, chỉ sửa quanh mép.
    final v = ma[i] < .004
        ? 0.0
        : ma[i] > .996
            ? 1.0
            : (mk[0][i] * i3[0][i] + mk[1][i] * i3[1][i] + mk[2][i] * i3[2][i] + mk[3][i]).clamp(0.0, 1.0);
    o[i] = (v * 255).round();
  }
  return o;
}

Float32List _box(Float32List v, int w, int h, int r) {
  final t = Float32List(w * h), o = Float32List(w * h);
  for (var y = 0; y < h; y++) {
    var s = 0.0, n = 0;
    for (var x = -r; x < w; x++) {
      if (x + r < w) { s += v[y * w + x + r]; n++; }
      if (x - r - 1 >= 0) { s -= v[y * w + x - r - 1]; n--; }
      if (x >= 0) t[y * w + x] = s / n;
    }
  }
  for (var x = 0; x < w; x++) {
    var s = 0.0, n = 0;
    for (var y = -r; y < h; y++) {
      if (y + r < h) { s += t[(y + r) * w + x]; n++; }
      if (y - r - 1 >= 0) { s -= t[(y - r - 1) * w + x]; n--; }
      if (y >= 0) o[y * w + x] = s / n;
    }
  }
  return o;
}

/// Chia mặt nạ chung thành từng người: vùng rời nhau là người khác nhau, vùng dính nhau thì
/// loang từ từng khuôn mặt ra và gặp nhau ở chỗ màu đổi (mép áo, mép tóc).
PeopleMap splitPeople(Uint8List rgba, Uint8List alpha, int w, int h, List<ui.Rect> faces) {
  final labels = Uint8List(w * h), comp = Int32List(w * h), stack = <int>[];
  final faceOf = <int, ui.Rect?>{};
  var parts = 0, next = 1;
  for (var i = 0; i < w * h; i++) {
    if (alpha[i] < 128 || comp[i] != 0) continue;
    comp[i] = ++parts;
    stack.add(i);
    final all = <int>[];
    while (stack.isNotEmpty) {
      final p = stack.removeLast(), x = p % w;
      all.add(p);
      for (final (q, ok) in [(p - 1, x > 0), (p + 1, x < w - 1), (p - w, p >= w), (p + w, p < w * (h - 1))]) {
        if (ok && alpha[q] >= 128 && comp[q] == 0) {
          comp[q] = parts;
          stack.add(q);
        }
      }
    }
    final inside = [
      for (final f in faces)
        if (_hits(comp, w, h, f, parts)) f,
    ];
    // Đốm vụn không có mặt thì bỏ.
    if (inside.isEmpty && all.length < w * h * .004) {
      for (final p in all) {
        alpha[p] = 0;
      }
      continue;
    }
    if (next > 40) break;
    if (inside.length < 2) {
      for (final p in all) {
        labels[p] = next;
      }
      faceOf[next++] = inside.firstOrNull;
    } else {
      _spread(rgba, comp, parts, labels, w, h, inside, next);
      for (final f in inside) {
        faceOf[next++] = f;
      }
    }
  }
  // Mép mờ thuộc về người gần nhất.
  var ring = [for (var i = 0; i < w * h; i++) if (labels[i] != 0) i];
  for (var d = 0; d < 14 && ring.isNotEmpty; d++) {
    final out = <int>[];
    for (final p in ring) {
      final x = p % w;
      for (final (q, ok) in [(p - 1, x > 0), (p + 1, x < w - 1), (p - w, p >= w), (p + w, p < w * (h - 1))]) {
        if (ok && labels[q] == 0 && alpha[q] > 0) {
          labels[q] = labels[p];
          out.add(q);
        }
      }
    }
    ring = out;
  }
  for (var i = 0; i < w * h; i++) {
    if (labels[i] == 0) alpha[i] = 0;
  }
  return PeopleMap(w, h, alpha, labels, _measure(w, h, alpha, labels, faceOf));
}

/// Dijkstra nhiều nguồn: đi trong vùng cùng màu thì rẻ, băng qua chỗ đổi màu thì đắt.
void _spread(Uint8List rgba, Int32List comp, int part, Uint8List labels, int w, int h, List<ui.Rect> faces, int first) {
  final c = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = y * w + x;
      if (comp[p] != part) continue;
      for (var i = 0; i < 3; i++) {
        var s = 0, n = 0;
        for (var v = math.max(0, y - 1); v <= math.min(h - 1, y + 1); v++) {
          for (var u = math.max(0, x - 1); u <= math.min(w - 1, x + 1); u++) {
            s += rgba[(v * w + u) * 4 + i];
            n++;
          }
        }
        c[p * 3 + i] = s ~/ n;
      }
    }
  }
  final far = Int32List(w * h)..fillRange(0, w * h, 1 << 30);
  final buckets = <int, List<int>>{};
  var waiting = 0;
  void push(int p, int d, int id) {
    if (d >= far[p]) return;
    far[p] = d;
    labels[p] = id;
    (buckets[d] ??= []).add(p);
    waiting++;
  }

  final bySize = [for (var i = 0; i < faces.length; i++) i]..sort((a, b) => faces[b].width.compareTo(faces[a].width));
  for (final (rank, k) in bySize.indexed) {
    final f = faces[k];
    for (var y = math.max(0, (f.top * h).floor()); y < math.min(h, (f.bottom + f.height) * h); y++) {
      for (var x = math.max(0, (f.left * w).floor()); x < math.min(w, f.right * w); x++) {
        final p = y * w + x;
        if (comp[p] != part) continue;
        final dx = (x / w - f.center.dx) / f.width, dy = (y / h - f.center.dy) / f.height;
        final head = dx * dx + dy * dy < .16, chest = dy > .6 && dx.abs() < .22;
        if (!head && !chest) continue;
        // Ngực người đứng sau có thể đã bị người to hơn che.
        final hidden = bySize.take(rank).any((o) {
          final g = faces[o], gx = (x / w - g.center.dx).abs() / g.width, gy = (y / h - g.center.dy) / g.height;
          return gx * gx + gy * gy < .2 || (gy > .5 && gx < .85);
        });
        if (head ? far[p] > 0 : !hidden) push(p, 0, first + k);
      }
    }
  }
  final step = [for (final f in faces) math.max(4, (400 / (f.width * w)).round())];
  for (var d = 0; waiting > 0; d++) {
    final now = buckets.remove(d);
    if (now == null) continue;
    for (var i = 0; i < now.length; i++) {
      final p = now[i];
      waiting--;
      if (far[p] != d) continue;
      final x = p % w, id = labels[p];
      for (final (q, ok) in [(p - 1, x > 0), (p + 1, x < w - 1), (p - w, p >= w), (p + w, p < w * (h - 1))]) {
        if (!ok || comp[q] != part) continue;
        final e = (c[p * 3] - c[q * 3]).abs() + (c[p * 3 + 1] - c[q * 3 + 1]).abs() + (c[p * 3 + 2] - c[q * 3 + 2]).abs();
        // Thân dài xuống dưới nên đi xuống rẻ hơn đi ngang.
        push(q, d + (q == p + w ? step[id - first] ~/ 4 : step[id - first]) + 18 * math.max(0, e - 6), id);
      }
    }
  }
}

bool _hits(Int32List comp, int w, int h, ui.Rect f, int part) {
  var n = 0, s = 0;
  for (var i = 1; i < 6; i++) {
    for (var j = 1; j < 6; j++) {
      final x = ((f.left + f.width * i / 6) * w).floor(), y = ((f.top + f.height * j / 6) * h).floor();
      if (x < 0 || y < 0 || x >= w || y >= h) continue;
      n++;
      if (comp[y * w + x] == part) s++;
    }
  }
  return n > 0 && s * 2 > n;
}

List<Person> _measure(int w, int h, Uint8List alpha, Uint8List labels, Map<int, ui.Rect?> faceOf) {
  final l = List.filled(256, w), t = List.filled(256, h), r = List.filled(256, 0), b = List.filled(256, 0), n = List.filled(256, 0);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = y * w + x, k = labels[p];
      if (k == 0 || alpha[p] < 90) continue;
      n[k]++;
      l[k] = math.min(l[k], x);
      r[k] = math.max(r[k], x + 1);
      t[k] = math.min(t[k], y);
      b[k] = math.max(b[k], y + 1);
    }
  }
  return [
    for (var k = 1; k < 256; k++)
      if (n[k] > w * h * .0004) Person(k, ui.Rect.fromLTRB(l[k] / w, t[k] / h, r[k] / w, b[k] / h), n[k] / (w * h), faceOf[k]),
  ]..sort((x, y) => y.area.compareTo(x.area));
}

/// Nét cọ: các điểm và bán kính theo tỉ lệ chiều ngang ảnh (x: 0..1, y: 0..cao/ngang).
class Stroke {
  Stroke(this.points, this.radius, {this.add = false});
  final List<ui.Offset> points;
  final double radius;
  final bool add;

  /// Gọi [set] cho mọi ô mà nét đi qua, kèm độ mềm 0..1.
  void visit(int w, int h, void Function(int p, double k) set) {
    final r = radius * w;
    for (var i = 0; i < points.length; i++) {
      final a = points[math.max(0, i - 1)] * w.toDouble(), b = points[i] * w.toDouble();
      final x0 = math.max(0, (math.min(a.dx, b.dx) - r).floor()), x1 = math.min(w - 1, (math.max(a.dx, b.dx) + r).ceil());
      final y0 = math.max(0, (math.min(a.dy, b.dy) - r).floor()), y1 = math.min(h - 1, (math.max(a.dy, b.dy) + r).ceil());
      final d = b - a, len = d.distanceSquared;
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          final q = ui.Offset(x + .5, y + .5) - a;
          final t = len == 0 ? 0.0 : ((q.dx * d.dx + q.dy * d.dy) / len).clamp(0.0, 1.0);
          final far = (q - d * t).distance;
          if (far < r) set(y * w + x, math.min(1, (r - far) / math.max(1, r * .25)));
        }
      }
    }
  }
}

/// Bản đồ cho bộ lấp nền khi xóa những người [ids] và các nét cọ.
Uint8List holeMap(PeopleMap m, Set<int> ids, List<Stroke> strokes) {
  final w = m.w, h = m.h, kind = Uint8List(w * h);
  // Nới ra vài điểm để ăn hết viền mờ quanh người bị xóa.
  var ring = <int>[];
  for (var i = 0; i < w * h; i++) {
    if (m.labels[i] == 0) continue;
    if (ids.contains(m.labels[i])) {
      if (m.alpha[i] > 10) {
        kind[i] = kHole;
        ring.add(i);
      }
    } else if (m.alpha[i] > 60) {
      kind[i] = kSubject;
    }
  }
  final grow = math.max(3, (math.max(w, h) * .011).round());
  for (var d = 0; d < grow; d++) {
    final out = <int>[];
    for (final p in ring) {
      final x = p % w;
      for (final (q, ok) in [(p - 1, x > 0), (p + 1, x < w - 1), (p - w, p >= w), (p + w, p < w * (h - 1))]) {
        // Ranh giữa hai người luôn pha màu cả hai, nên lấn sang người giữ lại 2 điểm.
        if (ok && (kind[q] == kKeep || (d < 2 && kind[q] == kSubject))) {
          kind[q] = kHole;
          out.add(q);
        }
      }
    }
    ring = out;
  }
  for (final s in strokes) {
    s.visit(w, h, (p, _) => kind[p] = kHole);
  }
  return kind;
}

/// Phần nền với chỗ có người được loang màu kín, cỡ rất nhỏ. Dùng để làm mờ nền mà không bị quầng quanh người.
({Uint8List rgba, int w, int h}) plainBackground(Uint8List rgba, Uint8List alpha, int w, int h) {
  const step = 8;
  final sw = math.max(1, w ~/ step), sh = math.max(1, h ~/ step);
  final c = Float32List(sw * sh * 3), k = Float32List(sw * sh);
  for (var y = 0; y < sh * step && y < h; y++) {
    for (var x = 0; x < sw * step && x < w; x++) {
      final p = y * w + x, a = alpha[p] > 8 ? 0 : 1, q = (y ~/ step) * sw + x ~/ step;
      k[q] += a;
      for (var i = 0; i < 3; i++) {
        c[q * 3 + i] += rgba[p * 4 + i] * a;
      }
    }
  }
  for (var q = 0; q < sw * sh; q++) {
    if (k[q] < step * step / 3) {
      k[q] = 0;
    } else {
      for (var i = 0; i < 3; i++) {
        c[q * 3 + i] /= k[q];
      }
      k[q] = 1;
    }
  }
  for (var left = true, round = 0; left && round < sw + sh; round++) {
    left = false;
    final was = Float32List.fromList(k);
    for (var y = 0; y < sh; y++) {
      for (var x = 0; x < sw; x++) {
        final q = y * sw + x;
        if (was[q] > 0) continue;
        var n = 0, r = 0.0, g = 0.0, b = 0.0;
        for (var j = math.max(0, y - 1); j <= math.min(sh - 1, y + 1); j++) {
          for (var i = math.max(0, x - 1); i <= math.min(sw - 1, x + 1); i++) {
            final o = j * sw + i;
            if (was[o] == 0) continue;
            n++;
            r += c[o * 3];
            g += c[o * 3 + 1];
            b += c[o * 3 + 2];
          }
        }
        if (n == 0) {
          left = true;
          continue;
        }
        c[q * 3] = r / n;
        c[q * 3 + 1] = g / n;
        c[q * 3 + 2] = b / n;
        k[q] = 1;
      }
    }
  }
  final o = Uint8List(sw * sh * 4);
  for (var q = 0; q < sw * sh; q++) {
    for (var i = 0; i < 3; i++) {
      o[q * 4 + i] = c[q * 3 + i].round().clamp(0, 255);
    }
    o[q * 4 + 3] = 255;
  }
  return (rgba: o, w: sw, h: sh);
}
