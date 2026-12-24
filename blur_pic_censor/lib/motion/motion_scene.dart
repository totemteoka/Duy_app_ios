import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../beauty/beauty_engine.dart' show BeautyEngine, drawImage;
import '../beauty/face_mesh.dart';
import '../beauty/warp.dart';
import '../engine/photo.dart';
import '../scene/scene.dart';
import 'motion_look.dart';
import 'particles.dart';

double _ramp(double a, double b, double x) {
  final k = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return k * k * (3 - 2 * k);
}

double _wave(double t, [int turns = 1, double phase = 0]) => math.sin(2 * math.pi * (t * turns + phase));

/// Tư thế của mọi cử động ở thời điểm t (0..1 trong một vòng).
class _Now {
  _Now(this.t, MotionLook l) {
    double k(MotionTool x) => l.value(x);
    // Cười: nhoẻn dần, giữ một lúc rồi dịu lại.
    smile = k(MotionTool.smile) * _ramp(.16, .32, t) * (1 - _ramp(.74, .94, t));
    final wink = k(MotionTool.wink) * _ramp(.42, .455, t) * (1 - _ramp(.53, .60, t));
    final blink = k(MotionTool.blink);
    double shut(double at) {
      final d = (t - at) * MotionScene.seconds;
      return blink * _ramp(-.10, 0, d) * (1 - _ramp(.05, .24, d));
    }

    final both = math.max(shut(.12), shut(.68)), squint = smile * .16;
    closeL = math.min(1, math.max(both, squint));
    closeR = math.min(1, math.max(math.max(both, wink), squint));
    this.wink = wink;
    angle = k(MotionTool.tilt) * (_wave(t) * .055 + _wave(t, 2, .1) * .012);
    turn = k(MotionTool.turn) * _wave(t, 1, .12) * .042;
    nod = k(MotionTool.turn) * _wave(t, 2, .3) * .012;
    breath = k(MotionTool.breathe) * (1 - math.cos(2 * math.pi * t)) / 2;
    hair = k(MotionTool.hair);
    final c = k(MotionTool.camera);
    push = c * (1 - math.cos(2 * math.pi * t)) / 2;
    pan = c * _wave(t);
  }
  final double t;
  late final double smile, wink, closeL, closeR, angle, turn, nod, breath, hair, push, pan;
}

/// Ảnh hưởng của một khuôn mặt lên một điểm ảnh. Tính một lần rồi dùng cho mọi khung hình.
class _Pull {
  _Pull(this.smile, this.wink, this.depth, this.head, this.chest, this.side, this.hair, this.phase);
  final Offset smile, wink;
  final double depth, head, chest, side, hair, phase;
  bool get still => smile == Offset.zero && depth == 0 && head == 0 && chest == 0 && hair == 0;
}

class _Actor {
  _Actor(this.g, this.frame) {
    final n = g.unit;
    chin = g.p[152];
    pivot = chin + g.v * (n * .32);
    nose = g.mean(const [4, 168, 13]);
    final corners = [g.p[61], g.p[291]];
    _smiles = [
      warpPull(corners, [(-g.v * .055 - g.u * .034) * n, (-g.v * .055 + g.u * .034) * n], n * .19),
      warpPull([g.p[205], g.p[425]], [-g.v * (n * .02), -g.v * (n * .02)], n * .22),
      // Mí dưới hơi đẩy lên: mắt cũng cười theo.
      warpPull([g.p[145], g.p[374]], [-g.v * (n * .009), -g.v * (n * .009)], n * .09),
    ];
    _winks = [
      warpPull([g.p[425], g.p[374]], [-g.v * (n * .022), -g.v * (n * .012)], n * .2),
      warpPull([g.p[334]], [g.v * (n * .016)], n * .2),
    ];
  }
  final FaceGeo g;
  final Size frame;
  late final Offset chin, pivot, nose;
  late final List<WarpField> _smiles, _winks;

  static Offset _sum(List<WarpField> f, Offset q) => f.fold(Offset.zero, (s, e) => s + e(q));

  _Pull at(Offset q) {
    final n = g.unit, d = q - chin;
    final a = FaceGeo.dot(d, g.v) / n, b = FaceGeo.dot(d, g.u) / n;
    // Đầu và tóc xoay trọn, cổ xoay dần, vai đứng yên.
    final round = math.sqrt(math.pow(b / .95, 2) + math.pow((a + .62) / 1.15, 2));
    final head = (1 - _ramp(-.05, .62, a)) * (1 - _ramp(.95, 1.75, round));
    final face = math.sqrt(math.pow(b / .5, 2) + math.pow((a + .5) / .66, 2));
    final chest = _ramp(.12, .8, a) * (1 - _ramp(1.4, 2.6, b.abs()));
    final hair = _ramp(1.05, 1.7, face) * (1 - _ramp(1.0, 1.7, a)) * (1 - _ramp(1.0, 1.7, b.abs())) * (.25 + .75 * _ramp(-1.2, .35, a));
    // Sát mép khung thì không xê dịch, để không hở viền.
    double rim(double x) => _ramp(0, n * .3, x);
    final edge = rim(q.dy) * rim(frame.height - q.dy) * rim(q.dx) * rim(frame.width - q.dx);
    return _Pull(_sum(_smiles, q), _sum(_winks, q), warpFall((q - nose).distance, n * .68), head, chest * edge, b, hair * edge, a * .55 + b.abs() * .12);
  }

  Offset move(Offset q, _Pull p, _Now k) {
    if (p.still) return Offset.zero;
    final n = g.unit;
    var d = p.smile * k.smile + p.wink * k.wink + (g.u * k.turn + g.v * k.nod) * (n * p.depth);
    if (p.head > 0) {
      final r = q + d - pivot, w = k.angle * p.head, c = math.cos(w), s = math.sin(w);
      d += Offset(r.dx * c - r.dy * s, r.dx * s + r.dy * c) - r - g.v * (n * .012 * k.breath * p.head) + g.u * (n * .012 * k.turn / .042 * p.head);
    }
    if (p.chest > 0) d += (-g.v * .02 + g.u * (p.side * .014)) * (n * k.breath * p.chest);
    if (p.hair > 0 && k.hair > 0) {
      final f = 2 * math.pi;
      final sway = math.sin(f * (k.t * 2 - p.phase)) * .7 + math.sin(f * (k.t * 3 - p.phase * 1.7 + .2)) * .3;
      d += (g.u * (sway * .034 + .008) - g.v * (sway.abs() * .008)) * (n * p.hair * k.hair);
    }
    return d;
  }
}

/// Mí mắt trên: dải da phía trên mắt được kéo xuống phủ tròng mắt.
class _Lid {
  _Lid(FaceGeo g, List<int> up, List<int> low, List<int> brow, this.right) {
    final top = _curve(g.all(up)), bottom = _curve(g.all(low)), arch = _curve(g.all(brow));
    var open = 0.0;
    for (var i = 0; i <= cols; i++) {
      open = math.max(open, (bottom[i] - top[i]).distance);
    }
    final lash = g.unit * .012;
    // Lưới mặt ít khi khớp từng điểm với mắt thật, nên vùng che rộng hơn mắt một chút.
    eye = Path.combine(PathOperation.union, g.eyePath(up, low), g.eyePath(up, low).shift(g.v * lash));
    center = eye.getBounds().center;
    grow = g.unit * .021;
    below = g.v * (open + g.unit * .062);
    for (var i = 0; i <= cols; i++) {
      // Lấy da mí vừa đủ, không lấn vào chân mày.
      final high = math.min(open * 1.15 + lash, (arch[i] - top[i]).distance * .62);
      // Mép lấy da phải nằm hẳn trên hàng mi: lưới lệch vào trong mắt là kéo cả lòng trắng xuống theo.
      final crease = top[i] - g.v * high, end = top[i] - g.v * math.min(high * .55, g.unit * .034);
      for (var j = 0; j <= rows; j++) {
        final r = j / rows;
        bare.add(crease + (end - crease) * r);
        rest.add(crease + (top[i] - crease) * r);
        from.add(top[i] + g.v * (-high * (1 - r) + lash * r));
        final drop = (bottom[i] - top[i]) * .97 - g.v * (lash * .55 * math.sin(math.pi * i / cols));
        fall.add(drop * math.pow(r, 1.35).toDouble());
      }
    }
  }
  static const cols = 20, rows = 9;
  final bool right;
  /// [from]: dải da kèm hàng mi, dùng khi mắt hơi khép. [bare]: chỉ da mí, dùng khi mắt gần nhắm hẳn;
  /// lúc mở nó nằm ở [rest].
  final from = <Offset>[], fall = <Offset>[], bare = <Offset>[], rest = <Offset>[];
  late final Path eye;
  late final Offset center, below;
  late final double grow;

  /// Khi mí gần khép, lấy da ngay dưới mắt phủ kín phần tròng còn hở ở khóe.
  void _cover(Canvas c, _Actor who, _Now k, Image photo, double alpha) {
    final d = who.move(center, who.at(center), k), box = eye.getBounds().inflate(grow * 4);
    final edge = Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(.4, grow * .45));
    c.save();
    c.translate(d.dx, d.dy);
    c.saveLayer(box, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
    c.drawPath(eye, edge);
    c.drawPath(eye, edge..style = PaintingStyle.stroke..strokeWidth = grow * 1.6);
    c.saveLayer(box, Paint()..blendMode = BlendMode.srcIn);
    c.clipRect(box);
    c.drawImage(photo, -below, Paint());
    c.restore();
    c.restore();
    c.restore();
  }

  static List<Offset> _curve(List<Offset> k) {
    final m = smooth(k, close: false).computeMetrics().first;
    return [for (var i = 0; i <= cols; i++) m.getTangentForOffset(m.length * i / cols)!.position];
  }

  static final _idx = Uint16List.fromList([
    for (var i = 0; i < cols; i++)
      for (var j = 0; j < rows; j++) ...() {
        final a = i * (rows + 1) + j, b = a + rows + 1;
        return [a, b, a + 1, b, b + 1, a + 1];
      }(),
  ]);

  void _strip(Canvas c, _Actor who, _Now k, Shader skin, double shut, List<Offset> src, List<Offset> dst, double alpha, List<Offset> line, {bool soft = false}) {
    final to = Float32List(src.length * 2), tex = Float32List(to.length), tone = Int32List(src.length);
    for (var i = 0; i < src.length; i++) {
      final q = dst[i], p = q + who.move(q, who.at(q), k);
      to[i * 2] = p.dx;
      to[i * 2 + 1] = p.dy;
      tex[i * 2] = src[i].dx;
      tex[i * 2 + 1] = src[i].dy;
      final row = i % (rows + 1), r = row / rows, side = (i ~/ (rows + 1)) / cols;
      // Mí cong như mặt cầu: giữa sáng, hai đầu và nếp gấp hơi tối.
      final v = 255 - (shut * (16 * math.pow(side * 2 - 1, 2) + 20 * math.exp(-math.pow((r - .3) * 7, 2)) + 10 * r * r)).round();
      final a = alpha * (soft ? _ramp(-.04, .24, side) * (1 - _ramp(.76, 1.04, side)) : 1);
      tone[i] = (a * 255).round() << 24 | v << 16 | v << 8 | v;
      if (row == rows) line.add(p);
    }
    c.drawVertices(Vertices.raw(VertexMode.triangles, to, textureCoordinates: tex, colors: tone, indices: _idx),
        BlendMode.modulate, Paint()..shader = skin);
  }

  void paint(Canvas c, _Actor who, _Now k, Image photo, Shader skin) {
    final shut = right ? k.closeR : k.closeL;
    if (shut < .02) return;
    final line = <Offset>[];
    final close = _ramp(.3, .62, shut);
    if (close < 1) _strip(c, who, k, skin, shut, from, [for (var i = 0; i < from.length; i++) from[i] + fall[i] * shut], 1, line);
    if (close > 0) {
      _cover(c, who, k, photo, _ramp(.5, .8, shut));
      line.clear();
      _strip(c, who, k, skin, shut, bare, [for (var i = 0; i < rest.length; i++) rest[i] + fall[i ~/ (rows + 1) * (rows + 1) + rows] * (shut * (i % (rows + 1)) / rows)], close, line, soft: true);
    }
    // Hàng mi khép lại thành một đường đậm, thanh dần về hai đầu.
    final n = who.g.unit, up = -who.g.v;
    final lashes = Path()..moveTo(line.first.dx, line.first.dy);
    for (final p in line.skip(1)) {
      lashes.lineTo(p.dx, p.dy);
    }
    for (var i = cols; i >= 0; i--) {
      final p = line[i] + up * (n * .011 * math.sin(math.pi * i / cols));
      lashes.lineTo(p.dx, p.dy);
    }
    c.drawPath(lashes..close(), Paint()
      ..color = Color.fromRGBO(34, 20, 18, .62 * _ramp(.35, .95, shut))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(.4, n * .0022)));
  }
}

/// Tấm ảnh sẵn sàng để cử động: nền, người tách riêng, và lưới nắn.
class MotionScene {
  MotionScene._(this.photo, this._plate, this._cut, List<FaceGeo> faces) : _actors = [
          for (final g in faces) _Actor(g, Size(photo.width.toDouble(), photo.height.toDouble())),
        ] {
    for (final a in _actors) {
      _lids.add([
        _Lid(a.g, upperL, lowerL, browLowL, false),
        _Lid(a.g, upperR, lowerR, browLowR, true),
      ]);
    }
    _grid();
  }

  /// Một vòng dài bấy nhiêu giây.
  static const seconds = 4.0;
  static const maxSide = 1440.0;

  /// Dùng [image] trong suốt thời gian cử động nhưng không sở hữu nó.
  static Future<MotionScene> open(Image image) async {
    final k = math.min(1.0, maxSide / math.max(image.width, image.height));
    int even(double v) => math.max(2, v ~/ 2 * 2);
    // Bộ nén video cần cạnh chẵn.
    final size = Size(even(image.width * k).toDouble(), even(image.height * k).toDouble());
    Image copy() => drawImage(size, (c) => c.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Offset.zero & size, Paint()..filterQuality = FilterQuality.medium));
    final photo = copy(), whole = Photo(copy());
    Image? plate, cut;
    var faces = const <BeautyFace>[];
    try {
      faces = await BeautyEngine.findFaces(whole);
      final engine = await SceneEngine.load(), base = await engine.open(copy());
      try {
        if (base.hasPeople) {
          plate = await engine.underlay(base);
          cut = engine.subjectCut(base, 0).clone();
        }
      } finally {
        base.dispose();
      }
    } catch (_) {
      if (faces.isEmpty) {
        photo.dispose();
        rethrow;
      }
      // Không tách được người thì cử động ngay trên cả tấm ảnh.
    } finally {
      whole.dispose();
    }
    return MotionScene._(photo, plate, cut, [for (final f in faces) f.at(size)]);
  }

  final Image photo;
  final Image? _plate, _cut;
  final List<_Actor> _actors;
  final _lids = <List<_Lid>>[];
  bool get hasFaces => _actors.isNotEmpty;
  bool get layered => _cut != null;
  Size get size => Size(photo.width.toDouble(), photo.height.toDouble());
  FaceGeo? get mainFace => _actors.firstOrNull?.g;

  late final Float32List _from;
  late final Uint16List _idx;
  late final List<List<_Pull>> _pulls;
  late final Offset _focus = _actors.isEmpty ? size.center(Offset.zero) : _actors.first.g.center;

  /// Lưới dày quanh mặt, thưa ở chỗ khác.
  void _grid() {
    List<double> lines(double length, List<(double, double, double)> dense) {
      final all = <double>[for (var i = 0; i <= 30; i++) length * i / 30];
      for (final (a, b, step) in dense) {
        for (var x = math.max(0.0, a); x < math.min(length, b); x += step) {
          all.add(x);
        }
      }
      all.sort();
      final out = <double>[0];
      for (final x in all) {
        if (x - out.last > length / 260) out.add(x);
      }
      out.last = length;
      return out;
    }

    final near = _actors.take(3);
    final xs = lines(size.width, [for (final a in near) (a.g.center.dx - a.g.unit * .8, a.g.center.dx + a.g.unit * .8, a.g.unit / 26)]);
    final ys = lines(size.height, [for (final a in near) (a.g.center.dy - a.g.unit, a.g.center.dy + a.g.unit, a.g.unit / 26)]);
    final w = xs.length;
    final pts = [for (final y in ys) for (final x in xs) Offset(x, y)];
    _from = Float32List(pts.length * 2);
    for (final (i, p) in pts.indexed) {
      _from[i * 2] = p.dx;
      _from[i * 2 + 1] = p.dy;
    }
    _pulls = [for (final a in _actors) [for (final p in pts) a.at(p)]];
    final idx = <int>[];
    for (var y = 0; y + 1 < ys.length; y++) {
      for (var x = 0; x + 1 < w; x++) {
        final a = y * w + x;
        idx.addAll([a, a + 1, a + w, a + 1, a + w + 1, a + w]);
      }
    }
    _idx = Uint16List.fromList(idx);
  }

  ImageShader _shader(Image i) => ImageShader(i, TileMode.clamp, TileMode.clamp, Matrix4Identity.storage, filterQuality: FilterQuality.medium);
  late final _skin = _shader(photo), _body = _shader(_cut ?? photo);

  /// Vẽ khung hình ở thời điểm [t] (0..1), phủ kín [out].
  void paint(Canvas c, Size out, MotionLook look, double t) {
    final k = _Now(t % 1, look), s = size;
    c.save();
    c.clipRect(Offset.zero & out);
    c.scale(out.width / s.width, out.height / s.height);

    void layer(double zoom, double shift, void Function() draw) {
      c.save();
      c.translate(_focus.dx + shift * s.width, _focus.dy);
      c.scale(zoom);
      c.translate(-_focus.dx, -_focus.dy);
      draw();
      c.restore();
    }

    // Người tiến gần nhanh hơn nền, nên tấm ảnh có chiều sâu.
    final cam = look.value(MotionTool.camera), base = 1 + .03 * cam;
    final plate = _plate;
    if (plate != null) layer(base + .03 * k.push, -.008 * k.pan, () => c.drawImage(plate, Offset.zero, Paint()));
    if (plate != null) paintFx(c, s, look.fx, look.fxAmount, t, front: false);
    layer(base + (plate == null ? .05 : .085) * k.push, plate == null ? 0 : .010 * k.pan, () {
      if (plate == null) c.drawImage(photo, Offset.zero, Paint());
      final to = Float32List.fromList(_from);
      for (final (i, a) in _actors.indexed) {
        final pulls = _pulls[i];
        for (var j = 0; j < pulls.length; j++) {
          if (pulls[j].still) continue;
          final d = a.move(Offset(_from[j * 2], _from[j * 2 + 1]), pulls[j], k);
          to[j * 2] += d.dx;
          to[j * 2 + 1] += d.dy;
        }
      }
      c.drawVertices(Vertices.raw(VertexMode.triangles, to, textureCoordinates: _from, indices: _idx), BlendMode.srcOver, Paint()..shader = _body);
      for (final (i, a) in _actors.indexed) {
        for (final lid in _lids[i]) {
          lid.paint(c, a, k, photo, _skin);
        }
      }
    });
    if (plate == null) paintFx(c, s, look.fx, look.fxAmount, t, front: false);
    paintFx(c, s, look.fx, look.fxAmount, t, front: true);
    c.restore();
  }

  Image render(MotionLook look, double t, {double scale = 1}) {
    final out = size * scale;
    return drawImage(Size(out.width.roundToDouble(), out.height.roundToDouble()), (c) => paint(c, out, look, t));
  }

  void dispose() {
    for (final s in [_skin, _body]) {
      s.dispose();
    }
    for (final i in [photo, _plate, _cut]) {
      i?.dispose();
    }
  }
}
