import 'dart:io';

import 'package:flutter/foundation.dart';

import 'film.dart';

/// Một ảnh hoặc một đoạn phim trong cuộn băng. Tên file: số mili giây.jpg|mp4, phim ghép là movie_số.mp4.
class Shot {
  Shot(this.file);
  final File file;
  String get _name => file.uri.pathSegments.last;
  bool get isVideo => _name.endsWith('.mp4');
  bool get isMovie => _name.startsWith('movie_');
  DateTime get at => timeOf(_name);

  static DateTime timeOf(String name) =>
      DateTime.fromMillisecondsSinceEpoch(int.tryParse(name.split('.').first.replaceFirst('movie_', '')) ?? 0);

  Future<Uint8List?>? _thumb;
  Future<Uint8List?> thumb() => _thumb ??= isVideo ? Film.thumb(file.path) : file.readAsBytes();
}

/// Cuộn băng: mọi thứ đã chụp, mới nhất trước.
class ReelStore extends ChangeNotifier {
  ReelStore(this.dir);
  final Directory dir;
  List<Shot> shots = [];

  Future<void> load() async {
    await dir.create(recursive: true);
    shots = [
      await for (final f in dir.list())
        if (f is File && RegExp(r'^(movie_)?\d+\.(jpg|mp4)$').hasMatch(f.uri.pathSegments.last)) Shot(f),
    ]..sort((a, b) => b.at.compareTo(a.at));
    notifyListeners();
  }

  /// [make] viết ra đường dẫn tạm; xong hẳn mới đổi tên, nên app bị tắt giữa chừng không để lại file hỏng.
  Future<Shot> add(String ext, Future<void> Function(String path) make, {DateTime? at, bool movie = false}) async {
    final name = '${movie ? 'movie_' : ''}${(at ?? DateTime.now()).millisecondsSinceEpoch}.$ext';
    final tmp = File('${dir.path}/tmp_$name');
    try {
      await make(tmp.path);
      final shot = Shot(await tmp.rename('${dir.path}/$name'));
      shots = [shot, ...shots]..sort((a, b) => b.at.compareTo(a.at));
      notifyListeners();
      return shot;
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
  }

  Future<void> remove(Iterable<Shot> gone) async {
    final set = gone.toSet();
    for (final s in set) {
      await s.file.delete();
    }
    shots = [for (final s in shots) if (!set.contains(s)) s];
    notifyListeners();
  }
}
