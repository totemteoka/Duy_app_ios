import 'package:material_ui/material_ui.dart';

/// Lưới 3x3 để vẽ mẫu khóa. Các điểm đánh số 0..8 từ trái sang phải, trên xuống dưới.
class PatternLock extends StatefulWidget {
  const PatternLock({
    super.key,
    required this.onCompleted,
    this.dotColor = Colors.white,
    this.lineColor = Colors.white,
    this.errorColor = Colors.redAccent,
    this.showError = false,
  });

  final void Function(List<int> pattern) onCompleted;
  final Color dotColor;
  final Color lineColor;
  final Color errorColor;
  final bool showError;

  @override
  State<PatternLock> createState() => _PatternLockState();
}

class _PatternLockState extends State<PatternLock> {
  final List<int> _selected = [];
  Offset? _finger;

  List<Offset> _centers(Size size) {
    final cell = size.width / 3;
    return [
      for (var r = 0; r < 3; r++)
        for (var c = 0; c < 3; c++) Offset(cell * c + cell / 2, cell * r + cell / 2),
    ];
  }

  void _hit(Offset pos, Size size) {
    final centers = _centers(size);
    final radius = size.width / 3 * 0.32;
    for (var i = 0; i < 9; i++) {
      if (_selected.contains(i)) continue;
      if ((centers[i] - pos).distance <= radius) {
        // Tự thêm điểm ở giữa khi vẽ vượt qua nó (giống Android).
        if (_selected.isNotEmpty) {
          final last = _selected.last;
          final mid = _middle(last, i);
          if (mid != null && !_selected.contains(mid)) _selected.add(mid);
        }
        _selected.add(i);
        break;
      }
    }
  }

  int? _middle(int a, int b) {
    final ar = a ~/ 3, ac = a % 3, br = b ~/ 3, bc = b % 3;
    if ((ar + br).isEven && (ac + bc).isEven) {
      final m = ((ar + br) ~/ 2) * 3 + (ac + bc) ~/ 2;
      return m == a || m == b ? null : m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxWidth);
        return GestureDetector(
          onPanStart: (d) => setState(() {
            _selected.clear();
            _finger = d.localPosition;
            _hit(d.localPosition, size);
          }),
          onPanUpdate: (d) => setState(() {
            _finger = d.localPosition;
            _hit(d.localPosition, size);
          }),
          onPanEnd: (_) {
            final result = List<int>.from(_selected);
            setState(() {
              _finger = null;
              _selected.clear();
            });
            if (result.isNotEmpty) widget.onCompleted(result);
          },
          child: CustomPaint(
            size: size,
            painter: _PatternPainter(
              centers: _centers(size),
              selected: _selected,
              finger: _finger,
              dotColor: widget.dotColor,
              lineColor: widget.showError ? widget.errorColor : widget.lineColor,
            ),
          ),
        );
      }),
    );
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter({
    required this.centers,
    required this.selected,
    required this.finger,
    required this.dotColor,
    required this.lineColor,
  });

  final List<Offset> centers;
  final List<int> selected;
  final Offset? finger;
  final Color dotColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    final line = Paint()
      ..color = lineColor.withValues(alpha: 0.8)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (selected.isNotEmpty) {
      final path = Path()..moveTo(centers[selected.first].dx, centers[selected.first].dy);
      for (final i in selected.skip(1)) {
        path.lineTo(centers[i].dx, centers[i].dy);
      }
      if (finger != null) path.lineTo(finger!.dx, finger!.dy);
      canvas.drawPath(path, line);
    }

    for (var i = 0; i < 9; i++) {
      final active = selected.contains(i);
      canvas.drawCircle(
        centers[i],
        cell * 0.28,
        Paint()
          ..color = dotColor.withValues(alpha: active ? 0.9 : 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(
        centers[i],
        active ? cell * 0.12 : cell * 0.07,
        Paint()..color = active ? lineColor : dotColor.withValues(alpha: 0.8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter old) => true;
}
