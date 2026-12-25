import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Một cuộn phim: ma trận màu (4x5 như ColorFilter.matrix) và lớp phủ.
class Look {
  const Look(this.name, this.matrix, {this.vignette = .35, this.leak, this.lines = false});
  final String name;
  final List<double> matrix;
  final double vignette;

  /// Màu vệt nắng lọt vào phim. null là không có.
  final Color? leak;
  final bool lines;

  /// Để nguyên màu, dùng khi xem album.
  static const plain = Look('No film', [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0], vignette: 0);

  /// Xem trước chế độ tranh; nét mực và mảng màu do painter.dart vẽ sau khi chụp.
  static const painted = Look('Painting', [1.3, 0, -.06, 0, 4, 0, 1.24, -.04, 0, 0, -.06, 0, 1.12, 0, -4, 0, 0, 0, 1, 0], vignette: 0);

  static const all = [
    Look('Summer 88', [1.14, .06, 0, 0, 10, .02, 1.04, 0, 0, 6, 0, .04, .84, 0, 4, 0, 0, 0, 1, 0], leak: Color(0xFFFF8A3D)),
    Look('Storybook', [1.22, .02, -.08, 0, 2, -.04, 1.2, -.02, 0, 2, -.08, .02, 1.16, 0, 10, 0, 0, 0, 1, 0], vignette: .2),
    Look('Golden hour', [1.2, .12, 0, 0, 16, .06, .98, 0, 0, 2, 0, .02, .66, 0, 0, 0, 0, 0, 1, 0], leak: Color(0xFFFFC13D)),
    Look('Pool blue', [.88, .02, .04, 0, 0, 0, 1.06, .06, 0, 8, 0, .08, 1.14, 0, 18, 0, 0, 0, 1, 0], vignette: .3),
    Look('Home tape', [.82, .14, .04, 0, 16, .06, .86, .06, 0, 14, .06, .16, .74, 0, 22, 0, 0, 0, 1, 0], lines: true),
    Look('Old TV', [.3, .6, .12, 0, 8, .28, .58, .12, 0, 6, .24, .52, .12, 0, 2, 0, 0, 0, 1, 0], vignette: .55, lines: true),
  ];
}

/// Ngày giờ kiểu máy quay cũ.
String stampText(DateTime t) {
  const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
  String two(int n) => '$n'.padLeft(2, '0');
  return '${months[t.month - 1]} ${two(t.day)} ${t.year}   ${two(t.hour)}:${two(t.minute)}';
}

/// Lớp phủ dùng chung cho hình xem trước, ảnh và video, nên thấy sao thì chụp ra vậy.
class FilmOverlay extends CustomPainter {
  const FilmOverlay(this.look, this.stamp);
  final Look look;
  final String? stamp;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final u = size.height / 100;
    if (look.leak case final c?) {
      canvas.drawRect(
          r,
          Paint()
            ..shader = ui.Gradient.radial(Offset(size.width * 1.02, size.height * .1), size.height * .8,
                [c.withValues(alpha: .38), c.withValues(alpha: .1), c.withValues(alpha: 0)], const [0, .5, 1]));
    }
    if (look.lines) {
      final p = Paint()
        ..color = const Color(0x1A000000)
        ..strokeWidth = u * .28;
      for (var y = 0.0; y < size.height; y += u * .8) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      }
    }
    canvas.drawRect(
        r,
        Paint()
          ..shader = ui.Gradient.radial(r.center, size.longestSide * .68,
              [const Color(0x00180A18), const Color(0x00180A18), const Color(0xFF180A18).withValues(alpha: look.vignette)], const [0, .55, 1]));
    if (stamp case final s?) {
      final t = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
              text: s,
              style: TextStyle(
                  color: const Color(0xFFFFB03A),
                  fontSize: u * 5.4,
                  fontWeight: FontWeight.w700,
                  letterSpacing: u * .45,
                  shadows: [Shadow(color: const Color(0xE6701400), blurRadius: u * .5), Shadow(color: const Color(0xCC701400), blurRadius: u * 1.8)])))
        ..layout();
      t.paint(canvas, Offset(size.width - t.width - u * 5.5, size.height - t.height - u * 5));
      t.dispose();
    }
  }

  @override
  bool shouldRepaint(FilmOverlay old) => old.look != look || old.stamp != stamp;
}

/// Hạt phim cho ảnh.
void paintGrain(Canvas canvas, Size size) {
  final rnd = Random(3), u = size.height / 720;
  for (final (color, n) in [(const Color(0x16FFFFFF), 9000), (const Color(0x1C000000), 9000)]) {
    canvas.drawPoints(
        ui.PointMode.points,
        [for (var i = 0; i < n; i++) Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height)],
        Paint()
          ..color = color
          ..strokeWidth = 1.6 * u);
  }
}
