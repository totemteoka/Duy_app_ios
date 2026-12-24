import 'dart:math' as math;
import 'dart:ui';

import '../engine/photo.dart';
import '../services/vision.dart';
import 'beauty_state.dart';
import 'face_mesh.dart';
import 'makeup.dart';
import 'warp.dart';

/// Dựng ảnh làm đẹp: da → trang điểm → nắn dáng → nước ảnh. Chạy bằng GPU, ngay trên máy.
class BeautyEngine {
  BeautyEngine._(this._smooth, this._spots, this._skin, this._grade);
  final FragmentProgram _smooth, _spots, _skin, _grade;
  static BeautyEngine? _one;

  static Future<BeautyEngine> load() async => _one ??= BeautyEngine._(
      await FragmentProgram.fromAsset('shaders/smooth.frag'),
      await FragmentProgram.fromAsset('shaders/spots.frag'),
      await FragmentProgram.fromAsset('shaders/skin.frag'),
      await FragmentProgram.fromAsset('shaders/grade.frag'));

  static Future<List<BeautyFace>> findFaces(Photo photo) async {
    final meshes = await Vision.instance.meshes(photo);
    if (meshes.isEmpty) return const [];
    final small = scaleImage(photo.image, 2048);
    try {
      final px = (await small.toByteData())!.buffer.asUint8List();
      return [for (final m in meshes) if (m.length >= 468) BeautyFace.measure(m, px, small.width, small.height)];
    } finally {
      small.dispose();
    }
  }

  /// Bước da của mọi khuôn mặt. Trả về ảnh mới, nơi gọi phải tự giải phóng.
  /// [people] có độ đục = mức thuộc về nền (null nếu không tách được người).
  Image skin(Image src, List<BeautyFace> faces, BeautyState s, Image? people) {
    var img = src.clone();
    final size = Size(src.width.toDouble(), src.height.toDouble());
    for (final (i, face) in faces.indexed) {
      final e = s.face(i);
      double k(BeautyTool t) => e.value(t);
      const used = [
        BeautyTool.smooth, BeautyTool.spots, BeautyTool.bright, BeautyTool.tone, BeautyTool.tan, BeautyTool.matte, //
        BeautyTool.glow, BeautyTool.circles, BeautyTool.teeth, BeautyTool.eyeBright,
      ];
      if (used.every((t) => k(t) == 0)) continue;
      // Không tách được người thì chỉ da mặt đổi: làm trong vùng mặt cho nhanh, rồi dán lại.
      final box = people == null ? _area(face.at(size), size) : Offset.zero & size;
      if (box.isEmpty) continue;
      final part = people == null ? _cut(img, box) : img.clone();
      final partSize = box.size;
      final g = face.at(size).within(box, partSize);
      // Làm mịn trên bản thu nhỏ theo cỡ mặt, nên bản xem thử và bản lưu cho cùng kết quả.
      final low = scaleImage(part, partSize.longestSide * math.min(1, 340 / g.unit));
      final lowSize = Size(low.width.toDouble(), low.height.toDouble());
      var full = low.clone();
      for (final (mode, dir) in const [(0.0, Offset(1.6, 0)), (0.0, Offset(0, 1.6)), (1.0, Offset(1.6, 0)), (1.0, Offset(0, 1.6))]) {
        full = _swap(full, _pass(lowSize, _spots, [lowSize.width, lowSize.height, dir.dx, dir.dy, mode, 1], [full, full]));
      }
      final clean = _pass(lowSize, _spots, [lowSize.width, lowSize.height, 0, 0, 2, math.max(k(BeautyTool.spots), k(BeautyTool.smooth) * .5)], [low, full]);
      var soft = clean.clone();
      for (final (step, range) in const [(1.5, .16), (1.0, .10)]) {
        for (final dir in [Offset(step, 0), Offset(0, step)]) {
          soft = _swap(soft, _pass(lowSize, _smooth, [lowSize.width, lowSize.height, dir.dx, dir.dy, range], [soft]));
        }
      }
      final masks = _masks(face.at(size).within(box, lowSize), lowSize, people);
      final c = g.center;
      final done = _pass(partSize, _skin, [
        partSize.width, partSize.height, c.dx, c.dy, g.unit, face.skin.r, face.skin.g, face.skin.b,
        for (final t in used) k(t),
      ], [part, low, soft, masks.$1, masks.$2, clean, full]);
      img = _swap(img, people == null ? _paste(img, done, box) : done.clone());
      for (final x in [part, done, low, soft, masks.$1, masks.$2, clean, full]) {
        x.dispose();
      }
    }
    return img;
  }

  /// Vùng có thể đổi khi làm da và trang điểm, chừa lề cho các bước làm mờ lấy mẫu ra ngoài mặt.
  static Rect _area(FaceGeo g, Size size) {
    final r = g.oval.getBounds().inflate(g.unit * .2).intersect(Offset.zero & size);
    if (r.width < 2 || r.height < 2) return Rect.zero;
    return Rect.fromLTRB(r.left.floorToDouble(), r.top.floorToDouble(), r.right.ceilToDouble(), r.bottom.ceilToDouble());
  }

  static Image _cut(Image img, Rect box) => drawImage(box.size, (c) => c.drawImage(img, -box.topLeft, Paint()));

  static Image _paste(Image img, Image part, Rect box) =>
      drawImage(Size(img.width.toDouble(), img.height.toDouble()), (c) {
        c.drawImage(img, Offset.zero, Paint());
        c.drawImage(part, box.topLeft, Paint());
      });

  static Image _swap(Image old, Image next) {
    old.dispose();
    return next;
  }

  static Image _pass(Size size, FragmentProgram program, List<double> values, List<Image> images) {
    final f = program.fragmentShader();
    for (final (i, v) in values.indexed) {
      f.setFloat(i, v);
    }
    for (final (i, m) in images.indexed) {
      f.setImageSampler(i, m, filterQuality: FilterQuality.low);
    }
    final out = drawImage(size, (c) => c.drawRect(Offset.zero & size, Paint()..shader = f));
    f.dispose();
    return out;
  }

  static (Image, Image) _masks(FaceGeo g, Size size, Image? people) {
    final n = g.unit;
    Paint fill(int color, double blur, [BlendMode mode = BlendMode.srcOver]) => Paint()
      ..color = Color(color)
      ..blendMode = mode
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(.3, blur * n));
    final a = drawImage(size, (c) {
      c.drawColor(const Color(0xFF000000), BlendMode.src);
      // Lưới dừng ở chân tóc; nới lên trán một chút, tóc sẽ được loại theo màu.
      c.drawPath(g.oval, fill(0xFFFF0000, .022));
      c.drawPath(join([
        g.brow(browTopL, browLowL), g.brow(browTopR, browLowR),
        for (final i in const [97, 326]) Path()..addOval(Rect.fromCircle(center: g.p[i], radius: n * .02)),
      ]), fill(0xFF000000, .012));
      c.drawPath(g.eyes, fill(0xFF000000, .014));
      c.drawPath(smooth(g.all(lipsOut)), fill(0xFF000000, .010));
      c.drawPath(g.mouth, fill(0xFF00FF00, .004, BlendMode.plus));
      final lids = <Path>[];
      for (final l in const [lowerL, lowerR]) {
        final lid = g.all(l);
        lids.add(smooth([
          for (final q in lid) q + g.v * (n * .018),
          for (final (i, q) in lid.indexed.toList().reversed)
            q + g.v * (n * (.045 + .055 * math.sin(math.pi * i / (lid.length - 1)))),
        ]));
      }
      c.drawPath(join(lids), fill(0xFF0000FF, .014, BlendMode.plus));
    });
    final b = drawImage(size, (c) {
      c.drawColor(people == null ? const Color(0xFF000000) : const Color(0xFF00FF00), BlendMode.src);
      if (people != null) {
        c.drawImageRect(people, _whole(people), Offset.zero & size, Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = const ColorFilter.mode(Color(0xFF000000), BlendMode.srcIn));
      }
      c.drawPath(g.eyes, fill(0xFFFF0000, .005, BlendMode.plus));
    });
    return (a, b);
  }

  /// Trang điểm rồi nắn dáng trên ảnh đã làm da.
  Image shape(Image src, List<BeautyFace> faces, BeautyState s) {
    final size = Size(src.width.toDouble(), src.height.toDouble());
    final geo = [for (final f in faces) f.at(size)];
    // Mỗi lớp màu phải đọc lại những gì đã vẽ, nên vẽ trên tấm nhỏ quanh mặt nhanh hơn nhiều so với trên cả ảnh.
    var made = src.clone();
    for (final (i, g) in geo.indexed) {
      final box = _area(g, size);
      if (box.isEmpty || !hasMakeup(s.face(i))) continue;
      final part = drawImage(box.size, (c) {
        c.translate(-box.left, -box.top);
        c.drawImage(made, Offset.zero, Paint());
        paintMakeup(c, g, s.face(i));
      });
      made = _swap(made, _paste(made, part, box));
      part.dispose();
    }
    final warps = [for (final (i, g) in geo.indexed) FaceWarp(g, s.face(i))];
    if (warps.every((w) => w.isEmpty)) return made;
    return _swap(made, drawImage(size, (c) => paintWarped(c, made, warps)));
  }

  /// Chuẩn bị nước ảnh cho [src]. Vẽ lại nhanh khi chỉ đổi thanh kéo.
  GradeInput prepare(Image src, List<BeautyFace> faces, Image? people) {
    final size = Size(src.width.toDouble(), src.height.toDouble());
    final small = scaleImage(src, 640);
    Image blur(double sigma) => drawImage(Size(small.width.toDouble(), small.height.toDouble()), (c) => c.drawImage(
        small, Offset.zero, Paint()..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp)));
    final near = blur(2), wide = blur(18);
    final back = drawImage(Size(small.width.toDouble(), small.height.toDouble()), (c) {
      if (people == null) return;
      final r = Rect.fromLTWH(0, 0, small.width.toDouble(), small.height.toDouble());
      // Bỏ người ra trước rồi mới làm mờ, nếu không quanh người sẽ có quầng màu áo, màu da.
      c.saveLayer(r, Paint()..imageFilter = ImageFilter.blur(sigmaX: 9, sigmaY: 9, tileMode: TileMode.decal));
      c.drawImage(small, Offset.zero, Paint());
      c.drawImageRect(people, _whole(people), r, Paint()
        ..blendMode = BlendMode.dstIn
        ..filterQuality = FilterQuality.medium);
      c.restore();
    });
    final phone = people == null ? back : _swap(back, _solidBack(back, people));
    small.dispose();
    final g = faces.firstOrNull?.at(size);
    return GradeInput(this, src, near, wide, phone, g?.center ?? size.center(Offset.zero), g?.unit ?? size.shortestSide * .4);
  }

  /// Phủ kín chỗ trống do bỏ người ra, rồi cắt lại theo mặt nạ nền.
  static Image _solidBack(Image back, Image people) {
    final size = Size(back.width.toDouble(), back.height.toDouble());
    return drawImage(size, (c) {
      final r = Offset.zero & size;
      c.saveLayer(r, Paint());
      for (var i = 0; i < 6; i++) {
        c.drawImage(back, Offset.zero, Paint()); // vẽ chồng để phần nửa trong suốt thành đặc
      }
      c.drawImageRect(people, _whole(people), r, Paint()
        ..blendMode = BlendMode.dstIn
        ..filterQuality = FilterQuality.medium);
      c.restore();
    });
  }

  /// Làm trọn các bước, dùng khi lưu.
  Image render(Image src, List<BeautyFace> faces, BeautyState s, Image? people) {
    final a = skin(src, faces, s, people);
    final b = _swap(a, shape(a, faces, s));
    if (s.photo.isEmpty) return b;
    final input = prepare(b, faces, people);
    final out = drawImage(Size(b.width.toDouble(), b.height.toDouble()),
        (c) => input.paint(c, Size(b.width.toDouble(), b.height.toDouble()), s.photo));
    input.dispose();
    b.dispose();
    return out;
  }
}

/// Ảnh cùng các bản làm mờ mà bước nước ảnh cần.
class GradeInput {
  /// Thứ tự số gửi vào shader phải khớp shaders/grade.frag; PhotoTool xếp theo đúng thứ tự đó.
  GradeInput(this._engine, this.image, this._near, this._wide, this._back, this._face, this._unit);
  final BeautyEngine _engine;
  final Image image, _near, _wide, _back;
  final Offset _face;
  final double _unit;
  FragmentShader? _shader;

  void paint(Canvas canvas, Size size, PhotoLook p) {
    final k = size.width / image.width;
    if (p.isEmpty) {
      canvas.drawImageRect(image, _whole(image), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
      return;
    }
    final f = _shader ??= _engine._grade.fragmentShader();
    final (dark, hot) = (p.filter?.dark ?? (0.0, 0.0, 0.0), p.filter?.hot ?? (0.0, 0.0, 0.0));
    final v = [
      size.width, size.height, for (final t in PhotoTool.values) p.value(t), //
      _face.dx * k, _face.dy * k, _unit * k,
      dark.$1 * p.amount, dark.$2 * p.amount, dark.$3 * p.amount,
      hot.$1 * p.amount, hot.$2 * p.amount, hot.$3 * p.amount, size.longestSide / 1100,
    ];
    for (final (i, x) in v.indexed) {
      f.setFloat(i, x);
    }
    for (final (i, m) in [image, _near, _wide, _back].indexed) {
      f.setImageSampler(i, m, filterQuality: FilterQuality.low);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = f);
  }

  void dispose() {
    _shader?.dispose();
    for (final i in [_near, _wide, _back]) {
      i.dispose();
    }
  }
}

Rect _whole(Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());

Image drawImage(Size size, void Function(Canvas c) draw) {
  final rec = PictureRecorder();
  final c = Canvas(rec);
  c.clipRect(Offset.zero & size);
  draw(c);
  final pic = rec.endRecording();
  try {
    return pic.toImageSync(size.width.round(), size.height.round());
  } finally {
    pic.dispose();
  }
}

/// Bản thu nhỏ có cạnh dài không quá [side].
Image scaleImage(Image i, double side) {
  final k = side / math.max(i.width, i.height);
  if (k >= 1) return i.clone();
  final size = Size(math.max(1, (i.width * k).roundToDouble()), math.max(1, (i.height * k).roundToDouble()));
  return drawImage(size, (c) => c.drawImageRect(i, _whole(i), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium));
}
