import 'media.dart';

/// Chụp cách nhau quá chừng này thì không coi là cùng một cảnh.
const similarWindow = Duration(minutes: 5);
const _similarBits = 36, _similarColor = 28, _lookBack = 12;

/// Dưới mức này thì ngay cả vùng nét nhất của ảnh cũng nhòe.
const blurLimit = 40.0;

const largeVideoBytes = 50 * 1000 * 1000;
const compressibleBytes = 10 * 1000 * 1000;

/// Các bản sao thật sự: cùng cỡ, cùng hình, và cùng dung lượng hoặc cùng thời điểm chụp.
List<MediaGroup> findDuplicates(Iterable<Media> all) {
  final buckets = <String, List<Media>>{};
  for (final m in all) {
    if (m.isVideo) {
      // Video không có vân tay: chỉ coi là trùng khi khớp đến từng byte dung lượng và mili giây.
      if (m.bytes > 0) (buckets['v${m.bytes}/${m.durationMs}/${m.width}x${m.height}'] ??= []).add(m);
    } else if (m.look.comparable) {
      (buckets['${m.look.hash}/${m.width}x${m.height}'] ??= []).add(m);
    }
  }
  final out = <MediaGroup>[];
  for (final b in buckets.values) {
    if (b.length < 2) continue;
    if (b.first.isVideo) {
      out.add(MediaGroup(b));
      continue;
    }
    final sets = _Sets(b);
    for (var i = 0; i < b.length; i++) {
      for (var j = 0; j < i; j++) {
        final sameFile = b[i].bytes > 0 && b[i].bytes == b[j].bytes;
        if ((sameFile || b[i].createdMs == b[j].createdMs) && b[i].look.colorGap(b[j].look) <= 6) {
          sets.join(i, j);
          break;
        }
      }
    }
    out.addAll(sets.groups());
  }
  return out..sort((a, b) => b.best.createdMs.compareTo(a.best.createdMs));
}

/// Ảnh chụp liên tiếp cùng một cảnh. Bỏ qua ảnh chụp màn hình và những gì đã nằm trong [skip].
List<MediaGroup> findSimilar(Iterable<Media> all, {Set<String> skip = const {}}) {
  final list = [
    for (final m in all)
      if (!m.isVideo && !m.isScreenshot && !skip.contains(m.id) && m.look.comparable) m,
  ]..sort((a, b) => a.createdMs.compareTo(b.createdMs));
  final sets = _Sets(list);
  for (var i = 1; i < list.length; i++) {
    for (var j = i - 1; j >= 0 && j >= i - _lookBack; j--) {
      if (list[i].createdMs - list[j].createdMs > similarWindow.inMilliseconds) break;
      if (list[i].look.colorGap(list[j].look) <= _similarColor &&
          list[i].look.distance(list[j].look) <= _similarBits) {
        sets.join(i, j);
        break;
      }
    }
  }
  return sets.groups()..sort((a, b) => b.best.createdMs.compareTo(a.best.createdMs));
}

class _Sets {
  _Sets(this.items) : _up = List.generate(items.length, (i) => i);
  final List<Media> items;
  final List<int> _up;

  int _root(int i) {
    while (_up[i] != i) {
      i = _up[i] = _up[_up[i]];
    }
    return i;
  }

  void join(int a, int b) => _up[_root(a)] = _root(b);

  List<MediaGroup> groups() {
    final by = <int, List<Media>>{};
    for (var i = 0; i < items.length; i++) {
      (by[_root(i)] ??= []).add(items[i]);
    }
    return [for (final g in by.values) if (g.length > 1) MediaGroup(g)];
  }
}
