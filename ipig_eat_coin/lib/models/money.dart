/// Tiền luôn lưu bằng số nguyên theo đơn vị nhỏ nhất (cent), không dùng số thực để khỏi lệch.
class Currency {
  const Currency(this.code, this.symbol, {this.decimals = 2, this.after = false});
  final String code;
  final String symbol;
  final int decimals;

  /// Ký hiệu đứng sau số (50,000 ₫).
  final bool after;

  static const all = [
    Currency('USD', r'$'),
    Currency('EUR', '€'),
    Currency('GBP', '£'),
    Currency('AUD', r'A$'),
    Currency('CAD', r'C$'),
    Currency('JPY', '¥', decimals: 0),
    Currency('VND', '₫', decimals: 0, after: true),
    Currency('INR', '₹'),
    Currency('BRL', r'R$'),
    Currency('MXN', r'MX$'),
    Currency('KRW', '₩', decimals: 0),
    Currency('CHF', 'CHF '),
    Currency('SGD', r'S$'),
    Currency('PHP', '₱'),
    Currency('THB', '฿'),
    Currency('ZAR', 'R '),
  ];

  static Currency of(String code) => all.firstWhere((c) => c.code == code, orElse: () => all.first);

  int get unit => decimals == 0 ? 1 : 100;

  String _digits(int minor, {required bool group, required bool trim}) {
    final a = minor.abs();
    var whole = '${a ~/ unit}';
    if (group) whole = whole.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    final cents = a % unit;
    if (decimals == 0 || (trim && cents == 0)) return whole;
    return '$whole.${cents.toString().padLeft(2, '0')}';
  }

  /// 123450 -> $1,234.50; số tròn thì bỏ phần lẻ: $1,234.
  String format(int minor) {
    final d = _digits(minor, group: true, trim: true);
    return '${minor < 0 ? '-' : ''}${after ? '$d $symbol' : '$symbol$d'}';
  }

  /// Chữ điền sẵn vào ô nhập.
  String editText(int minor) => _digits(minor, group: false, trim: true);

  /// Số trơn cho file CSV: -1234.50.
  String plainText(int minor) => '${minor < 0 ? '-' : ''}${_digits(minor, group: false, trim: false)}';

  /// Đọc số người dùng gõ, chấp nhận cả 1,234.50 lẫn 1.234,50. Trả về null nếu không hợp lệ.
  int? parse(String input) {
    final s = input.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^[\d.,]+$').hasMatch(s) || !s.contains(RegExp(r'\d'))) return null;
    var whole = s;
    var frac = '';
    if (decimals > 0) {
      final i = s.lastIndexOf(RegExp('[.,]'));
      // Dấu cuối có 1-2 chữ số phía sau là dấu thập phân, còn lại là dấu ngăn hàng nghìn.
      if (i >= 0 && s.length - i - 1 <= 2) {
        whole = s.substring(0, i);
        frac = s.substring(i + 1);
      }
    }
    whole = whole.replaceAll(RegExp('[.,]'), '');
    if (whole.length > 11) return null;
    final v = (int.tryParse(whole) ?? 0) * unit + (decimals == 0 ? 0 : int.parse(frac.padRight(2, '0')));
    return v > 0 ? v : null;
  }
}
