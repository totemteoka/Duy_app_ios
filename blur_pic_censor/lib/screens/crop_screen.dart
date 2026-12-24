import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/photo.dart';
import '../engine/renderer.dart';
import '../models/edit_state.dart';
import '../theme.dart';
import '../widgets/effect_panel.dart';

/// Cắt, xoay và lật ảnh. Trả về [EditState] mới.
class CropScreen extends StatefulWidget {
  const CropScreen({super.key, required this.photo, required this.state});
  final Photo photo;
  final EditState state;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  late EditState _s = widget.state;
  late Rect _r = _s.content(widget.photo.size);
  double? _ratio; // rộng / cao; null = tự do
  Size _view = Size.zero;
  (int, int)? _edge; // cạnh đang kéo: -1 trái/trên, 1 phải/dưới, 0 không; (0,0) = kéo cả khung

  Size get _doc => _s.docSize(widget.photo.size);
  double get _scale => math.min((_view.width - 48) / _doc.width, (_view.height - 48) / _doc.height);
  Offset get _origin => _view.center(Offset.zero) - Offset(_doc.width, _doc.height) * (_scale / 2);
  double get _min => _doc.shortestSide * 0.05;

  void _turn(EditState Function(EditState) f) => setState(() {
        _s = f(_s.withCrop(_r));
        _r = _s.crop!;
        if (_ratio != null) _setRatio(_ratio);
      });

  void _setRatio(double? ratio) => setState(() {
        _ratio = ratio;
        if (ratio == null) return;
        // Khung lớn nhất đúng tỉ lệ, giữ tâm cũ nhưng không tràn ra ngoài.
        final w = math.min(_doc.width, _doc.height * ratio), h = w / ratio;
        final c = _r.center;
        _r = Rect.fromLTWH(
            (c.dx - w / 2).clamp(0, _doc.width - w), (c.dy - h / 2).clamp(0, _doc.height - h), w, h);
      });

  void _panStart(DragStartDetails d) {
    final p = (d.localPosition - _origin) / _scale;
    final slop = 28 / _scale;
    int side(double v, double lo, double hi) =>
        (v - lo).abs() < slop && (v - lo).abs() <= (v - hi).abs() ? -1 : ((v - hi).abs() < slop ? 1 : 0);
    if (!_r.inflate(slop).contains(p)) return;
    var e = (side(p.dx, _r.left, _r.right), side(p.dy, _r.top, _r.bottom));
    // Có tỉ lệ cố định thì chỉ kéo góc.
    if (_ratio != null && (e.$1 == 0) != (e.$2 == 0)) e = (e.$1 == 0 ? 1 : e.$1, e.$2 == 0 ? 1 : e.$2);
    _edge = e;
  }

  void _pan(DragUpdateDetails d) {
    final e = _edge;
    if (e == null) return;
    final v = d.delta / _scale;
    setState(() {
      if (e == (0, 0)) {
        _r = _r.shift(Offset(v.dx.clamp(-_r.left, _doc.width - _r.right), v.dy.clamp(-_r.top, _doc.height - _r.bottom)));
        return;
      }
      var l = _r.left, t = _r.top, r = _r.right, b = _r.bottom;
      if (e.$1 < 0) l = (l + v.dx).clamp(0, r - _min);
      if (e.$1 > 0) r = (r + v.dx).clamp(l + _min, _doc.width);
      if (e.$2 < 0) t = (t + v.dy).clamp(0, b - _min);
      if (e.$2 > 0) b = (b + v.dy).clamp(t + _min, _doc.height);
      final k = _ratio;
      if (k != null) {
        final maxH = e.$2 < 0 ? b : _doc.height - t;
        final w = math.min(r - l, maxH * k), h = w / k;
        if (e.$1 < 0) {
          l = r - w;
        } else {
          r = l + w;
        }
        if (e.$2 < 0) {
          t = b - h;
        } else {
          b = t + h;
        }
      }
      _r = Rect.fromLTRB(l, t, r, b);
    });
  }

  void _done() {
    final all = Offset.zero & _doc;
    final whole = (_r.width - all.width).abs() < 1 && (_r.height - all.height).abs() < 1;
    Navigator.pop(context, _s.withCrop(whole ? null : _r));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(
              tooltip: 'Cancel', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
          title: const Text('Crop & Rotate'),
          actions: [
            Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(onPressed: _done, child: const Text('Done'))),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                _view = box.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onPanStart: _panStart,
                  onPanUpdate: _pan,
                  onPanEnd: (_) => _edge = null,
                  child: ListenableBuilder(
                    listenable: widget.photo.effects,
                    builder: (context, _) => CustomPaint(
                        size: Size.infinite, painter: _CropPainter(widget.photo, _s, _r, _origin, _scale)),
                  ),
                );
              }),
            ),
            Container(
              color: AppColors.panel,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(children: [
                ScrollRow([
                  PickTile(
                      icon: Icons.rotate_right, label: 'Rotate',
                      onTap: () => _turn((s) => s.rotatedCw(widget.photo.size))),
                  PickTile(
                      icon: Icons.flip, label: 'Flip', onTap: () => _turn((s) => s.flippedH(widget.photo.size))),
                  PickTile(
                      icon: Icons.restart_alt, label: 'Reset',
                      onTap: () => setState(() {
                            _ratio = null;
                            _r = Offset.zero & _doc;
                          })),
                ]),
                const SizedBox(height: 10),
                ScrollRow([
                  for (final (label, k) in const [
                    ('Free', null), ('1:1', 1.0), ('4:5', 4 / 5), ('3:4', 3 / 4), ('4:3', 4 / 3), ('9:16', 9 / 16), ('16:9', 16 / 9),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                          label: Text(label), selected: _ratio == k, onSelected: (_) => _setRatio(k)),
                    ),
                ]),
              ]),
            ),
          ]),
        ),
      );
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.photo, this.state, this.crop, this.origin, this.scale);
  final Photo photo;
  final EditState state;
  final Rect crop;
  final Offset origin;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);
    canvas.clipRect(Offset.zero & state.docSize(photo.size));
    paintDocument(canvas, photo, state);
    canvas.restore();

    final r = Rect.fromPoints(crop.topLeft * scale + origin, crop.bottomRight * scale + origin);
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRect(r),
        Paint()..color = const Color(0xB0150E17));
    final thin = Paint()..color = Colors.white54;
    for (var i = 1; i < 3; i++) {
      final x = r.left + r.width * i / 3, y = r.top + r.height * i / 3;
      canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), thin);
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), thin);
    }
    canvas.drawRect(r, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);
    final bold = Paint()..color = Colors.white..strokeWidth = 4..strokeCap = StrokeCap.round;
    for (final (c, dx, dy) in [(r.topLeft, 1.0, 1.0), (r.topRight, -1.0, 1.0), (r.bottomLeft, 1.0, -1.0), (r.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(c, c + Offset(20 * dx, 0), bold);
      canvas.drawLine(c, c + Offset(0, 20 * dy), bold);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) => true;
}
