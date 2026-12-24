import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/room.dart';

/// Phòng vẽ trong khung 400 x 400, sàn bắt đầu từ y = 265.
class RoomPainter extends CustomPainter {
  RoomPainter(this.items);
  final List<RoomItem> items;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 400, size.height / 400);
    for (final s in RoomSlot.values) {
      for (final i in items) {
        if (i.slot == s) drawRoomItem(canvas, i.id);
      }
      if (s == RoomSlot.floor) {
        canvas.drawRect(const Rect.fromLTWH(0, 259, 400, 9), Paint()..color = Colors.white);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RoomPainter o) => o.items.map((i) => i.id).join() != items.map((i) => i.id).join();
}

/// Hình xem trước của một món trong cửa hàng.
class RoomItemPainter extends CustomPainter {
  RoomItemPainter(this.item);
  final RoomItem item;

  static Rect _area(RoomSlot s) => switch (s) {
        RoomSlot.wall => const Rect.fromLTWH(0, 0, 130, 130),
        RoomSlot.floor => const Rect.fromLTWH(0, 268, 130, 130),
        RoomSlot.window => const Rect.fromLTWH(128, 10, 144, 144),
        RoomSlot.picture => const Rect.fromLTWH(280, 32, 100, 100),
        RoomSlot.rug => const Rect.fromLTWH(60, 215, 280, 280),
        RoomSlot.left => const Rect.fromLTWH(-28, 120, 180, 180),
        RoomSlot.right => const Rect.fromLTWH(248, 120, 180, 180),
        RoomSlot.toy => const Rect.fromLTWH(292, 298, 90, 90),
      };

  @override
  void paint(Canvas canvas, Size size) {
    final a = _area(item.slot);
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)));
    canvas.scale(size.width / a.width, size.height / a.height);
    canvas.translate(-a.left, -a.top);
    drawRoomItem(canvas, item.id);
  }

  @override
  bool shouldRepaint(RoomItemPainter o) => o.item.id != item.id;
}

Paint _c(int v) => Paint()..color = Color(v);

void _r(Canvas c, double l, double t, double w, double h, int v, [double r = 0]) =>
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)), _c(v));

void _o(Canvas c, double x, double y, double rx, double ry, int v) =>
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2), _c(v));

void _poly(Canvas c, List<double> p, int v) {
  final path = Path()..moveTo(p[0], p[1]);
  for (var i = 2; i < p.length; i += 2) {
    path.lineTo(p[i], p[i + 1]);
  }
  c.drawPath(path..close(), _c(v));
}

void _window(Canvas c, int sky, void Function() view) {
  _r(c, 134, 18, 132, 118, 0xFFFFFFFF, 10);
  c.save();
  c.clipRect(const Rect.fromLTWH(143, 27, 114, 100));
  _r(c, 143, 27, 114, 100, sky);
  view();
  c.restore();
  _r(c, 197, 27, 6, 100, 0xFFFFFFFF);
  _r(c, 143, 74, 114, 6, 0xFFFFFFFF);
  _r(c, 126, 134, 148, 10, 0xFFE3E9E7, 4);
}

void _frame(Canvas c, int back) {
  _r(c, 294, 48, 72, 66, 0xFFB07B4A, 6);
  _r(c, 301, 55, 58, 52, back);
}

void drawRoomItem(Canvas c, String id) {
  const wall = Rect.fromLTWH(0, 0, 400, 265), floor = Rect.fromLTWH(0, 265, 400, 135);
  switch (id) {
    // Tường
    case 'wall_mint':
      c.drawRect(wall, _c(0xFFCDEBE2));
    case 'wall_stripes':
      c.drawRect(wall, _c(0xFFFFE3EA));
      for (var x = 0.0; x < 400; x += 40) {
        _r(c, x, 0, 20, 265, 0xFFFFD0DC);
      }
    case 'wall_dots':
      c.drawRect(wall, _c(0xFFFFF1C9));
      for (var y = 0; y < 9; y++) {
        for (var x = 0; x < 12; x++) {
          _o(c, x * 36 + (y.isOdd ? 18 : 0) + 10, y * 31 + 14, 6, 6, 0xFFFFD166);
        }
      }
    case 'wall_brick':
      c.drawRect(wall, _c(0xFFE8C4B0));
      for (var y = 0; y < 14; y++) {
        for (var x = -1; x < 9; x++) {
          _r(c, x * 48 + (y.isOdd ? 24 : 0) + 2, y * 20 + 2, 44, 16, 0xFFD69578, 2);
        }
      }
    case 'wall_night':
      c.drawRect(wall, _c(0xFF39477E));
      final rnd = math.Random(5);
      for (var i = 0; i < 60; i++) {
        final r = 1 + rnd.nextDouble() * 2.4;
        _o(c, rnd.nextDouble() * 400, rnd.nextDouble() * 255, r, r, 0xFFFFE9A8);
      }
    // Sàn
    case 'floor_wood':
      c.drawRect(floor, _c(0xFFD9A873));
      for (var y = 0; y < 5; y++) {
        _r(c, 0, 265 + y * 28, 400, 2, 0xFFC18E58);
        for (var x = 0; x < 5; x++) {
          _r(c, x * 100 + (y.isOdd ? 50 : 10), 265 + y * 28, 2, 28, 0xFFC18E58);
        }
      }
    case 'floor_tiles':
      c.drawRect(floor, _c(0xFFF4F7F7));
      for (var y = 0; y < 5; y++) {
        for (var x = 0; x < 12; x++) {
          if ((x + y).isEven) _r(c, x * 34, 265 + y * 28, 34, 28, 0xFFB7D7D8);
        }
      }
    case 'floor_grass':
      c.drawRect(floor, _c(0xFF8CCB74));
      final rnd = math.Random(8);
      for (var i = 0; i < 70; i++) {
        final x = rnd.nextDouble() * 400, y = 280 + rnd.nextDouble() * 115;
        _poly(c, [x - 3, y, x, y - 11, x + 3, y], 0xFF69AC52);
        if (i % 9 == 0) _o(c, x + 8, y - 5, 3.5, 3.5, 0xFFFFFFFF);
      }
    case 'floor_carpet':
      c.drawRect(floor, _c(0xFF9C8AC7));
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 21; x++) {
          _o(c, x * 20 + (y.isOdd ? 10 : 0), 276 + y * 20, 2.5, 2.5, 0xFFB6A7DB);
        }
      }
    // Cửa sổ
    case 'win_day':
      _window(c, 0xFFA9DDF7, () {
        _o(c, 232, 48, 13, 13, 0xFFFFD34D);
        for (final (x, y) in const [(165.0, 52.0), (222.0, 96.0)]) {
          _o(c, x, y, 13, 8, 0xFFFFFFFF);
          _o(c, x + 11, y + 2, 10, 6, 0xFFFFFFFF);
        }
        _o(c, 170, 138, 60, 26, 0xFF8CCB74);
      });
    case 'win_night':
      _window(c, 0xFF24305E, () {
        _o(c, 230, 50, 14, 14, 0xFFFFF0B8);
        _o(c, 236, 46, 12, 12, 0xFF24305E);
        for (final (x, y) in const [(155.0, 42.0), (178.0, 60.0), (165.0, 96.0), (215.0, 100.0), (245.0, 88.0)]) {
          _o(c, x, y, 2, 2, 0xFFFFFFFF);
        }
      });
    case 'win_sea':
      _window(c, 0xFFBDE8FA, () {
        _o(c, 170, 50, 12, 12, 0xFFFFD34D);
        _r(c, 143, 86, 114, 30, 0xFF3FA7D6);
        _r(c, 143, 112, 114, 16, 0xFFF6DFA4);
        _poly(c, [215, 90, 215, 52, 240, 90], 0xFFFFFFFF);
        _poly(c, [206, 93, 244, 93, 236, 102, 214, 102], 0xFFE4572E);
      });
    case 'win_city':
      _window(c, 0xFFFBC59B, () {
        for (final (x, y, w) in const [(146.0, 70.0, 24.0), (172.0, 48.0, 22.0), (206.0, 60.0, 20.0), (228.0, 40.0, 26.0)]) {
          _r(c, x, y, w, 90, 0xFF56698F);
          for (var a = y + 7; a < 124; a += 13) {
            _r(c, x + 4, a, 5, 6, 0xFFFFE08A);
            _r(c, x + w - 9, a, 5, 6, 0xFFFFE08A);
          }
        }
      });
    case 'win_snow':
      _window(c, 0xFF9FC3DE, () {
        _o(c, 200, 140, 80, 30, 0xFFFFFFFF);
        _poly(c, [160, 116, 172, 82, 184, 116], 0xFF4C8C6B);
        _poly(c, [220, 114, 235, 70, 250, 114], 0xFF4C8C6B);
        final rnd = math.Random(2);
        for (var i = 0; i < 30; i++) {
          _o(c, 143 + rnd.nextDouble() * 114, 27 + rnd.nextDouble() * 90, 2.2, 2.2, 0xFFFFFFFF);
        }
      });
    // Tranh
    case 'pic_heart':
      _frame(c, 0xFFFFF4F6);
      c.drawPath(
          Path()
            ..moveTo(330, 99)
            ..cubicTo(296, 76, 314, 56, 330, 72)
            ..cubicTo(346, 56, 364, 76, 330, 99),
          _c(0xFFE5526F));
    case 'pic_clock':
      _o(c, 330, 80, 34, 34, 0xFF2F6F73);
      _o(c, 330, 80, 28, 28, 0xFFFFFFFF);
      for (var i = 0; i < 12; i++) {
        _o(c, 330 + 22 * math.cos(i * math.pi / 6), 80 + 22 * math.sin(i * math.pi / 6), 1.8, 1.8, 0xFF2F6F73);
      }
      final hand = _c(0xFF17332F)..strokeWidth = 3.5..strokeCap = StrokeCap.round;
      c.drawLine(const Offset(330, 80), const Offset(330, 63), hand);
      c.drawLine(const Offset(330, 80), const Offset(342, 86), hand);
    case 'pic_hills':
      _frame(c, 0xFFFFD9A8);
      _o(c, 345, 69, 7, 7, 0xFFF08A4B);
      _poly(c, [301, 107, 322, 74, 343, 107], 0xFF6D8FB3);
      _poly(c, [324, 107, 343, 84, 359, 104, 359, 107], 0xFF48698C);
    case 'pic_coin':
      _frame(c, 0xFF1F5C55);
      _o(c, 330, 81, 20, 20, 0xFFE39A12);
      _o(c, 330, 81, 15, 15, 0xFFFFD95A);
      _r(c, 327, 72, 6, 18, 0xFFE39A12, 2);
    // Thảm
    case 'rug_pink':
      _o(c, 200, 352, 128, 34, 0xFFE98BA5);
      _o(c, 200, 352, 112, 27, 0xFFF8B4C6);
    case 'rug_rings':
      for (final (r, v) in const [(1.0, 0xFF2F8F83), (0.78, 0xFFF4F1DE), (0.56, 0xFFF2A65A), (0.32, 0xFFF4F1DE)]) {
        _o(c, 200, 352, 128 * r, 34 * r, v);
      }
    case 'rug_rainbow':
      const v = [0xFFE5526F, 0xFFF2A65A, 0xFFFFD95A, 0xFF7DC47A, 0xFF5AA9E6, 0xFF9C7BD1];
      for (var i = 0; i < v.length; i++) {
        _o(c, 200, 352, 132.0 - i * 21, 36.0 - i * 5.6, v[i]);
      }
    // Góc trái
    case 'l_plant':
      for (final (a, b) in const [(-0.7, 74.0), (-0.3, 96.0), (0.1, 104.0), (0.45, 90.0), (0.85, 70.0)]) {
        c.save();
        c.translate(62, 252);
        c.rotate(a);
        _o(c, 0, -b / 2, 13, b / 2, a.abs() < 0.35 ? 0xFF4FA36B : 0xFF3B8757);
        c.restore();
      }
      _poly(c, [38, 246, 86, 246, 79, 294, 45, 294], 0xFFD9764A);
      _r(c, 34, 240, 56, 12, 0xFFE58B60, 4);
    case 'l_cactus':
      _r(c, 48, 160, 30, 92, 0xFF55A36A, 15);
      _r(c, 22, 184, 16, 36, 0xFF55A36A, 8);
      _r(c, 26, 206, 28, 14, 0xFF55A36A, 7);
      _r(c, 88, 172, 16, 36, 0xFF55A36A, 8);
      _r(c, 72, 194, 28, 14, 0xFF55A36A, 7);
      _o(c, 63, 158, 9, 7, 0xFFF27C9B);
      _poly(c, [38, 246, 88, 246, 80, 294, 46, 294], 0xFF4F7CAC);
    case 'l_lamp':
      _o(c, 62, 170, 56, 40, 0x44FFE08A);
      _r(c, 59, 168, 6, 122, 0xFF6B5B4B);
      _r(c, 36, 286, 52, 9, 0xFF6B5B4B, 4);
      _poly(c, [40, 140, 84, 140, 98, 184, 26, 184], 0xFFFFC857);
    case 'l_books':
      _r(c, 10, 140, 104, 155, 0xFF8A5A34, 4);
      const v = [0xFFE5526F, 0xFF5AA9E6, 0xFFFFD95A, 0xFF7DC47A, 0xFF9C7BD1, 0xFFF2A65A];
      for (var row = 0; row < 3; row++) {
        _r(c, 17, 147 + row * 49, 90, 42, 0xFF5F3C20);
        for (var i = 0; i < 6; i++) {
          final h = 28.0 + (i * 7 + row * 5) % 12;
          _r(c, 20 + i * 14, 189 + row * 49 - h, 12, h, v[(i + row * 2) % 6], 1);
        }
      }
    case 'l_safe':
      _r(c, 14, 194, 98, 98, 0xFF56646E, 8);
      _r(c, 23, 203, 80, 80, 0xFF75858F, 6);
      _o(c, 63, 243, 20, 20, 0xFFE3E9EC);
      _o(c, 63, 243, 7, 7, 0xFF56646E);
      for (var i = 0; i < 4; i++) {
        final a = i * math.pi / 2 + 0.6;
        c.drawLine(const Offset(63, 243), Offset(63 + 17 * math.cos(a), 243 + 17 * math.sin(a)),
            _c(0xFF56646E)..strokeWidth = 4);
      }
    // Góc phải
    case 'r_chair':
      _r(c, 290, 186, 98, 80, 0xFF3F8F9B, 22);
      _r(c, 278, 222, 28, 62, 0xFF2F7480, 12);
      _r(c, 372, 222, 28, 62, 0xFF2F7480, 12);
      _r(c, 300, 240, 78, 34, 0xFF5BB0BC, 10);
      _r(c, 288, 280, 10, 14, 0xFF6B4A2E);
      _r(c, 380, 280, 10, 14, 0xFF6B4A2E);
    case 'r_tv':
      _r(c, 284, 252, 110, 42, 0xFF9A6B42, 5);
      _r(c, 336, 258, 3, 30, 0xFF7A5231);
      _r(c, 288, 176, 102, 68, 0xFF2B2F36, 7);
      _r(c, 295, 183, 88, 54, 0xFF7CC6E8);
      _poly(c, [330, 197, 330, 223, 352, 210], 0xFFFFFFFF);
      _r(c, 328, 243, 22, 10, 0xFF2B2F36);
    case 'r_fish':
      _r(c, 286, 248, 106, 46, 0xFF7A5231, 4);
      _r(c, 284, 172, 110, 78, 0xFFD6EEF5, 6);
      _r(c, 290, 184, 98, 60, 0xFF62BFE0);
      _r(c, 290, 234, 98, 10, 0xFFF0D59A);
      for (final (x, y, v) in const [(318.0, 204.0, 0xFFF2803C), (358.0, 218.0, 0xFFFFD95A)]) {
        _o(c, x, y, 11, 7, v);
        _poly(c, [x + 8, y, x + 18, y - 7, x + 18, y + 7], v);
        _o(c, x - 6, y - 2, 1.6, 1.6, 0xFF17332F);
      }
      _r(c, 374, 206, 4, 30, 0xFF3B8757, 2);
      _r(c, 366, 214, 4, 22, 0xFF4FA36B, 2);
    case 'r_fire':
      _r(c, 284, 178, 110, 116, 0xFFB9705A, 4);
      _r(c, 278, 170, 122, 14, 0xFF7A5231, 3);
      _r(c, 304, 212, 70, 82, 0xFF3A2A27, 6);
      _r(c, 314, 280, 50, 9, 0xFF6B4A2E, 4);
      _o(c, 339, 262, 18, 24, 0xFFF2803C);
      _o(c, 339, 268, 11, 16, 0xFFFFD95A);
    case 'r_tree':
      _r(c, 330, 270, 18, 24, 0xFF7A5231);
      for (final (y, w) in const [(136.0, 30.0), (170.0, 42.0), (206.0, 54.0)]) {
        _poly(c, [339, y, 339 - w, y + 68, 339 + w, y + 68], 0xFF3B8757);
      }
      for (final (x, y, v) in const [
        (330.0, 188.0, 0xFFE5526F), (352.0, 196.0, 0xFFFFD95A), (318.0, 226.0, 0xFF5AA9E6), //
        (346.0, 232.0, 0xFFE5526F), (308.0, 262.0, 0xFFFFD95A), (336.0, 260.0, 0xFF9C7BD1), (368.0, 262.0, 0xFFE5526F)
      ]) {
        _o(c, x, y, 5.5, 5.5, v);
      }
      _poly(c, [339, 120, 344, 132, 356, 133, 347, 141, 350, 153, 339, 146, 328, 153, 331, 141, 322, 133, 334, 132], 0xFFFFC93C);
    // Đồ chơi
    case 't_ball':
      _o(c, 338, 350, 24, 24, 0xFFE5526F);
      c.drawArc(const Rect.fromLTWH(314, 326, 48, 48), 0.5, 1.4, true, _c(0xFFFFFFFF));
      c.drawArc(const Rect.fromLTWH(314, 326, 48, 48), 3.2, 1.4, true, _c(0xFF5AA9E6));
    case 't_blocks':
      _r(c, 308, 350, 28, 28, 0xFF5AA9E6, 4);
      _r(c, 340, 350, 28, 28, 0xFF7DC47A, 4);
      _r(c, 324, 320, 28, 28, 0xFFFFC857, 4);
      _o(c, 322, 364, 6, 6, 0xFFFFFFFF);
      _r(c, 349, 359, 10, 10, 0xFFFFFFFF, 2);
      _poly(c, [338, 327, 345, 341, 331, 341], 0xFFFFFFFF);
    case 't_duck':
      _o(c, 336, 358, 28, 18, 0xFFFFD34D);
      _o(c, 322, 334, 15, 15, 0xFFFFD34D);
      _poly(c, [309, 332, 296, 338, 310, 342], 0xFFF2803C);
      _o(c, 318, 331, 2.4, 2.4, 0xFF17332F);
      _o(c, 344, 355, 12, 8, 0xFFF0BC2B);
    case 't_rocket':
      _poly(c, [320, 358, 306, 378, 322, 374], 0xFFE5526F);
      _poly(c, [356, 358, 370, 378, 354, 374], 0xFFE5526F);
      _o(c, 338, 342, 18, 38, 0xFFF4F7F7);
      c.save();
      c.clipRect(const Rect.fromLTWH(300, 300, 80, 24));
      _o(c, 338, 342, 18, 38, 0xFFE5526F);
      c.restore();
      _o(c, 338, 340, 8, 8, 0xFF5AA9E6);
      _poly(c, [331, 377, 338, 390, 345, 377], 0xFFFFC857);
    case 't_robot':
      _r(c, 336, 303, 4, 12, 0xFF56646E);
      _o(c, 338, 303, 4, 4, 0xFFE5526F);
      _r(c, 318, 313, 40, 28, 0xFF8FB8C9, 6);
      _o(c, 330, 326, 4.5, 4.5, 0xFFFFFFFF);
      _o(c, 346, 326, 4.5, 4.5, 0xFFFFFFFF);
      _o(c, 330, 326, 2, 2, 0xFF17332F);
      _o(c, 346, 326, 2, 2, 0xFF17332F);
      _r(c, 314, 344, 48, 30, 0xFF6C9BB0, 6);
      _r(c, 326, 352, 24, 8, 0xFFFFD95A, 3);
      _r(c, 304, 346, 8, 22, 0xFF8FB8C9, 4);
      _r(c, 364, 346, 8, 22, 0xFF8FB8C9, 4);
      _r(c, 321, 374, 12, 10, 0xFF56646E, 2);
      _r(c, 343, 374, 12, 10, 0xFF56646E, 2);
  }
}
