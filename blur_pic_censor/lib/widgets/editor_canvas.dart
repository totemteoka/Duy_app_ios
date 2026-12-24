import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/editor_controller.dart';
import '../engine/photo.dart';
import '../engine/renderer.dart';
import '../models/edit_state.dart';
import '../theme.dart';

/// Vùng ảnh: một ngón để sửa, hai ngón để phóng to và di chuyển.
class EditorCanvas extends StatefulWidget {
  const EditorCanvas({super.key, required this.controller, this.showOriginal = false});
  final EditorController controller;
  final bool showOriginal;

  @override
  State<EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends State<EditorCanvas> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  Size _view = Size.zero;
  bool _pinching = false, _dragging = false;
  double _zoomStart = 1;
  Offset _lastFocal = Offset.zero;

  EditorController get _c => widget.controller;
  Rect get _content => _c.state.content(_c.photo.size);

  double get _fit {
    final r = _content;
    const pad = 32.0;
    return math.min((_view.width - pad) / r.width, (_view.height - pad) / r.height).clamp(0.001, 100);
  }

  double get _scale => _fit * _zoom;
  Offset get _origin => _view.center(_pan) - Offset(_content.width, _content.height) * (_scale / 2);
  Offset _toDoc(Offset p) => (p - _origin) / _scale + _content.topLeft;

  void _start(ScaleStartDetails d) {
    if (d.pointerCount > 1) {
      if (_dragging) _c.dragCancel();
      _dragging = false;
      _pinching = true;
      _zoomStart = _zoom;
      _lastFocal = d.localFocalPoint;
    } else if (!_pinching) {
      _dragging = true;
      _c.dragStart(_toDoc(d.localFocalPoint), _scale);
    }
  }

  void _update(ScaleUpdateDetails d) {
    if (_dragging) return _c.dragUpdate(_toDoc(d.localFocalPoint), _scale);
    if (!_pinching || d.pointerCount < 2) return;
    setState(() {
      final next = (_zoomStart * d.scale).clamp(1.0, 12.0);
      // Giữ nguyên điểm ảnh nằm giữa hai ngón tay.
      final c = _view.center(Offset.zero);
      _pan = d.localFocalPoint - c - (_lastFocal - c - _pan) * (next / _zoom);
      _lastFocal = d.localFocalPoint;
      _zoom = next;
      final limit = Offset(_content.width, _content.height) * (_scale / 2);
      _pan = Offset(_pan.dx.clamp(-limit.dx, limit.dx), _pan.dy.clamp(-limit.dy, limit.dy));
      if (_zoom == 1) _pan = Offset.zero;
    });
  }

  void _end(ScaleEndDetails d) {
    if (_dragging) _c.dragEnd(_scale);
    _dragging = false;
    // Còn một ngón trên màn hình thì chưa vẽ, tránh quệt nhầm khi vừa phóng to xong.
    if (d.pointerCount == 0) _pinching = false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _view = box.biggest;
        return Stack(fit: StackFit.expand, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: (d) => _c.tap(_toDoc(d.localPosition), _scale),
            onScaleStart: _start,
            onScaleUpdate: _update,
            onScaleEnd: _end,
            child: ListenableBuilder(
              listenable: Listenable.merge([_c, _c.photo.effects]),
              builder: (context, _) => ClipRect(
                child: CustomPaint(
                  painter: _CanvasPainter(_c, _c.photo, _content, _origin, _scale, widget.showOriginal),
                ),
              ),
            ),
          ),
          if (_zoom > 1.01)
            Positioned(
              right: 10,
              bottom: 10,
              child: ActionChip(
                avatar: const Icon(Icons.fit_screen, size: 16),
                label: Text('${(_zoom * 100).round()}%'),
                onPressed: () => setState(() {
                  _zoom = 1;
                  _pan = Offset.zero;
                }),
              ),
            ),
        ]);
      });
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.c, this.photo, this.content, this.origin, this.scale, this.original);
  final EditorController c;
  final Photo photo;
  final Rect content;
  final Offset origin;
  final double scale;
  final bool original;

  Offset _screen(Offset doc) => (doc - content.topLeft) * scale + origin;

  @override
  void paint(Canvas canvas, Size size) {
    void document(double s, Offset at) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(s);
      canvas.translate(-content.left, -content.top);
      canvas.clipRect(content);
      if (original) {
        paintDocument(canvas, photo, EditState(turns: c.state.turns, flip: c.state.flip));
      } else {
        paintDocument(canvas, photo, c.state, draft: c.draft);
      }
      canvas.restore();
    }

    document(scale, origin);
    if (original) return;

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white;
    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = Colors.black38;

    final sel = c.selected;
    if (sel is BoxItem) {
      final box = Path()..addPolygon(sel.corners.map(_screen).toList(), true);
      canvas.drawPath(box, shadow);
      canvas.drawPath(box, line);
      const icons = [Icons.close, Icons.rotate_right, Icons.open_in_full];
      final at = EditorController.handles(sel);
      for (var i = 0; i < 3; i++) {
        _handle(canvas, _screen(at[i]), icons[i], i == 0 ? const Color(0xFFE53950) : Colors.white);
      }
    }

    final f = c.state.focus;
    if (c.tool == Tool.background && f != null) {
      if (f.kind == FocusKind.circle) {
        canvas.drawCircle(_screen(f.center), f.radius * scale, shadow);
        canvas.drawCircle(_screen(f.center), f.radius * scale, line);
      } else if (f.kind == FocusKind.band) {
        final n = BoxItem.rotate(Offset(0, f.radius), f.angle), t = BoxItem.rotate(const Offset(9999, 0), f.angle);
        for (final k in [f.center - n, f.center + n]) {
          canvas.drawLine(_screen(k) - t, _screen(k) + t, shadow);
          canvas.drawLine(_screen(k) - t, _screen(k) + t, line);
        }
      }
    }

    // Kính lúp: ngón tay che mất chỗ đang sửa nên hiện chỗ đó ở góc màn hình.
    final finger = c.finger;
    if (finger != null) {
      const r = 58.0;
      final p = _screen(finger);
      final left = !(p.dx < size.width / 2 && p.dy < size.height / 2);
      final m = Offset(left ? r + 12 : size.width - r - 12, r + 12);
      final k = scale * 1.6;
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: m, radius: r)));
      canvas.drawColor(AppColors.bg, BlendMode.src);
      document(k, m - (finger - content.topLeft) * k);
      canvas.restore();
      canvas.drawCircle(m, r, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3);
      final d = c.draft;
      if (d is StrokeItem && !d.filled) {
        canvas.drawCircle(m, d.width * k / 2, line);
      } else {
        canvas.drawCircle(m, 3, Paint()..color = Colors.white);
      }
    }
  }

  void _handle(Canvas canvas, Offset at, IconData icon, Color bg) {
    canvas.drawCircle(at, 14.5, Paint()..color = Colors.black38);
    canvas.drawCircle(at, 13, Paint()..color = bg);
    final p = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
                fontFamily: icon.fontFamily,
                package: icon.fontPackage,
                fontSize: 16,
                color: bg == Colors.white ? Colors.black87 : Colors.white)))
      ..layout();
    p.paint(canvas, at - p.size.center(Offset.zero));
    p.dispose();
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => true;
}
