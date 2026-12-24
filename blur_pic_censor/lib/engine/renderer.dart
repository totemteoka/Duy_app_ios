import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../models/edit_state.dart';
import 'photo.dart';

/// Ma trận đưa điểm của ảnh gốc sang ảnh đang hiển thị (lật rồi xoay), kèm phóng [scale].
Float64List orientation(EditState s, Size src, [double scale = 1]) {
  final w = src.width, h = src.height;
  // x' = a.x + c.y + e ; y' = b.x + d.y + f
  var (a, b, c, d, e, f) = switch (s.turns) {
    1 => (0.0, 1.0, -1.0, 0.0, h, 0.0),
    2 => (-1.0, 0.0, 0.0, -1.0, w, h),
    3 => (0.0, -1.0, 1.0, 0.0, 0.0, w),
    _ => (1.0, 0.0, 0.0, 1.0, 0.0, 0.0),
  };
  if (s.flip) {
    e += a * w;
    f += b * w;
    a = -a;
    b = -b;
  }
  return Float64List(16)
    ..[0] = a * scale
    ..[1] = b * scale
    ..[4] = c * scale
    ..[5] = d * scale
    ..[10] = 1
    ..[12] = e
    ..[13] = f
    ..[15] = 1;
}

/// Đổi một điểm của ảnh gốc sang tọa độ ảnh đang hiển thị.
Offset sourceToDoc(EditState s, Size src, Offset p) {
  final m = orientation(s, src);
  return Offset(m[0] * p.dx + m[4] * p.dy + m[12], m[1] * p.dx + m[5] * p.dy + m[13]);
}

/// Vẽ ảnh kèm mọi chỉnh sửa, theo tọa độ ảnh. Xem trước và xuất file dùng chung hàm này.
void paintDocument(Canvas canvas, Photo photo, EditState s, {EditItem? draft}) {
  final doc = Offset.zero & s.docSize(photo.size);
  final base = _image(photo.image, orientation(s, photo.size), true);
  canvas.drawRect(doc, base);

  Paint? fill(EffectSpec fx) {
    if (fx.kind == EffectKind.solid) return Paint()..color = fx.color;
    final e = photo.effects.lookup(fx);
    return e == null ? null : _image(e.image, orientation(s, photo.size, e.scale), e.smooth);
  }

  final focus = s.focus;
  if (focus != null) {
    final p = fill(focus.fx);
    if (p != null) _paintFocus(canvas, doc, focus, p, photo, s);
  }

  final items = [...s.items, ?draft];
  for (final i in items) {
    switch (i) {
      case StrokeItem():
        final fx = i.fx;
        final p = fx == null ? base : fill(fx);
        if (p == null) continue;
        final blurBy = i.softness * i.width * (i.filled ? 0.25 : 0.3);
        _masked(canvas, i.path, p, blurBy, doc, strokeWidth: i.filled ? null : i.width - blurBy);
      case ShapeItem():
        final p = fill(i.fx);
        if (p == null) continue;
        final m = Matrix4.translationValues(i.center.dx, i.center.dy, 0)..rotateZ(i.angle);
        _masked(canvas, i.localPath.transform(m.storage), p, i.softness * i.size.shortestSide * 0.12, doc);
      case StickerItem():
        break;
    }
  }
  // Nhãn dán luôn nằm trên cùng, không bị nét cọ hay tẩy đè lên.
  for (final i in items) {
    if (i is StickerItem) paintSticker(canvas, i);
  }
  final mark = s.mark;
  if (mark != null) paintWatermark(canvas, s.content(photo.size), mark);
}

/// Lặp chữ nghiêng kín [area], các hàng so le để không cắt bỏ được phần nào còn sạch.
void paintWatermark(Canvas canvas, Rect area, Watermark m) {
  final font = area.shortestSide * m.size;
  final p = TextPainter(
    textDirection: TextDirection.ltr,
    maxLines: 1,
    text: TextSpan(
        text: m.text,
        style: TextStyle(
            fontSize: font, fontWeight: FontWeight.w800, letterSpacing: font * 0.04,
            color: m.color.withValues(alpha: m.opacity))),
  )..layout();
  final dx = p.width + font * 1.6, dy = p.height * 2.1;
  final reach = area.size.bottomRight(Offset.zero).distance / 2;
  canvas.save();
  canvas.clipRect(area);
  canvas.translate(area.center.dx, area.center.dy);
  canvas.rotate(-math.pi / 6);
  var row = 0;
  for (var y = -reach; y < reach; y += dy, row++) {
    for (var x = -reach - (row.isOdd ? dx / 2 : 0); x < reach; x += dx) {
      p.paint(canvas, Offset(x, y));
    }
  }
  canvas.restore();
  p.dispose();
}

Paint _image(ui.Image img, Float64List m, bool smooth) => Paint()
  ..shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, m,
      filterQuality: smooth ? FilterQuality.medium : FilterQuality.none);

/// Tô [path] bằng [paint]; viền mềm thì vẽ mặt nạ nhòe trước rồi mới đổ ảnh vào.
void _masked(Canvas canvas, Path path, Paint paint, double soft, Rect doc, {double? strokeWidth}) {
  Paint shaped(Paint p) => strokeWidth == null
      ? p
      : (p
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);
  if (soft < 0.5) {
    canvas.save();
    canvas.clipRect(doc);
    canvas.drawPath(path, shaped(Paint.from(paint)));
    canvas.restore();
    return;
  }
  final box = path.getBounds().inflate((strokeWidth ?? 0) / 2 + soft * 3).intersect(doc);
  if (box.isEmpty) return;
  _through(
      canvas,
      box,
      paint,
      () => canvas.drawPath(
          path,
          shaped(Paint()
            ..color = const Color(0xFFFFFFFF)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, soft))));
}

/// Đổ [fill] vào [box], chỉ giữ lại chỗ [mask] vẽ lên.
/// Mặt nạ phải là một lớp riêng: tô thẳng bằng srcIn thì ở tỉ lệ lẻ có GPU bỏ qua mặt nạ, che luôn cả khung.
void _through(Canvas canvas, Rect box, Paint fill, VoidCallback mask) {
  canvas.save();
  canvas.clipRect(box);
  canvas.saveLayer(box, Paint());
  canvas.drawRect(box, fill);
  canvas.saveLayer(box, Paint()..blendMode = BlendMode.dstIn);
  mask();
  canvas.restore();
  canvas.restore();
  canvas.restore();
}

void _paintFocus(Canvas canvas, Rect doc, FocusFx f, Paint fill, Photo photo, EditState s) {
  const clear = Color(0x00FFFFFF), full = Color(0xFFFFFFFF);
  Paint mask;
  switch (f.kind) {
    case FocusKind.full:
      canvas.drawRect(doc, fill);
      return;
    case FocusKind.circle:
      mask = Paint()
        ..shader = ui.Gradient.radial(f.center, f.radius * 1.35, const [clear, clear, full], const [0, 0.72, 1]);
    case FocusKind.band:
      final n = BoxItem.rotate(Offset(0, f.radius * 1.5), f.angle);
      mask = Paint()
        ..shader = ui.Gradient.linear(f.center - n, f.center + n, const [full, clear, clear, full],
            const [0, 0.2, 0.8, 1]);
    case FocusKind.subject:
      final m = photo.backgroundMask;
      if (m == null) return;
      mask = _image(m, orientation(s, photo.size, photo.size.width / m.width), true);
  }
  _through(canvas, doc, fill, () => canvas.drawRect(doc, mask));
}

const _font = 100.0;
const _pad = EdgeInsets.symmetric(horizontal: 34, vertical: 14);

TextPainter _text(String t, StickerStyle style, Color color) => TextPainter(
      textDirection: TextDirection.ltr,
      maxLines: 1,
      text: TextSpan(
        text: t,
        style: TextStyle(
          fontSize: _font,
          height: style == StickerStyle.emoji ? null : 1.1,
          fontWeight: style == StickerStyle.emoji ? FontWeight.normal : FontWeight.w900,
          letterSpacing: style == StickerStyle.stamp ? 5 : 0,
          color: switch (style) {
            StickerStyle.label => color.computeLuminance() > 0.5 ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
            _ => color,
          },
        ),
      ),
    )..layout();

/// Cỡ khung vừa khít chữ, với bề ngang [width].
Size stickerSize(String text, StickerStyle style, double width) {
  final p = _text(text, style, const Color(0xFF000000));
  final s = style == StickerStyle.emoji ? p.size : _pad.inflateSize(p.size);
  p.dispose();
  return s * (width / s.width);
}

void paintSticker(Canvas canvas, StickerItem i) {
  final p = _text(i.text, i.style, i.color);
  final emoji = i.style == StickerStyle.emoji;
  final full = emoji ? p.size : _pad.inflateSize(p.size);
  canvas.save();
  canvas.translate(i.center.dx, i.center.dy);
  canvas.rotate(i.angle);
  canvas.scale(i.size.width / full.width, i.size.height / full.height);
  canvas.translate(-full.width / 2, -full.height / 2);
  final box = RRect.fromRectAndRadius(Offset.zero & full, const Radius.circular(18));
  if (i.style == StickerStyle.label) canvas.drawRRect(box, Paint()..color = i.color);
  if (i.style == StickerStyle.stamp) {
    canvas.drawRRect(
        box.deflate(5),
        Paint()
          ..color = i.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10);
  }
  p.paint(canvas, emoji ? Offset.zero : _pad.topLeft);
  canvas.restore();
  p.dispose();
}

/// Dựng ảnh kết quả đã cắt, cạnh dài tối đa [maxSide].
Future<ui.Image> renderDocument(Photo photo, EditState s, {double maxSide = double.infinity}) async {
  await photo.effects.ensure(s.effects);
  final r = s.content(photo.size);
  final k = math.min(1.0, maxSide / r.longestSide);
  final w = math.max(1, (r.width * k).round()), h = math.max(1, (r.height * k).round());
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.clipRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
  c.scale(w / r.width, h / r.height);
  c.translate(-r.left, -r.top);
  paintDocument(c, photo, s);
  final pic = rec.endRecording();
  try {
    return await pic.toImage(w, h);
  } finally {
    pic.dispose();
  }
}
