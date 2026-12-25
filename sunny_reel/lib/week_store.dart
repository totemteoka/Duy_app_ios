import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Số thứ tự tuần, tuần bắt đầu từ thứ Hai theo giờ máy.
int weekOf(DateTime t) => DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(2024)).inDays ~/ 7;

enum ShotKind { photo, clip, painting, movie }

/// Những gì app tự đo được ở một cảnh, không cần AI.
class Scene {
  const Scene({this.light = 0, this.blue = 0, this.red = 0});

  /// Độ sáng trung bình và phần khung hình có màu xanh trời, màu đỏ (0 đến 1).
  final double light, blue, red;

  static Scene of(Uint8List rgba) {
    var light = 0.0, blue = 0, red = 0;
    final n = rgba.length ~/ 4;
    if (n == 0) return const Scene();
    for (var i = 0; i < n * 4; i += 4) {
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      light += (r * .3 + g * .59 + b * .11) / 255;
      if (b > 70 && b > r * 1.25 && b >= g * .95) blue++;
      if (r > 90 && r > g * 1.6 && r > b * 1.4) red++;
    }
    return Scene(light: light / n, blue: blue / n, red: red / n);
  }
}

class Challenge {
  const Challenge(this.title, this.hint, this.goal, this.sticker, this.counts);
  final String title, hint, sticker;
  final int goal;
  final bool Function(ShotKind kind, DateTime at, Scene scene) counts;

  static bool _shot(ShotKind k) => k != ShotKind.movie;

  static final all = [
    Challenge('Three sunny scenes', 'Shoot three bright scenes, full of light.', 3, 'popsicle', (k, _, s) => _shot(k) && s.light > .5),
    Challenge('Something blue', 'Fill the screen with blue three times: sky, sea, a door.', 3, 'wave', (k, _, s) => _shot(k) && s.blue > .3),
    Challenge('Paint the week', 'Turn three pictures into paintings.', 3, 'flower', (k, _, _) => k == ShotKind.painting),
    Challenge('Late light', 'Shoot three times between 4 and 7 pm.', 3, 'umbrella', (k, at, _) => _shot(k) && at.hour >= 16 && at.hour < 19),
    Challenge('Cherry red', 'Find something red and get close, three times.', 3, 'melon', (k, _, s) => _shot(k) && s.red > .15),
    Challenge('Slow clouds', 'Record three clips of things that move slowly.', 3, 'cloud', (k, _, _) => k == ShotKind.clip),
    Challenge('Movie night', 'Make a movie out of your week.', 1, 'cassette', (k, _, _) => k == ShotKind.movie),
  ];
  static Challenge of(int week) => all[week % all.length];
}

/// Việc tính theo tuần: thử thách, nhãn dán đã thắng và số tranh miễn phí đã dùng.
class WeekStore extends ChangeNotifier {
  WeekStore({DateTime Function()? clock}) : _now = clock ?? DateTime.now;
  final DateTime Function() _now;
  static const freePaintings = 3;

  int _week = 0, _progress = 0, _painted = 0;
  Set<String> earned = {};

  Challenge get challenge => Challenge.of(weekOf(_now()));
  Challenge get next => Challenge.of(weekOf(_now()) + 1);
  int get progress => _week == weekOf(_now()) ? _progress : 0;
  bool get done => progress >= challenge.goal;
  int get daysLeft => 8 - _now().weekday;
  int get paintingsLeft => freePaintings - (_week == weekOf(_now()) ? _painted : 0);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _week = p.getInt('week') ?? 0;
    _progress = p.getInt('progress') ?? 0;
    _painted = p.getInt('painted') ?? 0;
    earned = {...?p.getStringList('earned')};
    notifyListeners();
  }

  void _turnWeek() {
    final w = weekOf(_now());
    if (w == _week) return;
    _week = w;
    _progress = _painted = 0;
  }

  Future<void> _save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('week', _week);
    await p.setInt('progress', _progress);
    await p.setInt('painted', _painted);
    await p.setStringList('earned', [...earned]);
  }

  /// Trả về true đúng một lần: khi cảnh này vừa hoàn thành thử thách.
  bool add(ShotKind kind, Scene scene) {
    _turnWeek();
    if (done || !challenge.counts(kind, _now(), scene)) return false;
    _progress++;
    if (done) earned.add(challenge.sticker);
    _save();
    return done;
  }

  /// Dùng một lượt vẽ tranh. false là hết lượt miễn phí của tuần.
  bool usePainting({required bool pro}) {
    if (pro) return true;
    _turnWeek();
    if (paintingsLeft <= 0) return false;
    _painted++;
    _save();
    return true;
  }

  /// Vẽ hỏng thì trả lại lượt.
  void givePaintingBack({required bool pro}) {
    if (pro || _painted == 0) return;
    _painted--;
    _save();
  }
}
