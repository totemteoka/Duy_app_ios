import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Một món trong bộ sưu tập. [id] là đuôi tên file trong assets/images.
class Piece {
  const Piece(this.id, this.name, this.colors, {this.pro = true});
  final String id, name;
  final List<Color> colors;
  final bool pro;
}

/// Danh sách khớp với tool/art/draw.py.
const machines = [
  Piece('sunny', 'Sunny teal', [Color(0xFF1C6B67), Color(0xFFFFC13D)], pro: false),
  Piece('cherry', 'Cherry soda', [Color(0xFFC23A38), Color(0xFFFFF2CF)], pro: false),
  Piece('lemon', 'Lemonade', [Color(0xFFF5B431), Color(0xFF1F726D)]),
  Piece('mint', 'Mint chip', [Color(0xFF6CC9AB), Color(0xFFFF9EC4)]),
  Piece('bubblegum', 'Bubblegum', [Color(0xFFF07DAB), Color(0xFF5CC4D8)]),
  Piece('midnight', 'Midnight', [Color(0xFF2B2F62), Color(0xFFA06BE0)]),
];

/// Màu da luôn miễn phí: đó là bàn tay của người dùng, không phải đồ trang trí.
const hands = [
  Piece('0', 'Hands 1', [Color(0xFFF6C6A4)], pro: false),
  Piece('1', 'Hands 2', [Color(0xFFEDA873)], pro: false),
  Piece('2', 'Hands 3', [Color(0xFFD2945F)], pro: false),
  Piece('3', 'Hands 4', [Color(0xFFA2683F)], pro: false),
  Piece('4', 'Hands 5', [Color(0xFF6B432D)], pro: false),
];
const bracelets = [
  Piece('', 'No bracelet', [], pro: false),
  Piece('0', 'Sunset beads', [Color(0xFFE63A2E), Color(0xFFFFC13D), Color(0xFF2F8F83)], pro: false),
  Piece('1', 'Sea beads', [Color(0xFF5CC4D8), Color(0xFFFFF8E6), Color(0xFF3F7FD0)]),
  Piece('2', 'Candy beads', [Color(0xFFFF9EC4), Color(0xFFFFF8E6), Color(0xFFA06BE0)]),
  Piece('3', 'Bee beads', [Color(0xFFFFC13D), Color(0xFF2B1D26), Color(0xFFFFF8E6)]),
];
const freeStickers = ['sun', 'star'], prizeStickers = ['popsicle', 'wave', 'flower', 'umbrella', 'melon', 'cloud', 'cassette'];

class Stuck {
  Stuck(this.id, this.at);
  final String id;

  /// Tâm nhãn trên khung 1688x780.
  Offset at;
}

/// Trang phục đang mặc cho máy quay.
class Outfit extends ChangeNotifier {
  String machine = 'sunny', hand = '1', bracelet = '0';
  List<Stuck> stickers = [Stuck('sun', const Offset(1362, 700))];
  static const maxStickers = 6;

  /// Vùng hình trên màn hình lật, không cho nhãn che.
  static const _screen = Rect.fromLTRB(150, 130, 790, 625);

  static Offset keepOff(Offset p) {
    p = Offset(p.dx.clamp(60, 1620), p.dy.clamp(40, 740));
    if (!_screen.contains(p)) return p;
    final d = {
      Offset(_screen.left, p.dy): p.dx - _screen.left, Offset(_screen.right, p.dy): _screen.right - p.dx,
      Offset(p.dx, _screen.top): p.dy - _screen.top, Offset(p.dx, _screen.bottom): _screen.bottom - p.dy,
    };
    return d.entries.reduce((a, b) => a.value <= b.value ? a : b).key;
  }

  static String _known(List<Piece> all, String? id, String or) => all.any((p) => p.id == id) ? id! : or;

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString('outfit');
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      machine = _known(machines, m['machine'] as String?, machine);
      hand = _known(hands, m['hand'] as String?, hand);
      bracelet = _known(bracelets, m['bracelet'] as String?, bracelet);
      stickers = [
        for (final s in m['stickers'] as List)
          if (freeStickers.contains(s[0]) || prizeStickers.contains(s[0]))
            Stuck(s[0] as String, Offset((s[1] as num).toDouble(), (s[2] as num).toDouble())),
      ];
    } catch (e) {
      debugPrint('Outfit: $e');
    }
    notifyListeners();
  }

  Future<void> change(void Function() f) async {
    f();
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString('outfit', jsonEncode({
      'machine': machine, 'hand': hand, 'bracelet': bracelet, 'stickers': [for (final s in stickers) [s.id, s.at.dx, s.at.dy]],
    }));
  }

  void drag(Stuck s, Offset by) {
    s.at += by;
    notifyListeners();
  }
}
