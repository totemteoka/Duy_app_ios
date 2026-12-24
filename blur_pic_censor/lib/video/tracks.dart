import 'dart:math' as math;
import 'dart:ui';

import '../services/vision.dart' show isPlate;

enum TrackKind { face, plate, text }

/// Các khuôn mặt (hoặc dòng chữ) thấy được tại một thời điểm, tọa độ 0..1 theo khung hình.
class FaceSample {
  const FaceSample(this.t, this.faces, [this.texts = const []]);
  final int t; // ms
  final List<Rect> faces;

  /// Nội dung từng dòng chữ, cùng thứ tự với [faces]; trống khi tìm mặt.
  final List<String> texts;
}

/// Đường đi của một vùng che trong video, gồm các mốc (thời điểm, khung) nối bằng đường thẳng.
class CoverTrack {
  CoverTrack({required this.keys, this.oval = true, this.manual = false, this.kind = TrackKind.face});
  final List<(int, Rect)> keys;
  final bool oval;
  final TrackKind kind;

  /// Vùng người dùng tự đặt: có mặt suốt video, đứng yên trước mốc đầu và sau mốc cuối.
  final bool manual;
  bool hidden = true;

  int get start => keys.first.$1;
  int get end => keys.last.$1;

  bool visibleIn(int from, int to) => manual || (start < to && end > from);

  /// Khung tại [t], null nếu lúc đó không có trên hình.
  Rect? at(int t) {
    if (t <= start) return t == start || manual ? keys.first.$2 : null;
    if (t >= end) return t == end || manual ? keys.last.$2 : null;
    var lo = 0, hi = keys.length - 1;
    while (hi - lo > 1) {
      final m = (lo + hi) ~/ 2;
      keys[m].$1 <= t ? lo = m : hi = m;
    }
    final (a, ra) = keys[lo];
    final (b, rb) = keys[hi];
    return Rect.lerp(ra, rb, (t - a) / (b - a));
  }

  /// Đặt khung tại [t]. Sửa gần một mốc có sẵn thì thay mốc đó.
  void put(int t, Rect r) {
    keys.removeWhere((k) => (k.$1 - t).abs() < 120);
    keys.add((t, r));
    keys.sort((a, b) => a.$1.compareTo(b.$1));
  }

  /// Dạng gửi sang phần native: [ms, x, y, w, h, ...].
  /// [from] là chỗ cắt đầu video, vì file xuất ra đếm lại từ 0.
  Map<String, Object> toNative(int duration, {int from = 0, bool solid = false}) {
    final k = [
      if (manual && start > 0) (0, keys.first.$2),
      ...keys,
      if (manual && end < duration) (duration + 1000, keys.last.$2),
    ];
    return {
      'oval': oval,
      'solid': solid,
      'keys': [for (final (t, r) in k) ...[(t - from).toDouble(), r.left, r.top, r.width, r.height]],
    };
  }
}

/// Bỏ khung trùng: máy đôi khi trả hai khung chồng nhau cho cùng một mặt. Giữ khung to hơn.
List<int> distinctFaces(List<Rect> r) {
  final order = [for (var i = 0; i < r.length; i++) i]
    ..sort((a, b) => (r[b].width * r[b].height).compareTo(r[a].width * r[a].height));
  final keep = <int>[];
  for (final i in order) {
    final area = r[i].width * r[i].height;
    final dup = keep.any((k) {
      final o = r[k].intersect(r[i]);
      return o.width > 0 && o.height > 0 && o.width * o.height > area * 0.55;
    });
    if (!dup) keep.add(i);
  }
  return keep..sort();
}

/// Nối các mặt ở những khung hình liên tiếp thành từng người.
///
/// Mất dấu dưới [maxGap] ms (quay đi, bị che) thì vẫn coi là một người và che luôn khoảng giữa.
List<CoverTrack> buildTracks(List<FaceSample> samples, int step, {int maxGap = 1500}) =>
    [for (final (k, _) in _follow(samples, maxGap)) _toTrack(k, step, padFace)];

/// Như [buildTracks] nhưng cho chữ. Máy đọc sai vài khung là bình thường, nên chỉ cần một phần năm
/// số lần đọc ra dạng biển số thì cả đường đi được coi là biển số.
List<CoverTrack> buildTextTracks(List<FaceSample> samples, int step, {int maxGap = 1500}) => [
      for (final (k, texts) in _follow(samples, maxGap))
        _toTrack(k, step, padText, oval: false,
            kind: texts.where(isPlate).length * 5 >= texts.length ? TrackKind.plate : TrackKind.text),
    ];

List<(List<(int, Rect)>, List<String>)> _follow(List<FaceSample> samples, int maxGap) {
  final words = Map<List<(int, Rect)>, List<String>>.identity();
  final open = <List<(int, Rect)>>[];
  final all = <List<(int, Rect)>>[];
  for (final raw in samples) {
    final keep = distinctFaces(raw.faces);
    final s = FaceSample(raw.t, [for (final i in keep) raw.faces[i]],
        raw.texts.isEmpty ? const [] : [for (final i in keep) raw.texts[i]]);
    String word(int i) => s.texts.isEmpty ? '' : s.texts[i];
    open.removeWhere((k) => s.t - k.last.$1 > maxGap);
    // Ghép cặp gần nhau nhất trước, để hai người đứng sát không bị tráo.
    final pairs = <(double, List<(int, Rect)>, int)>[];
    for (final k in open) {
      for (final (i, f) in s.faces.indexed) {
        // Hai dòng chữ nằm sát nhau: ưu tiên dòng có cùng nội dung.
        final c = _cost(k, s.t, f) + (words[k]!.last == word(i) ? 0 : 0.2);
        if (c < 1) pairs.add((c, k, i));
      }
    }
    pairs.sort((a, b) => a.$1.compareTo(b.$1));
    final usedTrack = <List<(int, Rect)>>{}, usedFace = <int>{};
    for (final (_, k, i) in pairs) {
      if (usedTrack.contains(k) || usedFace.contains(i)) continue;
      usedTrack.add(k);
      usedFace.add(i);
      k.add((s.t, s.faces[i]));
      words[k]!.add(word(i));
    }
    for (final (i, f) in s.faces.indexed) {
      if (usedFace.contains(i)) continue;
      final k = [(s.t, f)];
      open.add(k);
      all.add(k);
      words[k] = [word(i)];
    }
  }
  return [for (final k in all) (k, words[k]!)];
}

CoverTrack _toTrack(List<(int, Rect)> k, int step, Rect Function(Rect) pad,
        {bool oval = true, TrackKind kind = TrackKind.face}) =>
    CoverTrack(oval: oval, kind: kind, keys: [
      // Có thể đã hiện từ ngay sau lần kiểm tra trước, và còn hiện tới sát lần sau.
      (math.max(0, k.first.$1 - step), pad(k.first.$2)),
      if (k.first.$1 > 0) (k.first.$1, pad(k.first.$2)),
      for (final (t, r) in k.skip(1)) (t, pad(r)),
      (k.last.$1 + step, pad(k.last.$2)),
    ]);

/// 0 = trùng khớp, từ 1 trở lên = không phải cùng một mặt.
double _cost(List<(int, Rect)> k, int t, Rect f) {
  final (lt, last) = k.last;
  var guess = last;
  if (k.length > 1) {
    // Đoán vị trí theo đà di chuyển, nhưng không quá xa khi đã mất dấu lâu.
    final (pt, prev) = k[k.length - 2];
    if (lt > pt) guess = last.shift((last.center - prev.center) * math.min(2, (t - lt) / (lt - pt)));
  }
  final size = math.max(last.longestSide, f.longestSide);
  final ratio = math.max(last.width, f.width) / math.max(1e-6, math.min(last.width, f.width));
  if (ratio > 2.2) return 9;
  final d = math.min((guess.center - f.center).distance, (last.center - f.center).distance);
  return d / (size * 1.2) + (ratio - 1) * 0.2;
}

/// Nới khung chữ đủ để che trọn nét và viền biển số.
Rect padText(Rect r) =>
    Rect.fromCenter(center: r.center, width: r.width * 1.08 + r.height * 0.4, height: r.height * 1.35);

/// Nới khung để che cả trán, tóc và cằm.
Rect padFace(Rect r) =>
    Rect.fromCenter(center: r.center.translate(0, -r.height * 0.06), width: r.width * 1.3, height: r.height * 1.45);
