import 'dart:math' as math;
import 'dart:typed_data';

/// Loại điểm ảnh khi lấp nền.
const kKeep = 0, kHole = 1, kSubject = 2;

/// Lấp các vùng [kHole] bằng nền lấy từ chỗ khác trong cùng tấm ảnh. Dart thuần, chạy trong isolate.
///
/// [rgba] là ảnh w x h, được sửa tại chỗ. [kind] là bản đồ kw x kh cùng tỉ lệ khung: nền giữ lại,
/// chỗ cần lấp, hoặc người còn giữ trong ảnh (không đụng tới, cũng không lấy làm mẫu).
Uint8List fillHoles(Uint8List rgba, int w, int h, Uint8List kind, int kw, int kh, {int work = 520}) {
  // Các vùng rời nhau thì lấp riêng để mỗi vùng được dùng độ phân giải cao nhất.
  for (final box in _holeBoxes(kind, kw, kh)) {
    _fillOne(rgba, w, h, kind, kw, kh, box, work);
  }
  return rgba;
}

typedef _Box = ({int l, int t, int r, int b});

List<_Box> _holeBoxes(Uint8List kind, int w, int h) {
  final seen = Uint8List(w * h), stack = <int>[];
  final boxes = <_Box>[];
  for (var i = 0; i < kind.length; i++) {
    if (kind[i] != kHole || seen[i] == 1) continue;
    var l = w, t = h, r = 0, b = 0;
    seen[i] = 1;
    stack.add(i);
    while (stack.isNotEmpty) {
      final p = stack.removeLast(), x = p % w, y = p ~/ w;
      l = math.min(l, x);
      r = math.max(r, x + 1);
      t = math.min(t, y);
      b = math.max(b, y + 1);
      for (final (q, ok) in [(p - 1, x > 0), (p + 1, x < w - 1), (p - w, y > 0), (p + w, y < h - 1)]) {
        if (ok && kind[q] == kHole && seen[q] == 0) {
          seen[q] = 1;
          stack.add(q);
        }
      }
    }
    boxes.add((l: l, t: t, r: r, b: b));
  }
  // Gộp các khung chạm nhau.
  for (var again = true; again;) {
    again = false;
    for (var i = 0; i < boxes.length && !again; i++) {
      for (var j = i + 1; j < boxes.length; j++) {
        final a = boxes[i], c = boxes[j];
        if (a.l < c.r + 8 && c.l < a.r + 8 && a.t < c.b + 8 && c.t < a.b + 8) {
          boxes[i] = (l: math.min(a.l, c.l), t: math.min(a.t, c.t), r: math.max(a.r, c.r), b: math.max(a.b, c.b));
          boxes.removeAt(j);
          again = true;
          break;
        }
      }
    }
  }
  return boxes;
}

void _fillOne(Uint8List rgba, int w, int h, Uint8List kind, int kw, int kh, _Box box, int work) {
  // Lấy thêm vùng quanh lỗ làm mẫu; ít mẫu quá thì nới ra.
  late int l, t, r, b;
  for (var grow = 0.9; ; grow *= 2) {
    final m = (math.max(box.r - box.l, box.b - box.t) * grow + math.max(kw, kh) * .04).round();
    l = math.max(0, box.l - m);
    t = math.max(0, box.t - m);
    r = math.min(kw, box.r + m);
    b = math.min(kh, box.b + m);
    var hole = 0, keep = 0;
    for (var y = t; y < b; y++) {
      for (var x = l; x < r; x++) {
        final k = kind[y * kw + x];
        if (k == kHole) hole++;
        if (k == kKeep) keep++;
      }
    }
    if (keep > hole * 1.5 || (l == 0 && t == 0 && r == kw && b == kh)) break;
  }
  final fl = l * w / kw, ft = t * h / kh, fw = (r - l) * w / kw, fh = (b - t) * h / kh;
  final s = math.min(1.0, work / math.max(fw, fh));
  final cw = math.max(8, (fw * s).round()), ch = math.max(8, (fh * s).round());
  final level = _Level(cw, ch);
  // Thu nhỏ bằng trung bình ô.
  final sx = fw / cw, sy = fh / ch;
  for (var y = 0; y < ch; y++) {
    for (var x = 0; x < cw; x++) {
      final x0 = (fl + x * sx).floor(), x1 = math.max(x0 + 1, (fl + (x + 1) * sx).floor());
      final y0 = (ft + y * sy).floor(), y1 = math.max(y0 + 1, (ft + (y + 1) * sy).floor());
      var a = 0, g = 0, c = 0, n = 0;
      final step = math.max(1, (x1 - x0) ~/ 4);
      for (var v = y0; v < y1 && v < h; v += step) {
        for (var u = x0; u < x1 && u < w; u += step) {
          final i = (v * w + u) * 4;
          a += rgba[i];
          g += rgba[i + 1];
          c += rgba[i + 2];
          n++;
        }
      }
      final p = (y * cw + x) * 3;
      if (n > 0) {
        level.rgb[p] = a ~/ n;
        level.rgb[p + 1] = g ~/ n;
        level.rgb[p + 2] = c ~/ n;
      }
      final kx = math.min(kw - 1, (l + (x + .5) * (r - l) / cw).floor());
      final ky = math.min(kh - 1, (t + (y + .5) * (b - t) / ch).floor());
      level.kind[y * cw + x] = kind[ky * kw + kx];
    }
  }
  final field = _solve(level);

  // Độ lệch màu giữa bản đã hòa và bản chép thẳng, làm mượt để giấu đường nối.
  final diff = Float32List(cw * ch * 3), weight = Float32List(cw * ch);
  for (var i = 0; i < cw * ch; i++) {
    if (level.kind[i] != kHole || field[i] < 0) continue;
    weight[i] = 1;
    for (var c = 0; c < 3; c++) {
      diff[i * 3 + c] = (level.rgb[i * 3 + c] - level.rgb[field[i] * 3 + c]).toDouble();
    }
  }
  _smoothInside(diff, weight, cw, ch, 3);

  // Ghép ở độ phân giải gốc.
  final x0 = math.max(0, (box.l * w / kw).floor() - 1), x1 = math.min(w, (box.r * w / kw).ceil() + 1);
  final y0 = math.max(0, (box.t * h / kh).floor() - 1), y1 = math.min(h, (box.b * h / kh).ceil() + 1);
  final source = Uint8List.fromList(rgba.sublist(y0 * w * 4, y1 * w * 4)); // chỉ để hòa mép
  final done = Uint8List((x1 - x0) * (y1 - y0) * 4);
  for (var y = y0; y < y1; y++) {
    final qy = (y + .5 - ft) / sy - .5, iy = qy.floor(), dy = qy - iy;
    for (var x = x0; x < x1; x++) {
      final qx = (x + .5 - fl) / sx - .5, ix = qx.floor(), dx = qx - ix;
      var cr = 0.0, cg = 0.0, cb = 0.0, sum = 0.0;
      for (var j = 0; j < 2; j++) {
        for (var k = 0; k < 2; k++) {
          final px = ix + k, py = iy + j;
          if (px < 0 || py < 0 || px >= cw || py >= ch) continue;
          final p = py * cw + px;
          if (level.kind[p] != kHole || field[p] < 0) continue;
          final wt = (k == 0 ? 1 - dx : dx) * (j == 0 ? 1 - dy : dy);
          if (wt <= 0) continue;
          final fx = field[p] % cw, fy = field[p] ~/ cw;
          final u = (x + (fx - px) * sx).round().clamp(0, w - 1), v = (y + (fy - py) * sy).round().clamp(0, h - 1);
          final i = (v * w + u) * 4;
          cr += wt * (rgba[i] + diff[p * 3]);
          cg += wt * (rgba[i + 1] + diff[p * 3 + 1]);
          cb += wt * (rgba[i + 2] + diff[p * 3 + 2]);
          sum += wt;
        }
      }
      if (sum < .02) continue;
      final o = ((y - y0) * (x1 - x0) + x - x0) * 4;
      done[o] = (cr / sum).round().clamp(0, 255);
      done[o + 1] = (cg / sum).round().clamp(0, 255);
      done[o + 2] = (cb / sum).round().clamp(0, 255);
      done[o + 3] = (math.min(1.0, sum) * 255).round();
    }
  }
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final o = ((y - y0) * (x1 - x0) + x - x0) * 4, a = done[o + 3];
      if (a == 0) continue;
      final i = (y * w + x) * 4, q = ((y - y0) * w + x) * 4;
      for (var c = 0; c < 3; c++) {
        rgba[i + c] = (done[o + c] * a + source[q + c] * (255 - a)) ~/ 255;
      }
      rgba[i + 3] = 255;
    }
  }
}

void _smoothInside(Float32List v, Float32List weight, int w, int h, int radius) {
  for (final horizontal in const [true, false, true, false]) {
    final n = horizontal ? w : h, lines = horizontal ? h : w, step = horizontal ? 1 : w;
    final out = Float32List(n * 3);
    for (var line = 0; line < lines; line++) {
      final base = horizontal ? line * w : line;
      for (var i = 0; i < n; i++) {
        var a = 0.0, b = 0.0, c = 0.0, s = 0.0;
        for (var d = math.max(0, i - radius); d <= math.min(n - 1, i + radius); d++) {
          final p = base + d * step;
          if (weight[p] == 0) continue;
          a += v[p * 3];
          b += v[p * 3 + 1];
          c += v[p * 3 + 2];
          s++;
        }
        if (s > 0) {
          out[i * 3] = a / s;
          out[i * 3 + 1] = b / s;
          out[i * 3 + 2] = c / s;
        }
      }
      for (var i = 0; i < n; i++) {
        final p = base + i * step;
        if (weight[p] == 0) continue;
        v[p * 3] = out[i * 3];
        v[p * 3 + 1] = out[i * 3 + 1];
        v[p * 3 + 2] = out[i * 3 + 2];
      }
    }
  }
}

class _Level {
  _Level(this.w, this.h) : rgb = Uint8List(w * h * 3), kind = Uint8List(w * h);
  final int w, h;
  final Uint8List rgb, kind;

  _Level half() {
    final o = _Level((w + 1) >> 1, (h + 1) >> 1);
    for (var y = 0; y < o.h; y++) {
      for (var x = 0; x < o.w; x++) {
        final sum = [0, 0, 0], all = [0, 0, 0];
        var n = 0, m = 0, k = kKeep;
        for (var j = 0; j < 2; j++) {
          for (var i = 0; i < 2; i++) {
            final u = x * 2 + i, v = y * 2 + j;
            if (u >= w || v >= h) continue;
            final p = v * w + u;
            if (kind[p] == kHole) {
              k = kHole;
            } else if (kind[p] == kSubject && k == kKeep) {
              k = kSubject;
            }
            for (var c = 0; c < 3; c++) {
              all[c] += rgb[p * 3 + c];
              if (kind[p] == kKeep) sum[c] += rgb[p * 3 + c];
            }
            m++;
            if (kind[p] == kKeep) n++;
          }
        }
        final q = y * o.w + x;
        o.kind[q] = k;
        for (var c = 0; c < 3; c++) {
          o.rgb[q * 3 + c] = n > 0 ? sum[c] ~/ n : all[c] ~/ m;
        }
      }
    }
    return o;
  }
}

const _r = 3; // miếng 7x7

/// Trả về, với mỗi điểm, chỉ số điểm mẫu tương ứng (-1 nếu không có). [level].rgb được lấp sẵn.
Int32List _solve(_Level level) {
  final levels = [level];
  while (math.min(levels.last.w, levels.last.h) > 44 && levels.length < 6) {
    final next = levels.last.half();
    // Nhỏ quá thì chỉ còn khoảng trống lớn (như trời) đủ chỗ làm mẫu, và nó sẽ tràn khắp nơi.
    if (!_Matcher(next, math.Random(1)).coversRows()) break;
    levels.add(next);
  }
  final rnd = math.Random(7);
  Int32List? field;
  for (var i = levels.length - 1; i >= 0; i--) {
    final l = levels[i];
    final s = _Matcher(l, rnd);
    if (s.sources.isEmpty) {
      // Ảnh quá nhỏ hoặc gần như toàn lỗ: chỉ loang màu.
      if (field == null) s.diffuse();
      continue;
    }
    if (field == null) {
      s.peel();
      s.start();
    } else {
      s.startFrom(field, levels[i + 1].w, levels[i + 1].h);
      s.vote();
    }
    final rounds = i == levels.length - 1 ? 10 : i > 1 ? 5 : i == 1 ? 3 : 2;
    for (var k = 0; k < rounds; k++) {
      s.search(i == 0 ? 2 : 3);
      s.vote();
    }
    field = s.field;
  }
  return field ?? (Int32List(level.w * level.h)..fillRange(0, level.w * level.h, -1));
}

class _Matcher {
  _Matcher(this.l, this.rnd) : w = l.w, h = l.h, field = Int32List(l.w * l.h), dist = Int32List(l.w * l.h) {
    // Bảng cộng dồn để biết nhanh miếng nào nằm trọn trong nền.
    final sum = Int32List((w + 1) * (h + 1)), hole = Int32List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y + 1) * (w + 1) + x + 1, k = l.kind[y * w + x];
        sum[i] = sum[i - 1] + sum[i - w - 1] - sum[i - w - 2] + (k == kKeep ? 0 : 1);
        hole[i] = hole[i - 1] + hole[i - w - 1] - hole[i - w - 2] + (k == kHole ? 1 : 0);
      }
    }
    int box(Int32List s, int x0, int y0, int x1, int y1) =>
        s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0];
    valid = Uint8List(w * h);
    final src = <int>[], tgt = <int>[];
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = y * w + x;
        if (x >= _r && y >= _r && x < w - _r && y < h - _r && box(sum, x - _r, y - _r, x + _r + 1, y + _r + 1) == 0) {
          valid[p] = 1;
          src.add(p);
        }
        if (box(hole, math.max(0, x - _r), math.max(0, y - _r), math.min(w, x + _r + 1), math.min(h, y + _r + 1)) > 0) tgt.add(p);
      }
    }
    sources = Int32List.fromList(src);
    targets = Int32List.fromList(tgt);
    field.fillRange(0, field.length, -1);
    count = Uint8List(w * h);
    for (final p in tgt) {
      final x = p % w, y = p ~/ w;
      var n = 0;
      for (var j = math.max(0, y - _r); j <= math.min(h - 1, y + _r); j++) {
        for (var i = math.max(0, x - _r); i <= math.min(w - 1, x + _r); i++) {
          if (l.kind[j * w + i] != kSubject) n++;
        }
      }
      count[p] = n;
    }
    _depth();
  }

  final _Level l;
  final math.Random rnd;
  final int w, h;
  final Int32List field, dist;
  late final Uint8List valid;
  late final Int32List sources, targets;
  late final Uint8List depth;

  /// Số điểm so được trong miếng quanh mỗi điểm (bỏ phần nằm trên người và ngoài ảnh).
  late final Uint8List count;

  /// Khoảng cách tới nền thật: càng sâu trong lỗ thì tiếng nói càng nhỏ.
  void _depth() {
    depth = Uint8List(w * h);
    var ring = <int>[];
    for (var i = 0; i < w * h; i++) {
      depth[i] = l.kind[i] == kKeep ? 0 : 255;
      if (l.kind[i] == kKeep) ring.add(i);
    }
    for (var d = 1; d < 255 && ring.isNotEmpty; d++) {
      final next = <int>[];
      for (final p in ring) {
        final x = p % w;
        for (final (q, ok) in [(p - 1, x > 0), (p + 1, x < w - 1), (p - w, p >= w), (p + w, p < w * (h - 1))]) {
          if (ok && depth[q] == 255) {
            depth[q] = d;
            next.add(q);
          }
        }
      }
      ring = next;
    }
  }

  /// Hầu hết các hàng của lỗ có mẫu ở gần cùng độ cao.
  bool coversRows() {
    final has = List.filled(h, 0), need = List.filled(h, 0);
    for (final q in sources) {
      has[q ~/ w]++;
    }
    for (final p in targets) {
      if (l.kind[p] == kHole) need[p ~/ w]++;
    }
    final reach = math.max(1, h ~/ 16);
    var all = 0, bad = 0;
    for (var y = 0; y < h; y++) {
      if (need[y] == 0) continue;
      var n = 0;
      for (var j = math.max(0, y - reach); j <= math.min(h - 1, y + reach); j++) {
        n += has[j];
      }
      all++;
      if (n < 6) bad++;
    }
    return bad * 10 <= all;
  }

  void diffuse() {
    final order = [for (var i = 0; i < w * h; i++) if (l.kind[i] == kHole) i]..sort((a, b) => depth[a] - depth[b]);
    final known = Uint8List(w * h);
    for (var i = 0; i < w * h; i++) {
      if (l.kind[i] == kKeep) known[i] = 1;
    }
    for (final p in order) {
      final x = p % w, y = p ~/ w;
      var a = 0, b = 0, c = 0, n = 0;
      for (var j = math.max(0, y - 2); j <= math.min(h - 1, y + 2); j++) {
        for (var i = math.max(0, x - 2); i <= math.min(w - 1, x + 2); i++) {
          final q = j * w + i;
          if (known[q] == 0) continue;
          a += l.rgb[q * 3];
          b += l.rgb[q * 3 + 1];
          c += l.rgb[q * 3 + 2];
          n++;
        }
      }
      if (n > 0) {
        l.rgb[p * 3] = a ~/ n;
        l.rgb[p * 3 + 1] = b ~/ n;
        l.rgb[p * 3 + 2] = c ~/ n;
        known[p] = 1;
      }
    }
  }

  /// Lấp từ mép vào trong; mỗi điểm dò mọi mẫu, chỉ so với những gì đã biết chắc.
  void peel() {
    final order = [for (final p in targets) if (l.kind[p] == kHole) p]..sort((a, b) => depth[a] - depth[b]);
    final known = Uint8List(w * h);
    for (var i = 0; i < w * h; i++) {
      if (l.kind[i] == kKeep) known[i] = 1;
    }
    final skip = math.max(1, sources.length * order.length ~/ 300000), rgb = l.rgb;
    for (final p in order) {
      final x = p % w, y = p ~/ w;
      final near = <(int, int, int)>[
        for (var j = -_r; j <= _r; j++)
          for (var i = -_r; i <= _r; i++)
            if (x + i >= 0 && y + j >= 0 && x + i < w && y + j < h && known[p + j * w + i] == 1)
              (p + j * w + i, j * w + i, l.kind[p + j * w + i] == kKeep ? 2 : 1),
      ];
      var best = -1, cost = _max;
      for (var n = rnd.nextInt(skip); n < sources.length; n += skip) {
        final q = sources[n];
        final gx = (q % w - x) * 100 ~/ w, gy = (q ~/ w - y) * 100 ~/ h;
        var c = gx * gx * 2 + gy * gy * 45;
        for (final (a, o, k) in near) {
          final d0 = rgb[a * 3] - rgb[(q + o) * 3], d1 = rgb[a * 3 + 1] - rgb[(q + o) * 3 + 1];
          final d2 = rgb[a * 3 + 2] - rgb[(q + o) * 3 + 2];
          c += (d0 * d0 + d1 * d1 + d2 * d2) * k;
          if (c >= cost) break;
        }
        if (c < cost) {
          cost = c;
          best = q;
        }
      }
      if (best < 0) continue;
      field[p] = best;
      for (var c = 0; c < 3; c++) {
        rgb[p * 3 + c] = rgb[best * 3 + c];
      }
      known[p] = 1;
    }
  }

  void start() {
    for (final p in targets) {
      if (field[p] < 0) field[p] = _near(p);
    }
  }

  void startFrom(Int32List coarse, int cw, int ch) {
    for (final p in targets) {
      final x = p % w, y = p ~/ w;
      final c = coarse[math.min(ch - 1, y >> 1) * cw + math.min(cw - 1, x >> 1)];
      if (c >= 0) {
        final sx = (c % cw) * 2 + (x & 1), sy = (c ~/ cw) * 2 + (y & 1);
        if (sx < w && sy < h && valid[sy * w + sx] == 1) {
          field[p] = sy * w + sx;
          continue;
        }
      }
      field[p] = _near(p);
    }
  }

  /// Mẫu ngẫu nhiên, ưu tiên cùng độ cao.
  int _near(int p) {
    var best = sources[rnd.nextInt(sources.length)];
    for (var i = 0; i < 6; i++) {
      final q = sources[rnd.nextInt(sources.length)];
      if ((q ~/ w - p ~/ w).abs() < (best ~/ w - p ~/ w).abs()) best = q;
    }
    return best;
  }

  static const _max = 1 << 30;

  int _cost(int p, int q, int limit) {
    final x = p % w, y = p ~/ w, rgb = l.rgb, kind = l.kind;
    // Hơi thiên về mẫu gần và cùng độ cao, vì trời, đường, tường thường đổi dần theo chiều dọc.
    final gx = (q % w - x) * 100 ~/ w, gy = (q ~/ w - y) * 100 ~/ h;
    var s = gx * gx * 2 + gy * gy * 45;
    for (var j = -_r; j <= _r; j++) {
      final ty = y + j;
      if (ty < 0 || ty >= h) continue;
      for (var i = -_r; i <= _r; i++) {
        final tx = x + i;
        if (tx < 0 || tx >= w) continue;
        final a = ty * w + tx, k = kind[a];
        if (k == kSubject) continue;
        final u = a * 3, v = (q + j * w + i) * 3;
        final d0 = rgb[u] - rgb[v], d1 = rgb[u + 1] - rgb[v + 1], d2 = rgb[u + 2] - rgb[v + 2];
        final d = d0 * d0 + d1 * d1 + d2 * d2;
        s += k == kKeep ? d * 2 : d;
      }
      if (s >= limit) return _max;
    }
    return s;
  }

  void search(int rounds) {
    for (final p in targets) {
      dist[p] = _cost(p, field[p], _max);
    }
    for (var round = 0; round < rounds; round++) {
      final back = round.isOdd, step = back ? 1 : -1;
      for (var n = 0; n < targets.length; n++) {
        final p = targets[back ? targets.length - 1 - n : n], x = p % w;
        var best = field[p], cost = dist[p];
        void attempt(int q) {
          if (q < 0 || q >= w * h || valid[q] == 0 || q == best) return;
          final c = _cost(p, q, cost);
          if (c < cost) {
            cost = c;
            best = q;
          }
        }

        final nx = x + step, ny = p + step * w;
        if (nx >= 0 && nx < w && field[p + step] >= 0) attempt(field[p + step] - step);
        if (ny >= 0 && ny < w * h && field[ny] >= 0) attempt(field[ny] - step * w);
        for (var rad = math.max(w, h); rad >= 1; rad >>= 1) {
          final cx = best % w, cy = best ~/ w;
          final qx = cx + rnd.nextInt(rad * 2 + 1) - rad, qy = cy + rnd.nextInt(rad * 2 + 1) - rad;
          if (qx >= 0 && qy >= 0 && qx < w && qy < h) attempt(qy * w + qx);
        }
        field[p] = best;
        dist[p] = cost;
      }
    }
  }

  /// Mỗi điểm trong lỗ lấy trung bình của mọi miếng phủ lên nó, miếng khớp hơn thì nặng hơn.
  void vote() {
    final sum = Float32List(w * h * 3), weight = Float32List(w * h);
    final sorted = [for (final p in targets) dist[p] ~/ count[p]]..sort();
    final mid = math.max(8.0, sorted.isEmpty ? 0 : sorted[sorted.length * 3 ~/ 5].toDouble());
    for (final p in targets) {
      final x = p % w, y = p ~/ w, q = field[p];
      final wt = math.exp(-dist[p] / count[p] / mid * 1.5) * count[p] / 49 * math.pow(1.25, -math.min(40, depth[p].toInt())) + 1e-9;
      for (var j = -_r; j <= _r; j++) {
        final ty = y + j;
        if (ty < 0 || ty >= h) continue;
        for (var i = -_r; i <= _r; i++) {
          final tx = x + i;
          if (tx < 0 || tx >= w) continue;
          final a = ty * w + tx;
          if (l.kind[a] != kHole) continue;
          final v = (q + j * w + i) * 3;
          sum[a * 3] += wt * l.rgb[v];
          sum[a * 3 + 1] += wt * l.rgb[v + 1];
          sum[a * 3 + 2] += wt * l.rgb[v + 2];
          weight[a] += wt;
        }
      }
    }
    for (var i = 0; i < w * h; i++) {
      if (l.kind[i] != kHole || weight[i] <= 0) continue;
      for (var c = 0; c < 3; c++) {
        l.rgb[i * 3 + c] = (sum[i * 3 + c] / weight[i]).round().clamp(0, 255);
      }
    }
  }
}
