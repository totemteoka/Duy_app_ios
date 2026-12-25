import 'package:material_ui/material_ui.dart';

import 'style.dart';

/// Tấm tiêu đề viết tay ở đầu phim. Vẽ được cả lên màn hình lẫn vào phim.
class TitleCard extends CustomPainter {
  const TitleCard(this.title, this.when);
  final String title, when;

  /// Phông viết tay có sẵn trong máy: Noteworthy của iOS, casual của Android.
  static const hand = TextStyle(fontFamily: 'Noteworthy', fontFamilyFallback: ['casual', 'cursive'], fontWeight: FontWeight.w700, color: Tint.line);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, u = h / 100;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = Tint.paper);
    // Mặt trời mọc sau các dải màu.
    final sun = Offset(w * .83, h * .3);
    final ray = Paint()
      ..color = Tint.line
      ..strokeWidth = u * 1.1
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(sun, u * 13, Paint()..color = Tint.sun);
    canvas.drawCircle(sun, u * 13, Paint()..color = Tint.line..style = PaintingStyle.stroke..strokeWidth = u * 1.1);
    for (var i = 0; i < 12; i++) {
      final d = Offset.fromDirection(i * 3.14159 / 6 + .1);
      canvas.drawLine(sun + d * (u * 16.5), sun + d * (u * (i.isEven ? 21 : 19)), ray);
    }
    for (final (i, c) in const [Tint.sun, Tint.orange, Tint.red, Tint.teal].indexed) {
      final y = h * .76 + i * u * 6;
      final p = Path()
        ..moveTo(-u, y + u * 5)
        ..cubicTo(w * .35, y + u * 7, w * .6, y - u * 9, w + u, y - u * 7)
        ..lineTo(w + u, h + u * 9)
        ..lineTo(-u, h + u * 9)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
      canvas.drawPath(p, Paint()..color = Tint.line..style = PaintingStyle.stroke..strokeWidth = u * .9);
    }
    void text(String s, double at, double top, double width, double height, double turn, [Color? color]) {
      // Chữ dài thì nhỏ lại cho vừa chỗ.
      for (var f = at;; f *= .9) {
        final t = TextPainter(
            textDirection: TextDirection.ltr, maxLines: 3,
            text: TextSpan(text: s, style: hand.copyWith(fontSize: f * u, height: 1.12, color: color)))
          ..layout(maxWidth: width);
        if ((t.height <= height && !t.didExceedMaxLines) || f < 3) {
          canvas
            ..save()
            ..translate(w * .08, top)
            ..rotate(turn);
          t.paint(canvas, Offset.zero);
          canvas.restore();
          t.dispose();
          return;
        }
        t.dispose();
      }
    }

    text(title, 17, h * .2, w * .56, h * .4, -.035);
    text(when, 6.5, h * .625, w * .6, h * .1, -.035, Tint.teal);
    text('a Sunny Reel movie', 4.6, h * .905, w * .6, h * .08, 0, Tint.paper);
  }

  @override
  bool shouldRepaint(TitleCard old) => old.title != title || old.when != when;
}

/// "Dec 19 - 25" hoặc "Dec 29 - Jan 3".
String spanText(DateTime a, DateTime b) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final one = '${m[a.month - 1]} ${a.day}';
  if (a.year == b.year && a.month == b.month) return a.day == b.day ? '$one, ${a.year}' : '$one - ${b.day}, ${b.year}';
  return '$one - ${m[b.month - 1]} ${b.day}, ${b.year}';
}
