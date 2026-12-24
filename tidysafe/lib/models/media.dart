import 'dart:math';

/// App chat có lưu ảnh, video vào máy.
enum ChatApp {
  zalo('Zalo', {'zalo', 'com.zing.zalo'}),
  whatsapp('WhatsApp', {'whatsapp', 'whatsapp business', 'com.whatsapp', 'com.whatsapp.w4b'}),
  telegram('Telegram', {'telegram', 'org.telegram.messenger'});

  const ChatApp(this.label, this._folders);
  final String label;
  final Set<String> _folders;

  /// Nhận ra app theo tên từng thư mục trong đường dẫn, phải khớp trọn tên để không nhầm
  /// thư mục người dùng tự đặt như "Zalo trip".
  static ChatApp? of(String path) {
    final parts = path.toLowerCase().split('/').toSet();
    for (final a in values) {
      if (a._folders.any(parts.contains)) return a;
    }
    return null;
  }
}

/// Một ảnh hoặc video trong Photos.
class Media {
  Media({
    required this.id,
    required this.isVideo,
    this.isScreenshot = false,
    this.isFavorite = false,
    required this.createdMs,
    this.modifiedMs = 0,
    required this.width,
    required this.height,
    this.durationMs = 0,
    this.chat,
  });

  factory Media.fromRow(List<Object?> r) => Media(
        id: r[0]! as String,
        isVideo: r[1]! as bool,
        isScreenshot: r[2]! as bool,
        isFavorite: r[3]! as bool,
        createdMs: r[4]! as int,
        modifiedMs: r[5]! as int,
        width: r[6]! as int,
        height: r[7]! as int,
        durationMs: r[8]! as int,
        // Android gửi thư mục chứa ảnh, iPhone gửi tên album của app chat nếu có.
        chat: r.length > 9 ? ChatApp.of(r[9]! as String) : null,
      );

  final String id;
  final bool isVideo, isScreenshot, isFavorite;
  final int createdMs, modifiedMs, width, height, durationMs;
  final ChatApp? chat;
  Look look = Look.none;

  int get bytes => look.bytes;
  DateTime get created => DateTime.fromMillisecondsSinceEpoch(createdMs);
}

/// Kết quả phân tích một mục, được lưu lại để lần quét sau không phải tính lại.
class Look {
  const Look(this.bytes, this.hash, this.sharpness, this.color, this.isRecording);

  factory Look.fromRow(List<Object?> r) => Look((r[0]! as num).toInt(), r[1]! as String,
      (r[2]! as num).toDouble(), (r[3]! as num).toInt(), r[4]! as bool);

  static const none = Look(0, '', -1, 0, false);

  final int bytes;

  /// 256 bit viết dạng hex. Rỗng nếu máy không có sẵn bản ảnh để so.
  final String hash;

  /// Âm là chưa đo được.
  final double sharpness;
  final int color;
  final bool isRecording;

  List<Object> toRow() => [bytes, hash, sharpness, color, isRecording];

  static final Map<String, List<int>> _words = {};
  List<int> get _bits => _words[hash] ??= [
        for (var i = 0; i + 4 <= hash.length; i += 4) int.parse(hash.substring(i, i + 4), radix: 16),
      ];

  static int _ones(int v) {
    var n = 0;
    for (; v != 0; v &= v - 1) {
      n++;
    }
    return n;
  }

  /// Ảnh trắng trơn hay một màu thì vân tay gần như toàn số 0: không đủ căn cứ để so.
  bool get comparable => hash.length == 64 && _bits.fold(0, (n, w) => n + _ones(w)) >= 12;

  /// Số bit khác nhau, 0 là giống hệt, 256 là khác hoàn toàn.
  int distance(Look o) {
    final a = _bits, b = o._bits;
    if (a.length != b.length) return 256;
    var n = 0;
    for (var i = 0; i < a.length; i++) {
      n += _ones(a[i] ^ b[i]);
    }
    return n;
  }

  int colorGap(Look o) {
    int d(int shift) => ((color >> shift & 255) - (o.color >> shift & 255)).abs();
    return max(d(16), max(d(8), d(0)));
  }

  static void forgetBits() => _words.clear();
}

/// Một nhóm ảnh giống nhau. [best] là tấm nên giữ, luôn đứng đầu.
class MediaGroup {
  MediaGroup(List<Media> all) : items = [...all]..sort(_better);
  final List<Media> items;

  Media get best => items.first;

  /// Các bản thừa được chọn sẵn để xóa. Ảnh đã đánh dấu yêu thích không bao giờ bị chọn sẵn.
  Iterable<Media> get extras => items.skip(1).where((m) => !m.isFavorite);

  static int _better(Media a, Media b) {
    if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
    final size = (b.width * b.height).compareTo(a.width * a.height);
    if (size != 0) return size;
    final sharp = b.look.sharpness.compareTo(a.look.sharpness);
    if (sharp != 0) return sharp;
    final bytes = b.bytes.compareTo(a.bytes);
    if (bytes != 0) return bytes;
    return a.createdMs.compareTo(b.createdMs); // bản có trước là bản gốc
  }
}
