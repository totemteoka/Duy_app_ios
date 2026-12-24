import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../beauty/beauty_engine.dart' show drawImage, scaleImage;
import '../engine/effects.dart';
import 'backdrops.dart';
import 'inpaint.dart';
import 'people.dart';

/// Màu trung bình 0..1, để hòa ánh sáng giữa người và nền.
typedef Tone = (double, double, double);

/// Hình người đã tách khỏi nền.
class Cut {
  Cut(this.image, this.light, {this.faceHeight, this.faceTop, this.touchesBottom = false});
  final Image image;

  /// Độ sáng của khung cảnh mà người này được chụp.
  final double light;

  /// Cao mặt và vị trí đỉnh mặt, tính theo chiều cao của [image].
  final double? faceHeight, faceTop;

  /// Người bị cắt ngang ở mép dưới ảnh gốc, nên phải đặt sát đáy khung.
  final bool touchesBottom;
  double get aspect => image.width / image.height;
}

/// Tấm ảnh đang sửa cùng bản đồ người trong đó. Đổi mỗi khi xóa thứ gì.
class SceneBase {
  SceneBase._(this.image, this.map, this._mask, this._plain, this._near, this.subjectTone, this.backTone);
  final Image image;
  final PeopleMap map;
  final Image _mask, _plain, _near;
  final Tone subjectTone, backTone;
  Image? _cut;
  double? _cutEdge;

  Size get size => Size(image.width.toDouble(), image.height.toDouble());
  bool get hasPeople => map.people.isNotEmpty;

  void dispose() {
    for (final i in [image, _mask, _plain, _near, _cut]) {
      i?.dispose();
    }
  }
}

enum BackKind { original, blur, clear, color, scene, photo }

/// Vị trí một người trong khung: [center] theo tỉ lệ khung, [scale] so với cỡ ban đầu.
class Pose {
  const Pose({this.center = const Offset(.5, .5), this.scale = 1, this.angle = 0, this.flip = false, this.light = 0, this.warm = 0});
  final Offset center;
  final double scale, angle, light, warm;
  final bool flip;

  Pose copyWith({Offset? center, double? scale, double? angle, bool? flip, double? light, double? warm}) => Pose(
      center: center ?? this.center, scale: scale ?? this.scale, angle: angle ?? this.angle, flip: flip ?? this.flip,
      light: light ?? this.light, warm: warm ?? this.warm);
}

class Extra {
  const Extra(this.id, this.cut, this.pose, {this.behind = false, this.shadow = .35});
  final int id;
  final Cut cut;

  /// scale = chiều cao người / chiều cao khung.
  final Pose pose;
  final bool behind;
  final double shadow;
  Extra copyWith({Pose? pose, bool? behind, double? shadow}) =>
      Extra(id, cut, pose ?? this.pose, behind: behind ?? this.behind, shadow: shadow ?? this.shadow);
}

class SceneState {
  const SceneState(this.base, {this.back = BackKind.original, this.color = const Color(0xFFFFFFFF), this.scene, this.photo,
      this.tone, this.blur = .5, this.edge = 0, this.match = .5, this.subject = const Pose(), this.extras = const [], this.erased = false});
  final SceneBase base;
  final BackKind back;
  final Color color;
  final Backdrop? scene;
  final Image? photo;

  /// Màu trung bình của nền mới (null = nền cũ).
  final Tone? tone;
  final double blur, edge, match;
  final Pose subject;
  final List<Extra> extras;
  final bool erased;

  bool get replaced => back != BackKind.original && back != BackKind.blur;
  bool get isEmpty => back == BackKind.original && extras.isEmpty && !erased;
  bool get usesPro => erased || extras.isNotEmpty || back == BackKind.clear || back == BackKind.photo || (back == BackKind.scene && !scene!.free);

  SceneState copyWith({SceneBase? base, BackKind? back, Color? color, Backdrop? scene, Image? photo, Tone? tone, double? blur,
          double? edge, double? match, Pose? subject, List<Extra>? extras, bool? erased}) =>
      SceneState(base ?? this.base, back: back ?? this.back, color: color ?? this.color, scene: scene ?? this.scene,
          photo: photo ?? this.photo, tone: back == null ? tone ?? this.tone : tone, blur: blur ?? this.blur, edge: edge ?? this.edge,
          match: match ?? this.match, subject: subject ?? this.subject, extras: extras ?? this.extras, erased: erased ?? this.erased);

  SceneState withExtra(Extra e) => copyWith(extras: [for (final x in extras) x.id == e.id ? e : x]);
}

// Hai việc nặng chạy ở luồng riêng. Để ngoài lớp: hàm gửi đi không được dính tới Image.
Future<(({Uint8List rgba, int w, int h}), Tone, Tone)> _study(Uint8List rgba, Uint8List alpha, int w, int h) =>
    Isolate.run(() => (plainBackground(rgba, alpha, w, h), _tone(rgba, alpha, true), _tone(rgba, alpha, false)));

Future<(Uint8List, Uint8List, Uint8List)> _wipe(Uint8List rgba, int w, int h, PeopleMap map, Set<int> ids, List<Stroke> strokes) => Isolate.run(() {
      final kind = holeMap(map, ids, strokes);
      final alpha = Uint8List.fromList(map.alpha), labels = Uint8List.fromList(map.labels);
      for (var i = 0; i < kind.length; i++) {
        if (kind[i] == kHole) alpha[i] = labels[i] = 0;
      }
      return (fillHoles(rgba, w, h, kind, map.w, map.h), alpha, labels);
    });

/// Kéo màu nền vào dưới mép người, từng lớp một như bóc hành. Dải này chỉ lộ ra vài điểm khi người
/// cử động nhẹ, nên màu loang mịn trông tự nhiên hơn là chép họa tiết từ chỗ khác. Ngoài dải: trong suốt.
Future<Uint8List> _peel(Uint8List rgba, Uint8List alpha, int w, int h) => Isolate.run(() {
      final done = Uint8List(w * h), out = Uint8List(w * h * 4);
      final v = Float32List(w * h * 3);
      var ring = <int>[];
      List<int> around(int p, int wide) {
        final x = p % w, y = p ~/ w;
        return [
          for (var dy = -wide; dy <= wide; dy++)
            for (var dx = -wide; dx <= wide; dx++)
              if ((dx != 0 || dy != 0) && x + dx >= 0 && x + dx < w && y + dy >= 0 && y + dy < h) p + dy * w + dx,
        ];
      }

      for (var i = 0; i < w * h; i++) {
        if (alpha[i] > 8) continue;
        done[i] = 1;
        for (var c = 0; c < 3; c++) {
          v[i * 3 + c] = rgba[i * 4 + c].toDouble();
        }
      }
      // Viền ngay sát người còn lẫn màu người: bỏ đi 2 điểm.
      for (var i = 0; i < w * h; i++) {
        if (done[i] == 1 && around(i, 2).any((q) => alpha[q] > 8)) done[i] = 2;
      }
      for (var i = 0; i < w * h; i++) {
        if (done[i] == 2) done[i] = 0;
      }
      for (var i = 0; i < w * h; i++) {
        if (done[i] == 0 && around(i, 1).any((q) => done[q] == 1)) ring.add(i);
      }
      final deep = (math.max(w, h) * .09).round();
      for (var d = 0; d < deep && ring.isNotEmpty; d++) {
        final next = <int>{};
        final wide = d < 3 ? 2 : 3;
        for (final p in ring) {
          var n = 0;
          final sum = [0.0, 0.0, 0.0];
          for (final q in around(p, wide)) {
            if (done[q] != 1) continue;
            n++;
            for (var c = 0; c < 3; c++) {
              sum[c] += v[q * 3 + c];
            }
          }
          for (var c = 0; c < 3; c++) {
            v[p * 3 + c] = n == 0 ? 0 : sum[c] / n;
            out[p * 4 + c] = v[p * 3 + c].round();
          }
          out[p * 4 + 3] = 255;
        }
        for (final p in ring) {
          done[p] = 1;
        }
        for (final p in ring) {
          for (final q in around(p, 1)) {
            if (done[q] == 0) next.add(q);
          }
        }
        ring = next.toList();
      }
      return out;
    });

Rect _whole(Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());

class SceneEngine {
  SceneEngine._(this._program);
  final FragmentProgram _program;
  static SceneEngine? _one;
  static Future<SceneEngine> load() async => _one ??= SceneEngine._(await FragmentProgram.fromAsset('shaders/cut.frag'));

  /// Nhận quyền giữ [image].
  Future<SceneBase> open(Image image) async => _base(image, await findPeople(image));

  Future<SceneBase> _base(Image image, PeopleMap map) async {
    final small = drawImage(Size(map.w.toDouble(), map.h.toDouble()), (c) =>
        c.drawImageRect(image, _whole(image), Rect.fromLTWH(0, 0, map.w.toDouble(), map.h.toDouble()), Paint()..filterQuality = FilterQuality.medium));
    final rgba = (await small.toByteData())!.buffer.asUint8List();
    final (plain, subject, back) = await _study(rgba, map.alpha, map.w, map.h);
    final mask = await maskImage(map.alpha, map.w, map.h);
    final near = _nearOf(small, mask);
    small.dispose();
    return SceneBase._(image, map, mask, await imageFromRgba(plain.rgba, plain.w, plain.h), near, subject, back);
  }

  static Image _nearOf(Image small, Image mask) => drawImage(_whole(small).size, (c) {
        final sigma = _whole(small).longestSide * .007;
        c.saveLayer(_whole(small), Paint()..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma));
        c.drawImage(small, Offset.zero, Paint());
        // Đắp ba lần: chỉ giữ phần chắc chắn là người.
        for (var i = 0; i < 3; i++) {
          c.drawImage(mask, Offset.zero, Paint()..blendMode = BlendMode.dstIn);
        }
        c.restore();
      });

  Image _cutImage(Image image, Image mask, Image near, double edge) {
    final size = _whole(image).size, s = _program.fragmentShader();
    s
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, edge)
      ..setImageSampler(0, image, filterQuality: FilterQuality.medium)
      ..setImageSampler(1, mask, filterQuality: FilterQuality.medium)
      ..setImageSampler(2, near, filterQuality: FilterQuality.medium);
    try {
      return drawImage(size, (c) => c.drawRect(Offset.zero & size, Paint()..shader = s));
    } finally {
      s.dispose();
    }
  }

  Image subjectCut(SceneBase b, double edge) {
    if (b._cut == null || b._cutEdge != edge) {
      b._cut?.dispose();
      b._cut = _cutImage(b.image, b._mask, b._near, edge);
      b._cutEdge = edge;
    }
    return b._cut!;
  }

  /// Hình riêng của những người [ids] (null = tất cả), cắt sát người.
  Future<Cut> cutOut(SceneBase b, Set<int>? ids) async {
    final map = b.map, alpha = map.only(ids);
    final who = [for (final p in map.people) if (ids == null || ids.contains(p.id)) p];
    var box = who.first.box;
    for (final p in who) {
      box = box.expandToInclude(p.box);
    }
    box = box.inflate(.02).intersect(const Rect.fromLTWH(0, 0, 1, 1));
    final mask = await maskImage(alpha, map.w, map.h);
    final small = drawImage(_whole(mask).size, (c) => c.drawImageRect(b.image, _whole(b.image), _whole(mask), Paint()..filterQuality = FilterQuality.medium));
    final near = _nearOf(small, mask);
    final full = _cutImage(b.image, mask, near, 0);
    final src = Rect.fromLTRB(box.left * full.width, box.top * full.height, box.right * full.width, box.bottom * full.height);
    final size = Size(src.width.roundToDouble(), src.height.roundToDouble());
    final out = drawImage(size, (c) => c.drawImageRect(full, src, Offset.zero & size, Paint()));
    for (final i in [mask, small, near, full]) {
      i.dispose();
    }
    final face = who.first.face;
    return Cut(out, _lum(b.backTone),
        faceHeight: face == null ? null : face.height / box.height,
        faceTop: face == null ? null : (face.top - box.top) / box.height,
        touchesBottom: who.any((p) => p.box.bottom > .985));
  }

  /// Xóa người và các vùng quét cọ rồi lấp nền. Ảnh gốc giữ nguyên.
  Future<SceneBase> erase(SceneBase b, Set<int> ids, List<Stroke> strokes) async {
    final rgba = (await b.image.toByteData())!.buffer.asUint8List();
    final w = b.image.width, h = b.image.height, map = b.map;
    final (out, alpha, labels) = await _wipe(rgba, w, h, map, ids, strokes);
    return _base(await imageFromRgba(out, w, h), PeopleMap(map.w, map.h, alpha, labels, map.people).measured());
  }

  /// Nền đã lấp sẵn phần sát mép người, để đặt dưới [subjectCut] khi người cử động.
  Future<Image> underlay(SceneBase b) async {
    final map = b.map, size = Size(map.w.toDouble(), map.h.toDouble());
    final small = drawImage(size, (c) => c.drawImageRect(b.image, _whole(b.image), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium));
    final rgba = (await small.toByteData())!.buffer.asUint8List();
    small.dispose();
    final under = await imageFromRgba(await _peel(rgba, map.alpha, map.w, map.h), map.w, map.h);
    try {
      return drawImage(b.size, (c) {
        c.drawImage(b.image, Offset.zero, Paint());
        c.drawImageRect(under, _whole(under), Offset.zero & b.size, Paint()..filterQuality = FilterQuality.medium);
      });
    } finally {
      under.dispose();
    }
  }

  /// Sửa đường viền tách người bằng cọ.
  Future<SceneBase> retouch(SceneBase b, List<Stroke> strokes) async {
    final map = b.map, alpha = Uint8List.fromList(map.alpha), labels = Uint8List.fromList(map.labels);
    final id = map.people.isEmpty ? 1 : map.people.first.id;
    for (final s in strokes) {
      s.visit(map.w, map.h, (p, k) {
        if (s.add) {
          alpha[p] = math.max(alpha[p], (k * 255).round());
          if (labels[p] == 0) labels[p] = id;
        } else {
          alpha[p] = math.min(alpha[p], ((1 - k) * 255).round());
        }
      });
    }
    return _base(b.image.clone(), PeopleMap(map.w, map.h, alpha, labels, map.people).measured());
  }

  // ---- Vẽ ----

  /// [checker]: vẽ ô cờ dưới nền trong suốt khi xem thử.
  void paint(Canvas c, Size size, SceneState s, {bool checker = false}) {
    final all = Offset.zero & size, b = s.base;
    _paintBack(c, size, s, checker);
    final behind = s.extras.where((e) => e.behind);
    for (final e in behind) {
      _paintExtra(c, size, s, e);
    }
    if (b.hasPeople && (s.back != BackKind.original || behind.isNotEmpty)) {
      final p = s.replaced ? s.subject : const Pose();
      final target = s.tone;
      _paintCut(c, size, subjectCut(b, s.edge), p, all.size,
          s.replaced && target != null ? _gains(_lum(b.subjectTone), target, s.match, tint: true) : const (1, 1, 1));
    }
    for (final e in s.extras.where((e) => !e.behind)) {
      _paintExtra(c, size, s, e);
    }
  }

  void _paintBack(Canvas c, Size size, SceneState s, bool checker) {
    final all = Offset.zero & size, b = s.base, img = Paint()..filterQuality = FilterQuality.medium;
    switch (s.back) {
      case BackKind.original:
        c.drawImageRect(b.image, _whole(b.image), all, img);
      case BackKind.blur:
        final sigma = size.longestSide * .028 * s.blur * s.blur + size.longestSide * .001;
        c.saveLayer(all, Paint()..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp));
        c.drawImageRect(b.image, _whole(b.image), all, img);
        c.saveLayer(all, Paint());
        c.drawImageRect(b._plain, _whole(b._plain), all, img);
        c.drawImageRect(b._mask, _whole(b._mask), all, Paint()..filterQuality = FilterQuality.medium..blendMode = BlendMode.dstIn);
        c.restore();
        c.restore();
      case BackKind.clear:
        if (!checker) return;
        final k = size.longestSide / 48;
        c.drawRect(all, Paint()..color = const Color(0xFFFFFFFF));
        for (var y = 0; y * k < size.height; y++) {
          for (var x = y % 2; x * k < size.width; x += 2) {
            c.drawRect(Rect.fromLTWH(x * k, y * k, k, k), Paint()..color = const Color(0xFFD5D5DA));
          }
        }
      case BackKind.color:
        c.drawRect(all, Paint()..color = s.color);
      case BackKind.scene:
        s.scene!.paint(c, size);
      case BackKind.photo:
        final p = s.photo!, k = math.max(size.width / p.width, size.height / p.height);
        final src = Rect.fromCenter(center: _whole(p).center, width: size.width / k, height: size.height / k);
        c.drawImageRect(p, src, all, img);
    }
  }

  void _paintExtra(Canvas c, Size size, SceneState s, Extra e) {
    // Nền cũ: người mới đứng cạnh người trong ảnh, chỉ chỉnh sáng. Nền mới: tất cả cùng ăn theo màu nền.
    final gains = _gains(e.cut.light, s.replaced ? s.tone ?? s.base.backTone : s.base.backTone, s.match, tint: s.replaced);
    final h = size.height * e.pose.scale, box = Size(h * e.cut.aspect, h);
    if (e.shadow > 0) {
      final sigma = size.longestSide * .014;
      c.saveLayer(null, Paint()
        ..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
        ..color = Color.fromRGBO(0, 0, 0, e.shadow * .8));
      _draw(c, size, e.cut.image, e.pose.copyWith(center: e.pose.center + const Offset(.012, .01)), box, Paint()..colorFilter = const ColorFilter.mode(Color(0xFF000000), BlendMode.srcIn));
      c.restore();
    }
    _paintCut(c, size, e.cut.image, e.pose.copyWith(scale: 1), box, gains);
  }

  void _paintCut(Canvas c, Size size, Image cut, Pose p, Size box, Tone gains) {
    final l = math.pow(2, p.light * .8), r = gains.$1 * l * (1 + p.warm * .12), g = gains.$2 * l, b = gains.$3 * l * (1 - p.warm * .16);
    _draw(c, size, cut, p, box * p.scale, Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = r == 1 && g == 1 && b == 1
          ? null
          : ColorFilter.matrix(<double>[r, 0, 0, 0, 0, 0, g, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]));
  }

  static void _draw(Canvas c, Size size, Image img, Pose p, Size box, Paint paint) {
    c.save();
    c.translate(p.center.dx * size.width, p.center.dy * size.height);
    c.rotate(p.angle);
    if (p.flip) c.scale(-1, 1);
    c.drawImageRect(img, _whole(img), Rect.fromCenter(center: Offset.zero, width: box.width, height: box.height), paint);
    c.restore();
  }

  Image render(SceneState s) => drawImage(s.base.size, (c) => paint(c, s.base.size, s));

  /// Màu trung bình của nền mới, đo trên bản rất nhỏ.
  Future<Tone> measureBack(SceneState s) async {
    final size = s.base.size * (48 / s.base.size.longestSide);
    final img = drawImage(Size(size.width.ceilToDouble(), size.height.ceilToDouble()), (c) => _paintBack(c, size, s, true));
    final d = (await img.toByteData())!.buffer.asUint8List();
    img.dispose();
    return _tone(d, Uint8List(d.length ~/ 4), false);
  }
}

Tone _tone(Uint8List rgba, Uint8List alpha, bool inside) {
  var r = 0.0, g = 0.0, b = 0.0, n = 0;
  for (var i = 0; i < alpha.length; i++) {
    if (inside ? alpha[i] < 200 : alpha[i] > 20) continue;
    r += rgba[i * 4];
    g += rgba[i * 4 + 1];
    b += rgba[i * 4 + 2];
    n++;
  }
  return n == 0 ? const (.5, .5, .5) : (r / n / 255, g / n / 255, b / n / 255);
}

double _lum(Tone t) => t.$1 * .3 + t.$2 * .59 + t.$3 * .11 + .02;

/// Hệ số nhân ba kênh để người hợp với nền [to]; giới hạn để da không bị đổi màu lạ.
Tone _gains(double from, Tone to, double match, {required bool tint}) {
  final b = _lum(to), l = math.pow(b / from, match * .4).toDouble().clamp(.72, 1.3);
  double k(double t) => tint ? l * math.pow((t + .02) / b, match * .4).toDouble().clamp(.86, 1.16) : l;
  return (k(to.$1), k(to.$2), k(to.$3));
}

/// Vị trí ban đầu cho người mới thêm: mặt to bằng người chính, đứng ở bên còn trống.
Pose placeExtra(Cut cut, SceneBase b, int count) {
  final main = b.map.people.firstOrNull, face = main?.face, own = cut.faceHeight;
  var scale = .7;
  if (face != null && own != null) scale = face.height / own;
  scale = scale.clamp(.15, 1.6);
  final right = main == null || main.box.center.dx < .5;
  final x = (right ? .78 : .22) + (right ? -1 : 1) * .1 * count;
  final double y;
  if (cut.touchesBottom || main == null) {
    y = 1 - scale / 2;
  } else if (face != null && cut.faceTop != null) {
    y = face.top + scale * (.5 - cut.faceTop!);
  } else {
    y = main.box.bottom - scale / 2;
  }
  return Pose(center: Offset(x.clamp(.1, .9), y), scale: scale);
}

/// Bản dùng để sửa: cỡ vừa phải để nhiều lớp ảnh không làm đầy bộ nhớ.
Image sceneSource(Image i) => scaleImage(i, 3072);
