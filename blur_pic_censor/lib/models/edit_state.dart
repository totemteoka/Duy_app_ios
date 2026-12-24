import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Kiểu che. [isPro] là các kiểu chỉ có trong gói PRO.
enum EffectKind {
  blur('Blur'),
  pixel('Pixelate'),
  solid('Solid'),
  crystal('Crystal', isPro: true),
  hex('Honeycomb', isPro: true),
  dots('Dots', isPro: true),
  motion('Motion', isPro: true),
  glass('Glass', isPro: true),
  noise('Static', isPro: true);

  const EffectKind(this.label, {this.isPro = false});
  final String label;
  final bool isPro;

  /// Kiểu xóa hẳn nội dung bên dưới, không thể khôi phục.
  bool get destroysContent => this == solid || this == noise;
}

@immutable
class EffectSpec {
  const EffectSpec(this.kind, {this.level = 6, this.color = const Color(0xFF000000)});
  final EffectKind kind;

  /// Độ mạnh từ 1 đến 10.
  final int level;

  /// Chỉ dùng cho [EffectKind.solid].
  final Color color;

  static const minLevel = 1, maxLevel = 10;

  EffectSpec copyWith({EffectKind? kind, int? level, Color? color}) =>
      EffectSpec(kind ?? this.kind, level: level ?? this.level, color: color ?? this.color);

  @override
  bool operator ==(Object other) =>
      other is EffectSpec && other.kind == kind && other.level == level && other.color == color;
  @override
  int get hashCode => Object.hash(kind, level, color);
}

/// Phép đổi hình học khi xoay hoặc lật cả tấm ảnh.
@immutable
class DocMap {
  const DocMap.rotateCw(this.size) : isRotate = true;
  const DocMap.flipH(this.size) : isRotate = false;

  /// Kích thước ảnh *trước khi* đổi.
  final Size size;
  final bool isRotate;

  Offset point(Offset p) => isRotate ? Offset(size.height - p.dy, p.dx) : Offset(size.width - p.dx, p.dy);
  double angle(double a) => isRotate ? a + math.pi / 2 : -a;
  Rect rect(Rect r) => Rect.fromPoints(point(r.topLeft), point(r.bottomRight));
}

/// Mọi tọa độ tính theo điểm ảnh của tấm ảnh đang hiển thị (đã xoay/lật, chưa cắt).
@immutable
sealed class EditItem {
  const EditItem(this.id);
  final int id;
  EditItem mapped(DocMap m);

  static int _next = 1;
  static int newId() => _next++;
}

/// Nét cọ, nét tẩy ([fx] null) hoặc vùng khoanh tay ([filled]).
class StrokeItem extends EditItem {
  const StrokeItem(super.id,
      {required this.points, required this.width, this.fx, this.softness = 0, this.filled = false});
  final List<Offset> points;
  final double width;
  final EffectSpec? fx;

  /// 0 = viền sắc, 1 = viền mềm nhất.
  final double softness;
  final bool filled;

  Path get path {
    final p = Path();
    if (points.isEmpty) return p;
    p.moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) {
      p.lineTo(points.first.dx + 0.01, points.first.dy);
      return p;
    }
    // Nối qua trung điểm để nét cong mượt thay vì gấp khúc.
    for (var i = 1; i < points.length - 1; i++) {
      final mid = (points[i] + points[i + 1]) / 2;
      p.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
    p.lineTo(points.last.dx, points.last.dy);
    if (filled) p.close();
    return p;
  }

  @override
  StrokeItem mapped(DocMap m) => StrokeItem(id,
      points: points.map(m.point).toList(), width: width, fx: fx, softness: softness, filled: filled);
}

/// Vật thể có khung: kéo, đổi cỡ và xoay được.
sealed class BoxItem extends EditItem {
  const BoxItem(super.id, {required this.center, required this.size, this.angle = 0});
  final Offset center;
  final Size size;
  final double angle;

  Offset toLocal(Offset p) => rotate(p - center, -angle);
  Offset toDoc(Offset local) => center + rotate(local, angle);

  /// Bốn góc: trên-trái, trên-phải, dưới-phải, dưới-trái.
  List<Offset> get corners {
    final w = size.width / 2, h = size.height / 2;
    return [Offset(-w, -h), Offset(w, -h), Offset(w, h), Offset(-w, h)].map(toDoc).toList();
  }

  bool hit(Offset p, {double slop = 0}) {
    final l = toLocal(p);
    return l.dx.abs() <= size.width / 2 + slop && l.dy.abs() <= size.height / 2 + slop;
  }

  BoxItem withBox({Offset? center, Size? size, double? angle});

  @override
  BoxItem mapped(DocMap m) => withBox(center: m.point(center), angle: m.angle(angle));

  static Offset rotate(Offset v, double a) {
    final c = math.cos(a), s = math.sin(a);
    return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
  }
}

enum ShapeKind { oval, rect, heart }

class ShapeItem extends BoxItem {
  const ShapeItem(super.id,
      {required super.center, required super.size, super.angle, required this.kind, required this.fx, this.softness = 0});
  final ShapeKind kind;
  final EffectSpec fx;
  final double softness;

  /// Đường viền quanh gốc tọa độ, chưa xoay.
  Path get localPath {
    final r = Rect.fromCenter(center: Offset.zero, width: size.width, height: size.height);
    switch (kind) {
      case ShapeKind.oval:
        return Path()..addOval(r);
      case ShapeKind.rect:
        return Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide * 0.12)));
      case ShapeKind.heart:
        final w = size.width, h = size.height;
        return Path()
          ..moveTo(0, h * 0.5)
          ..cubicTo(-w * 0.75, -h * 0.02, -w * 0.45, -h * 0.72, 0, -h * 0.26)
          ..cubicTo(w * 0.45, -h * 0.72, w * 0.75, -h * 0.02, 0, h * 0.5)
          ..close();
    }
  }

  ShapeItem copyWith({ShapeKind? kind, EffectSpec? fx, double? softness}) => ShapeItem(id,
      center: center, size: size, angle: angle,
      kind: kind ?? this.kind, fx: fx ?? this.fx, softness: softness ?? this.softness);

  @override
  ShapeItem withBox({Offset? center, Size? size, double? angle}) => ShapeItem(id,
      center: center ?? this.center, size: size ?? this.size, angle: angle ?? this.angle,
      kind: kind, fx: fx, softness: softness);
}

enum StickerStyle { emoji, stamp, label }

class StickerItem extends BoxItem {
  const StickerItem(super.id,
      {required super.center, required super.size, super.angle,
      required this.text, required this.style, this.color = const Color(0xFFE53950)});
  final String text;
  final StickerStyle style;
  final Color color;

  StickerItem copyWith({Color? color, String? text}) => StickerItem(id,
      center: center, size: size, angle: angle, text: text ?? this.text, style: style, color: color ?? this.color);

  @override
  StickerItem withBox({Offset? center, Size? size, double? angle}) => StickerItem(id,
      center: center ?? this.center, size: size ?? this.size, angle: angle ?? this.angle,
      text: text, style: style, color: color);
}

/// full: che cả ảnh. subject: giữ người/vật chính. circle, band: giữ vùng tròn hoặc dải ngang.
enum FocusKind { full, circle, band, subject }

@immutable
class FocusFx {
  const FocusFx({required this.kind, required this.fx, required this.center, required this.radius, this.angle = 0});
  final FocusKind kind;
  final EffectSpec fx;
  final Offset center;
  final double radius;
  final double angle;

  FocusFx copyWith({FocusKind? kind, EffectSpec? fx, Offset? center, double? radius}) => FocusFx(
      kind: kind ?? this.kind, fx: fx ?? this.fx, center: center ?? this.center,
      radius: radius ?? this.radius, angle: angle);

  FocusFx mapped(DocMap m) =>
      FocusFx(kind: kind, fx: fx, center: m.point(center), radius: radius, angle: m.angle(angle));
}

/// Dòng chữ mờ lặp kín ảnh, để bản sao giấy tờ không dùng được vào việc khác.
@immutable
class Watermark {
  const Watermark(this.text, {this.size = 0.05, this.opacity = 0.35, this.color = const Color(0xFFE53950)});
  final String text;

  /// Cỡ chữ theo cạnh ngắn của ảnh.
  final double size;
  final double opacity;
  final Color color;

  Watermark copyWith({String? text, double? size, double? opacity, Color? color}) => Watermark(text ?? this.text,
      size: size ?? this.size, opacity: opacity ?? this.opacity, color: color ?? this.color);
}

/// Toàn bộ chỉnh sửa trên một tấm ảnh. Bất biến nên Undo chỉ là quay lại bản cũ.
@immutable
class EditState {
  const EditState({this.turns = 0, this.flip = false, this.crop, this.items = const [], this.focus, this.mark});

  /// Ảnh gốc được lật ngang ([flip]) trước, rồi xoay [turns] x 90° theo chiều kim đồng hồ.
  final int turns;
  final bool flip;
  final Rect? crop;
  final List<EditItem> items;
  final FocusFx? focus;
  final Watermark? mark;

  bool get isUntouched =>
      turns == 0 && !flip && crop == null && items.isEmpty && focus == null && mark == null;

  Size docSize(Size source) => turns.isOdd ? source.flipped : source;
  Rect content(Size source) => crop ?? (Offset.zero & docSize(source));

  EditState withItems(List<EditItem> v) =>
      EditState(turns: turns, flip: flip, crop: crop, items: List.unmodifiable(v), focus: focus, mark: mark);
  EditState withFocus(FocusFx? v) =>
      EditState(turns: turns, flip: flip, crop: crop, items: items, focus: v, mark: mark);
  EditState withCrop(Rect? v) =>
      EditState(turns: turns, flip: flip, crop: v, items: items, focus: focus, mark: mark);
  EditState withMark(Watermark? v) =>
      EditState(turns: turns, flip: flip, crop: crop, items: items, focus: focus, mark: v);

  EditState add(EditItem i) => withItems([...items, i]);
  EditState remove(int id) => withItems(items.where((i) => i.id != id).toList());
  EditState replace(EditItem n) => withItems([for (final i in items) i.id == n.id ? n : i]);

  EditState _mapped(DocMap m, {required int turns, required bool flip}) => EditState(
      turns: turns, flip: flip,
      crop: crop == null ? null : m.rect(crop!),
      items: List.unmodifiable(items.map((i) => i.mapped(m))),
      focus: focus?.mapped(m),
      mark: mark);

  EditState rotatedCw(Size source) =>
      _mapped(DocMap.rotateCw(docSize(source)), turns: (turns + 1) % 4, flip: flip);

  // Lật sau khi xoay t tương đương lật trước rồi xoay -t.
  EditState flippedH(Size source) =>
      _mapped(DocMap.flipH(docSize(source)), turns: (4 - turns) % 4, flip: !flip);

  /// Các hiệu ứng cần có sẵn ảnh để vẽ trạng thái này.
  Set<EffectSpec> get effects => {
        if (focus != null) focus!.fx,
        for (final i in items)
          if (i is ShapeItem) i.fx else if (i is StrokeItem && i.fx != null) i.fx!,
      };
}
