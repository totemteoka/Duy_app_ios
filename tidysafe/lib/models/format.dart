/// Dung lượng theo hệ thập phân, giống cách iPhone hiển thị trong Cài đặt.
String sizeText(int bytes) {
  if (bytes >= 1000000000) {
    final g = bytes / 1000000000;
    return '${g.toStringAsFixed(g >= 100 ? 0 : 1)} GB';
  }
  if (bytes >= 1000000) return '${(bytes / 1000000).round()} MB';
  return '${(bytes / 1000).ceil()} KB';
}

String lengthText(int ms) {
  final s = (ms / 1000).round();
  String two(int n) => n.toString().padLeft(2, '0');
  return s >= 3600 ? '${s ~/ 3600}:${two(s ~/ 60 % 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
}

String countText(int n) => n.toString().replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');
