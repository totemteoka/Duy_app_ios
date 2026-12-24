/// Chỗ đặt đồ trong phòng của heo. Tên được lưu nên không đổi.
enum RoomSlot {
  wall('Wall'),
  floor('Floor'),
  window('Window'),
  picture('Picture'),
  rug('Rug'),
  left('Left corner'),
  right('Right corner'),
  toy('Toy');

  const RoomSlot(this.label);
  final String label;

  /// Tường, sàn và cửa sổ lúc nào cũng phải có.
  bool get required => this == wall || this == floor || this == window;
}

/// Đồ trang trí, đổi bằng hạt sồi. Hạt sồi chỉ kiếm được, không bán.
class RoomItem {
  const RoomItem(this.id, this.name, this.slot, this.price);
  final String id, name;
  final RoomSlot slot;
  final int price;

  static const all = [
    RoomItem('wall_mint', 'Mint', RoomSlot.wall, 0),
    RoomItem('wall_stripes', 'Stripes', RoomSlot.wall, 40),
    RoomItem('wall_dots', 'Polka dots', RoomSlot.wall, 60),
    RoomItem('wall_brick', 'Bricks', RoomSlot.wall, 90),
    RoomItem('wall_night', 'Starry', RoomSlot.wall, 150),
    RoomItem('floor_wood', 'Wood', RoomSlot.floor, 0),
    RoomItem('floor_tiles', 'Tiles', RoomSlot.floor, 40),
    RoomItem('floor_grass', 'Grass', RoomSlot.floor, 80),
    RoomItem('floor_carpet', 'Carpet', RoomSlot.floor, 100),
    RoomItem('win_day', 'Sunny day', RoomSlot.window, 0),
    RoomItem('win_night', 'Night', RoomSlot.window, 50),
    RoomItem('win_sea', 'Seaside', RoomSlot.window, 90),
    RoomItem('win_city', 'City', RoomSlot.window, 120),
    RoomItem('win_snow', 'Snowfall', RoomSlot.window, 140),
    RoomItem('pic_heart', 'Heart', RoomSlot.picture, 20),
    RoomItem('pic_clock', 'Clock', RoomSlot.picture, 45),
    RoomItem('pic_hills', 'Hills', RoomSlot.picture, 60),
    RoomItem('pic_coin', 'Golden coin', RoomSlot.picture, 160),
    RoomItem('rug_pink', 'Pink rug', RoomSlot.rug, 25),
    RoomItem('rug_rings', 'Ring rug', RoomSlot.rug, 55),
    RoomItem('rug_rainbow', 'Rainbow rug', RoomSlot.rug, 130),
    RoomItem('l_plant', 'Plant', RoomSlot.left, 30),
    RoomItem('l_cactus', 'Cactus', RoomSlot.left, 50),
    RoomItem('l_lamp', 'Floor lamp', RoomSlot.left, 70),
    RoomItem('l_books', 'Bookshelf', RoomSlot.left, 110),
    RoomItem('l_safe', 'Safe', RoomSlot.left, 200),
    RoomItem('r_chair', 'Armchair', RoomSlot.right, 45),
    RoomItem('r_tv', 'Television', RoomSlot.right, 85),
    RoomItem('r_fish', 'Aquarium', RoomSlot.right, 140),
    RoomItem('r_fire', 'Fireplace', RoomSlot.right, 180),
    RoomItem('r_tree', 'Festive tree', RoomSlot.right, 220),
    RoomItem('t_ball', 'Ball', RoomSlot.toy, 20),
    RoomItem('t_blocks', 'Blocks', RoomSlot.toy, 35),
    RoomItem('t_duck', 'Duck', RoomSlot.toy, 65),
    RoomItem('t_rocket', 'Rocket', RoomSlot.toy, 120),
    RoomItem('t_robot', 'Robot', RoomSlot.toy, 170),
  ];

  static RoomItem? of(String? id) => all.where((i) => i.id == id).firstOrNull;
}

/// Việc nhỏ trong ngày. [id] cũng là tên sự kiện đánh dấu đã làm.
class Quest {
  const Quest(this.id, this.text);
  final String id, text;

  static const feed = Quest('feed', 'Feed a piggy');
  static const pool = [
    Quest('expense', 'Write down an expense'),
    Quest('lesson', 'Read a money lesson'),
    Quest('pet', 'Pet the piggy in its room'),
    Quest('tool', 'Try a calculator'),
    Quest('insights', 'Look at your insights'),
    Quest('wish', 'Park something you want to buy'),
  ];

  /// Ba việc của một ngày: cho ăn, cộng hai việc khác nhau đổi theo ngày.
  static List<Quest> forDay(DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final n = pool.length, a = d % n;
    return [feed, pool[a], pool[(a + 1 + (d ~/ n) % (n - 1)) % n]];
  }
}
