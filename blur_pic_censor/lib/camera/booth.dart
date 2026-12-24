import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, TextDirection, FontWeight;

import '../beauty/beauty_engine.dart' show drawImage;

/// Khung ghép 4 kiểu ảnh như máy chụp lấy ngay.
enum BoothFrame {
  strip('Classic', Color(0xFFFFFFFF), Color(0xFF6B4A5A)),
  blush('Blush', Color(0xFFF9C6D4), Color(0xFF9C3A5C)),
  night('Night', Color(0xFF17131C), Color(0xFFF4DCE6)),
  grid('Grid', Color(0xFFFFFFFF), Color(0xFF6B4A5A), columns: 2),
  mint('Mint', Color(0xFFCBEBDD), Color(0xFF2F6B57), columns: 2),
  film('Film', Color(0xFF0C0C0E), Color(0xFFE9B44C), columns: 2);

  const BoothFrame(this.label, this.paper, this.ink, {this.columns = 1});
  final String label;
  final Color paper, ink;
  final int columns;

  static const shots = 4;

  /// Vị trí từng ô theo bề ngang khung = 1; kèm chiều cao khung.
  (List<Rect>, double) get layout {
    final edge = columns == 1 ? .07 : .05, gap = columns == 1 ? .045 : .03;
    final w = (1 - edge * 2 - gap * (columns - 1)) / columns, h = columns == 1 ? w * .78 : w * 4 / 3;
    final rows = shots ~/ columns;
    return (
      [for (var i = 0; i < shots; i++) Rect.fromLTWH(edge + (i % columns) * (w + gap), edge + (i ~/ columns) * (h + gap), w, h)],
      edge + rows * h + (rows - 1) * gap + (columns == 1 ? .24 : .15),
    );
  }

  /// [draw] vẽ kiểu ảnh thứ i vào ô của nó.
  void paint(Canvas c, double width, void Function(int i, Rect box) draw, {String? caption}) {
    final (cells, height) = layout;
    c.drawRect(Rect.fromLTWH(0, 0, width, height * width), Paint()..color = paper);
    for (final (i, r) in cells.indexed) {
      final box = Rect.fromLTRB(r.left * width, r.top * width, r.right * width, r.bottom * width);
      c.save();
      c.clipRRect(RRect.fromRectAndRadius(box, Radius.circular(this == film ? 0 : width * .018)));
      draw(i, box);
      c.restore();
    }
    if (this == film) {
      for (var x = .012; x < 1; x += .048) {
        for (final y in [.012, height - .036]) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * width, y * width, .024 * width, .024 * width), Radius.circular(.005 * width)),
              Paint()..color = const Color(0xFFE8E2D6));
        }
      }
    }
    if (caption == null) return;
    final t = TextPainter(
        text: TextSpan(text: caption, style: TextStyle(color: ink, fontSize: width * (columns == 1 ? .065 : .042),
            fontWeight: FontWeight.w700, letterSpacing: width * .008)),
        textDirection: TextDirection.ltr)
      ..layout();
    final top = cells.last.bottom * width, bottom = height * width - (this == film ? .04 * width : 0);
    t.paint(c, Offset((width - t.width) / 2, (top + bottom - t.height) / 2));
    t.dispose();
  }

  /// Ghép 4 ảnh thành một tấm.
  Image compose(List<Image> pics, {String? caption}) {
    final width = columns == 1 ? 1000.0 : 1600.0;
    return drawImage(Size(width, (layout.$2 * width).roundToDouble()), (c) => paint(c, width, (i, box) => drawCover(c, pics[i], box), caption: caption));
  }
}

/// Vẽ [i] lấp đầy [box], cắt bớt phần thừa. Ảnh đứng giữ phần phía trên, nơi có khuôn mặt.
void drawCover(Canvas c, Image i, Rect box) {
  final k = math.max(box.width / i.width, box.height / i.height);
  final size = Size(box.width / k, box.height / k);
  final src = Rect.fromLTWH((i.width - size.width) / 2, (i.height - size.height) * .4, size.width, size.height);
  c.drawImageRect(i, src, box, Paint()..filterQuality = FilterQuality.medium);
}
