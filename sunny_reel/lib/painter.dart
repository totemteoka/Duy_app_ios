import 'dart:math';
import 'dart:typed_data';

/// Biến ảnh thành tranh cùng kiểu với app: mảng màu phẳng, viền mực đậm, nắng ấm.
/// Tính toán thuần trên máy, không AI, không mạng. [px] là RGBA, sửa tại chỗ. Chạy trong isolate.
void paintPicture(Uint8List px, int w, int h) {
  // Mọi bán kính đi theo cỡ ảnh, để ảnh to nhỏ ra cùng một nét.
  final k = max(w, h) / 1440;
  _flatten(px, w, h, max(2, (6 * k).round()));
  _flatten(px, w, h, max(2, (4 * k).round()));
  final ink = _ink(px, w, h, k);
  _sunColors(px);
  for (var i = 0, j = 0; i < ink.length; i++, j += 4) {
    final a = ink[i];
    if (a <= 0) continue;
    px[j] = (px[j] + (0x2B - px[j]) * a).round();
    px[j + 1] = (px[j + 1] + (0x1D - px[j + 1]) * a).round();
    px[j + 2] = (px[j + 2] + (0x26 - px[j + 2]) * a).round();
  }
}

/// Lọc Kuwahara: mỗi điểm lấy màu trung bình của góc lân cận đều màu nhất, nên mảng thành phẳng mà cạnh vẫn sắc.
/// Dùng bảng tổng dồn, thời gian không phụ thuộc bán kính. Số tràn 32 bit không sao vì chỉ lấy hiệu.
void _flatten(Uint8List px, int w, int h, int r) {
  final s = w + 1, n = s * (h + 1);
  final sr = Uint32List(n), sg = Uint32List(n), sb = Uint32List(n), sq = Uint32List(n);
  for (var y = 0; y < h; y++) {
    var a = 0, b = 0, c = 0, q = 0;
    for (var x = 0; x < w; x++) {
      final j = (y * w + x) * 4, i = (y + 1) * s + x + 1;
      final pr = px[j], pg = px[j + 1], pb = px[j + 2];
      a += pr;
      b += pg;
      c += pb;
      q += pr * pr + pg * pg + pb * pb;
      sr[i] = sr[i - s] + a;
      sg[i] = sg[i - s] + b;
      sb[i] = sb[i - s] + c;
      sq[i] = sq[i - s] + q;
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var tr = 0.0, tg = 0.0, tb = 0.0, tw = 0.0;
      for (var c = 0; c < 4; c++) {
        final x0 = c & 1 == 0 ? max(0, x - r) : x, x1 = c & 1 == 0 ? x + 1 : min(w, x + r + 1);
        final y0 = c < 2 ? max(0, y - r) : y, y1 = c < 2 ? y + 1 : min(h, y + r + 1);
        final i00 = y0 * s + x0, i01 = y0 * s + x1, i10 = y1 * s + x0, i11 = y1 * s + x1;
        final m = 1 / ((x1 - x0) * (y1 - y0));
        final ar = ((sr[i11] - sr[i01] - sr[i10] + sr[i00]) & 0xFFFFFFFF) * m;
        final ag = ((sg[i11] - sg[i01] - sg[i10] + sg[i00]) & 0xFFFFFFFF) * m;
        final ab = ((sb[i11] - sb[i01] - sb[i10] + sb[i00]) & 0xFFFFFFFF) * m;
        final aq = ((sq[i11] - sq[i01] - sq[i10] + sq[i00]) & 0xFFFFFFFF) * m;
        final v = max(0.0, aq - ar * ar - ag * ag - ab * ab) + 4;
        // Trộn theo độ đều màu thay vì chọn hẳn một góc, để không lộ ô vuông.
        final g = 1 / (v * v * v * v);
        tr += ar * g;
        tg += ag * g;
        tb += ab * g;
        tw += g;
      }
      final j = (y * w + x) * 4;
      px[j] = (tr / tw).round();
      px[j + 1] = (tg / tw).round();
      px[j + 2] = (tb / tw).round();
    }
  }
}

/// Nét mực ở phía tối của các cạnh, đậm nhạt theo độ tương phản.
Float32List _ink(Uint8List px, int w, int h, double k) {
  final lum = Float32List(w * h);
  for (var i = 0, j = 0; i < lum.length; i++, j += 4) {
    lum[i] = px[j] * .3 + px[j + 1] * .55 + px[j + 2] * .15;
  }
  final near = _blur(lum, w, h, max(1, (1 * k).round())), far = _blur(near, w, h, max(2, (3 * k).round()));
  for (var i = 0; i < lum.length; i++) {
    // Vùng tối cần ít chênh hơn mới thấy cạnh.
    final d = (far[i] - near[i]) / (10 + far[i] * .1);
    final t = ((d - .16) / .34).clamp(0.0, 1.0);
    near[i] = t * t * (3 - 2 * t) * .92;
  }
  return near;
}

/// Làm mờ hộp hai lượt, gần giống Gauss.
Float32List _blur(Float32List src, int w, int h, int r) {
  var a = Float32List.fromList(src), b = Float32List(src.length);
  void run(int lines, int len, int line, int step) {
    for (var l = 0; l < lines; l++) {
      final o = l * line;
      var sum = 0.0;
      for (var i = -r; i <= r; i++) {
        sum += a[o + i.clamp(0, len - 1) * step];
      }
      for (var i = 0; i < len; i++) {
        b[o + i * step] = sum / (2 * r + 1);
        sum += a[o + min(len - 1, i + r + 1) * step] - a[o + max(0, i - r) * step];
      }
    }
    final t = a;
    a = b;
    b = t;
  }

  for (var pass = 0; pass < 2; pass++) {
    run(h, w, w, 1);
    run(w, h, 1, w);
  }
  return a;
}

/// Gom sáng tối thành ít nấc, màu tươi hơn, chỗ sáng ngả nắng, chỗ tối ngả tím.
void _sunColors(Uint8List px) {
  // Kéo giãn sáng tối theo ảnh, bỏ 1% hai đầu.
  final hist = Int32List(256);
  int lumOf(int j) => (px[j] * 77 + px[j + 1] * 150 + px[j + 2] * 29) >> 8;
  for (var j = 0; j < px.length; j += 4) {
    hist[lumOf(j)]++;
  }
  final cut = px.length ~/ 400;
  var lo = 0, hi = 255;
  for (var n = hist[0]; n < cut && lo < 24; n += hist[++lo]) {}
  for (var n = hist[255]; n < cut && hi > 191; n += hist[--hi]) {}

  const steps = 7;
  final tone = Float32List(256);
  for (var v = 0; v < 256; v++) {
    var t = ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    t = pow(t, .78).toDouble();
    final f = t * steps, base = f.floorToDouble();
    // Bậc thang có vai mềm.
    final e = ((f - base - .5) * 3.2 + .5).clamp(0.0, 1.0);
    tone[v] = .03 + .93 * (.35 * t + .65 * (base + e) / steps);
  }
  for (var j = 0; j < px.length; j += 4) {
    final l = lumOf(j), t = tone[l], m = t * 255 / max(8, l);
    // Màu nhạt được nâng nhiều, màu vốn đã rực thì để yên.
    final top = max(px[j], max(px[j + 1], px[j + 2])), low = min(px[j], min(px[j + 1], px[j + 2]));
    final vivid = 1.42 - .47 * (top - low) / max(40, top);
    double c(int v, double warm, double cool) {
      final x = v * min(m, 1.7), g = min(t * 255, l * 1.7);
      return g + (x - g) * vivid + warm * t * t + cool * (1 - t) * (1 - t);
    }

    final r = c(px[j], 20, 12), g = c(px[j + 1], 9, -2), b = c(px[j + 2], -22, 20);
    px[j] = r.clamp(0, 255).round();
    px[j + 1] = g.clamp(0, 255).round();
    px[j + 2] = b.clamp(0, 255).round();
  }
}
