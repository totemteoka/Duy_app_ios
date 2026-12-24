import 'dart:math' as math;

/// Tiền tính bằng đơn vị nhỏ nhất, lãi suất là phần trăm một năm.

/// Giá trị sau [months] tháng, lãi nhập gốc hằng tháng, gửi thêm vào cuối tháng.
int growth(int start, int monthly, double rate, int months) {
  final r = rate / 1200, k = math.pow(1 + r, months);
  return (start * k + (r == 0 ? monthly * months : monthly * (k - 1) / r)).round();
}

/// Trả một khoản vay với mức cố định mỗi tháng. null là không bao giờ trả hết.
({int months, int interest})? payoff(int balance, double rate, int payment) {
  final p = payDebts([Debt(id: '', name: '', balance: balance, start: balance, rate: rate, payment: payment)], 0,
      avalanche: true);
  return p == null ? null : (months: p.months, interest: p.interest);
}

/// Chia [total] thành [count] phần nguyên cộng lại đúng bằng [total]. null nếu có phần nào bằng 0.
/// [growing]: phần sau lớn hơn phần trước. [seed]: xáo trộn thứ tự.
/// Ưu tiên chia theo [unit] (đồng chẵn) khi đủ lớn.
List<int>? splitAmount(int total, int count, {bool growing = false, int? seed, int unit = 1}) {
  List<int>? cut(int t) {
    final w = growing ? count * (count + 1) ~/ 2 : count;
    if (t < w) return null;
    int upTo(int i) => t * (growing ? i * (i + 1) ~/ 2 : i) ~/ w;
    return [for (var i = 1; i <= count; i++) upTo(i) - upTo(i - 1)];
  }

  final whole = total % unit == 0 ? cut(total ~/ unit)?.map((v) => v * unit).toList() : null;
  final parts = whole ?? cut(total);
  if (parts != null && seed != null) parts.shuffle(math.Random(seed));
  return parts;
}

class Debt {
  const Debt(
      {required this.id,
      required this.name,
      required this.balance,
      required this.start,
      required this.rate,
      required this.payment,
      this.dueDay = 1,
      this.paidIn = '',
      this.paid = 0});
  final String id, name;
  final int balance;

  /// Số nợ lúc ghi vào, để vẽ tiến độ.
  final int start;
  final double rate;

  /// Mức trả tối thiểu mỗi tháng.
  final int payment;

  /// Ngày phải trả trong tháng (1..31).
  final int dueDay;

  /// Đã trả [paid] trong tháng [paidIn] (yyyy-mm).
  final String paidIn;
  final int paid;

  /// Lãi của một tháng trên số còn nợ.
  int get monthInterest => (balance * rate / 1200).round();

  int paidDuring(String month) => paidIn == month ? paid : 0;

  /// Còn phải trả bao nhiêu trong tháng này.
  int dueIn(String month) =>
      balance == 0 ? 0 : math.max(0, math.min(payment, balance + monthInterest) - paidDuring(month));

  /// Trả [amount] trong [month]. Lần trả đầu của tháng phải trừ lãi tháng đó trước, phần còn lại mới giảm nợ.
  (Debt, {int interest, int amount}) pay(int amount, String month) {
    final interest = paidIn == month ? 0 : monthInterest;
    final real = math.min(amount, balance + interest);
    return (
      copyWith(balance: balance + interest - real, paidIn: month, paid: paidDuring(month) + real),
      interest: interest,
      amount: real
    );
  }

  Debt copyWith({String? name, int? balance, double? rate, int? payment, int? dueDay, String? paidIn, int? paid}) =>
      Debt(
          id: id,
          name: name ?? this.name,
          balance: balance ?? this.balance,
          start: math.max(start, balance ?? this.balance),
          rate: rate ?? this.rate,
          payment: payment ?? this.payment,
          dueDay: dueDay ?? this.dueDay,
          paidIn: paidIn ?? this.paidIn,
          paid: paid ?? this.paid);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'balance': balance, 'start': start, 'rate': rate, 'payment': payment,
        'due': dueDay, 'paidIn': paidIn, 'paid': paid};

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
      id: j['id'] as String,
      name: j['name'] as String,
      balance: j['balance'] as int,
      start: j['start'] as int,
      rate: (j['rate'] as num).toDouble(),
      payment: j['payment'] as int,
      dueDay: j['due'] as int? ?? 1,
      paidIn: j['paidIn'] as String? ?? '',
      paid: j['paid'] as int? ?? 0);
}

/// Mô phỏng trả nợ từng tháng. Khoản nào xong thì tiền của nó dồn sang khoản kế tiếp.
/// [avalanche]: lãi cao trước; ngược lại là số nợ nhỏ trước. null là 100 năm vẫn chưa hết.
({int months, int interest, List<(String, int)> order})? payDebts(List<Debt> debts, int extra,
    {required bool avalanche}) {
  final list = [for (final d in debts) if (d.balance > 0) d]
    ..sort((a, b) => avalanche && a.rate != b.rate ? b.rate.compareTo(a.rate) : a.balance.compareTo(b.balance));
  final left = [for (final d in list) d.balance];
  final pool = extra + list.fold<int>(0, (s, d) => s + d.payment);
  final order = <(String, int)>[];
  var interest = 0, m = 0;
  while (left.any((b) => b > 0)) {
    if (++m > 1200) return null;
    var cash = pool;
    for (var i = 0; i < list.length; i++) {
      if (left[i] == 0) continue;
      final add = (left[i] * list[i].rate / 1200).round();
      interest += add;
      left[i] += add;
    }
    void pay(int i, int most) {
      final v = math.min(math.min(most, cash), left[i]);
      if (v <= 0) return;
      left[i] -= v;
      cash -= v;
      if (left[i] == 0) order.add((list[i].name, m));
    }

    for (var i = 0; i < list.length; i++) {
      pay(i, list[i].payment);
    }
    for (var i = 0; i < list.length; i++) {
      pay(i, cash);
    }
  }
  return (months: m, interest: interest, order: order);
}
