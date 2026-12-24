import 'package:material_ui/material_ui.dart';

import 'recurring.dart';

class SpendCategory {
  const SpendCategory(this.id, this.name, this.icon, this.color);

  /// Lưu vào dữ liệu nên không được đổi.
  final String id;
  final String name;
  final IconData icon;
  final Color color;

  static const all = [
    SpendCategory('food', 'Eating out', Icons.restaurant, Color(0xFFE76F51)),
    SpendCategory('groceries', 'Groceries', Icons.shopping_basket, Color(0xFF5B9A3C)),
    SpendCategory('transport', 'Transport', Icons.directions_bus, Color(0xFF3A86C8)),
    SpendCategory('shopping', 'Shopping', Icons.shopping_bag, Color(0xFFD6589F)),
    SpendCategory('fun', 'Fun', Icons.sports_esports, Color(0xFF8E6BD1)),
    SpendCategory('bills', 'Bills', Icons.receipt_long, Color(0xFFB4862B)),
    SpendCategory('loan', 'Loans', Icons.account_balance, Color(0xFF4F6D8F)),
    SpendCategory('home', 'Home', Icons.home, Color(0xFF7A6A5B)),
    SpendCategory('health', 'Health', Icons.favorite, Color(0xFFC9424F)),
    SpendCategory('other', 'Other', Icons.more_horiz, Color(0xFF5B7470)),
  ];

  static SpendCategory of(String id) => all.firstWhere((c) => c.id == id, orElse: () => all.last);
}

/// Món đang muốn mua, để đó vài ngày rồi mới quyết.
class Wish {
  const Wish({required this.id, required this.name, required this.price, required this.until});
  final String id, name;
  final int price;
  final DateTime until;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'price': price, 'until': until.toIso8601String()};

  factory Wish.fromJson(Map<String, dynamic> j) => Wish(
      id: j['id'] as String,
      name: j['name'] as String,
      price: j['price'] as int,
      until: DateTime.parse(j['until'] as String));
}

/// Hóa đơn hoặc gói thuê bao lặp lại. [plan].next là lần tới phải trả.
class Bill {
  const Bill({required this.id, required this.name, required this.category, required this.plan});
  final String id, name, category;
  final Recurring plan;

  Bill paid() => Bill(id: id, name: name, category: category, plan: plan.withDone(plan.done + 1));

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'cat': category, 'plan': plan.toJson()};

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
      id: j['id'] as String,
      name: j['name'] as String,
      category: j['cat'] as String,
      plan: Recurring.fromJson(j['plan'] as Map<String, dynamic>));
}

class Expense {
  const Expense({required this.id, required this.amount, required this.category, required this.at, this.note = ''});
  final String id;
  final int amount;
  final String category;
  final DateTime at;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'cat': category,
        'at': at.toIso8601String(),
        if (note.isNotEmpty) 'note': note,
      };

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
      id: j['id'] as String,
      amount: j['amount'] as int,
      category: j['cat'] as String,
      at: DateTime.parse(j['at'] as String),
      note: j['note'] as String? ?? '');
}
