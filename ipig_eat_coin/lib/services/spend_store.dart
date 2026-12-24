import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/calc.dart';
import '../models/expense.dart';
import '../models/goal.dart';
import '../models/money.dart';
import '../models/recurring.dart';

DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// Sổ chi tiêu và ngân sách tháng, lưu trên máy.
class SpendStore extends ChangeNotifier {
  SpendStore(this.now);
  static const _key = 'spend_v1', _badKey = 'spend_v1_unreadable';

  final DateTime Function() now;

  String currencyCode = 'USD';
  int? budget;
  Map<String, int> categoryBudgets = {};
  List<Expense> _items = [];

  List<Wish> _wishes = [];
  List<Bill> _bills = [];
  List<Debt> _debts = [];

  /// Trả thêm mỗi tháng ngoài mức tối thiểu, và cách chọn khoản trả trước.
  int debtExtra = 0;
  bool avalanche = true;

  /// Tổng tiền các món đã quyết định không mua.
  int skippedTotal = 0;

  /// Lương một giờ, để quy giá món đồ ra giờ làm. 0 là chưa nhập.
  int hourly = 0;

  /// Làm tròn mỗi khoản chi lên bội số này rồi bỏ phần lẻ vào heo. 0 là tắt.
  int roundTo = 0;

  /// Mỗi lần chi cho nhóm này thì bỏ thêm [treatAmount] vào heo.
  String? treatCategory;
  int treatAmount = 0;

  /// Các tháng đã chuyển phần dư cho heo (yyyy-mm).
  Set<String> _swept = {};
  int _lastId = 0;

  List<Expense> get items => List.unmodifiable(_items);
  List<Wish> get wishes => [..._wishes]..sort((a, b) => a.until.compareTo(b.until));
  /// Sắp tới hạn trước.
  List<Bill> get bills => [..._bills]..sort((a, b) => a.plan.next.compareTo(b.plan.next));
  List<Debt> get debts => List.unmodifiable(_debts);
  int get billsPerYear => _bills.fold(0, (s, b) => s + b.plan.perYear);
  Currency get currency => Currency.of(currencyCode);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final items = [for (final e in j['items'] as List) Expense.fromJson(e as Map<String, dynamic>)];
      currencyCode = j['currency'] as String;
      budget = j['budget'] as int?;
      categoryBudgets = (j['cats'] as Map<String, dynamic>).cast<String, int>();
      _swept = {...(j['swept'] as List).cast<String>()};
      _wishes = [for (final w in j['wishes'] as List? ?? const []) Wish.fromJson(w as Map<String, dynamic>)];
      skippedTotal = j['skipped'] as int? ?? 0;
      hourly = j['hourly'] as int? ?? 0;
      roundTo = j['round'] as int? ?? 0;
      treatCategory = j['treatCat'] as String?;
      treatAmount = j['treat'] as int? ?? 0;
      _bills = [for (final b in j['bills'] as List? ?? const []) Bill.fromJson(b as Map<String, dynamic>)];
      _debts = [for (final d in j['debts'] as List? ?? const []) Debt.fromJson(d as Map<String, dynamic>)];
      debtExtra = j['debtExtra'] as int? ?? 0;
      avalanche = j['avalanche'] as bool? ?? true;
      _items = items;
    } catch (e) {
      debugPrint('Spending unreadable: $e');
      await p.setString(_badKey, raw);
    }
    notifyListeners();
  }

  Future<void> _commit() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _key,
        jsonEncode({
          'currency': currencyCode,
          'budget': budget,
          'cats': categoryBudgets,
          'swept': [..._swept],
          'wishes': [for (final w in _wishes) w.toJson()],
          'skipped': skippedTotal,
          'bills': [for (final b in _bills) b.toJson()],
          'debts': [for (final d in _debts) d.toJson()],
          'debtExtra': debtExtra,
          'avalanche': avalanche,
          'hourly': hourly,
          'round': roundTo,
          'treatCat': treatCategory,
          'treat': treatAmount,
          'items': [for (final e in _items) e.toJson()],
        }));
  }

  String _newId() {
    final t = DateTime.now().microsecondsSinceEpoch;
    _lastId = t > _lastId ? t : _lastId + 1;
    return '$_lastId';
  }

  Future<void> add(int amount, String category, {DateTime? at, String note = ''}) {
    _items = [..._items, Expense(id: _newId(), amount: amount, category: category, at: at ?? now(), note: note)];
    return _commit();
  }

  Future<void> replace(Expense e) {
    _items = [for (final x in _items) x.id == e.id ? e : x];
    return _commit();
  }

  Future<void> remove(String id) {
    _items = [for (final e in _items) if (e.id != id) e];
    return _commit();
  }

  Future<void> setBudget({required int? total, required Map<String, int> categories, required String currency}) {
    budget = total;
    categoryBudgets = {...categories};
    // Đã có khoản chi thì không đổi loại tiền, vì số cũ không quy đổi được.
    if (canChangeCurrency) currencyCode = currency;
    return _commit();
  }

  Future<void> setRules({required int round, String? category, int treat = 0}) {
    roundTo = round;
    treatCategory = treat > 0 ? category : null;
    treatAmount = category == null ? 0 : treat;
    return _commit();
  }

  /// Số tiền các luật tự để dành thêm cho một khoản chi.
  int extraFor(int amount, String category) =>
      (roundTo == 0 ? 0 : (roundTo - amount % roundTo) % roundTo) + (category == treatCategory ? treatAmount : 0);

  Future<void> setHourly(int v) {
    hourly = v;
    return _commit();
  }

  Future<void> addWish(String name, int price, int days) {
    _wishes = [..._wishes, Wish(id: _newId(), name: name, price: price, until: addDays(now(), days))];
    return _commit();
  }

  Future<void> removeWish(String id, {bool skipped = false}) {
    final w = _wishes.where((w) => w.id == id).firstOrNull;
    if (skipped && w != null) skippedTotal += w.price;
    _wishes = [for (final x in _wishes) if (x.id != id) x];
    return _commit();
  }

  /// [id] null là hóa đơn mới.
  Future<void> saveBill({String? id, required String name, required String category, required Recurring plan}) {
    final b = Bill(id: id ?? _newId(), name: name, category: category, plan: plan);
    _bills = id == null ? [..._bills, b] : [for (final x in _bills) x.id == id ? b : x];
    return _commit();
  }

  Future<void> removeBill(String id) {
    _bills = [for (final b in _bills) if (b.id != id) b];
    return _commit();
  }

  /// Đã trả kỳ này: chuyển sang kỳ sau. [write] thì ghi luôn vào sổ chi tiêu.
  Future<void> payBill(Bill b, {required bool write}) {
    if (write) {
      _items = [
        ..._items,
        Expense(id: _newId(), amount: b.plan.amount, category: b.category, at: now(), note: b.name)
      ];
    }
    _bills = [for (final x in _bills) x.id == b.id ? b.paid() : x];
    return _commit();
  }

  /// [id] null là khoản vay mới.
  Future<void> saveDebt(
      {String? id,
      required String name,
      required int balance,
      required double rate,
      required int payment,
      required int dueDay}) {
    final old = _debts.where((d) => d.id == id).firstOrNull;
    if (old == null) {
      _debts = [
        ..._debts,
        Debt(id: _newId(), name: name, balance: balance, start: balance, rate: rate, payment: payment, dueDay: dueDay)
      ];
    } else {
      final next = old.copyWith(name: name, balance: balance, rate: rate, payment: payment, dueDay: dueDay);
      _debts = [for (final x in _debts) x.id == id ? next : x];
    }
    return _commit();
  }

  Future<void> removeDebt(String id) {
    _debts = [for (final d in _debts) if (d.id != id) d];
    return _commit();
  }

  /// Trả một khoản vay và ghi vào sổ chi tiêu. Trả về phần lãi và số thực trả.
  Future<({int interest, int amount})> payDebt(Debt d, int amount) async {
    final (next, interest: interest, amount: real) = d.pay(amount, _tag(now()));
    _debts = [for (final x in _debts) x.id == d.id ? next : x];
    _items = [..._items, Expense(id: _newId(), amount: real, category: 'loan', at: now(), note: d.name)];
    await _commit();
    return (interest: interest, amount: real);
  }

  int dueOn(Debt d) => d.dueIn(_tag(now()));

  int get debtTotal => _debts.fold(0, (s, d) => s + d.balance);

  /// Tổng mức trả nợ mỗi tháng theo hợp đồng.
  int get debtPerMonth => _debts.fold(0, (s, d) => s + (d.balance == 0 ? 0 : d.payment));

  /// Tiền phải để dành trong tháng này: khoản vay và hóa đơn tới hạn mà chưa trả.
  int get reserved {
    final t = now(), end = DateTime(t.year, t.month + 1);
    var sum = _debts.fold(0, (s, d) => s + dueOn(d));
    for (final b in _bills) {
      for (var n = b.plan.done; b.plan.occurrence(n).isBefore(end); n++) {
        sum += b.plan.amount;
      }
    }
    return sum;
  }

  Future<void> setDebtPlan({int? extra, bool? highestFirst}) {
    debtExtra = extra ?? debtExtra;
    avalanche = highestFirst ?? avalanche;
    return _commit();
  }

  /// Lấy loại tiền của heo cho người chưa ghi khoản nào.
  void adoptCurrency(String code) {
    if (canChangeCurrency && budget == null) currencyCode = code;
  }

  bool get canChangeCurrency =>
      _items.isEmpty &&
      _wishes.isEmpty &&
      _bills.isEmpty &&
      _debts.isEmpty &&
      debtExtra == 0 && skippedTotal == 0 && hourly == 0 && roundTo == 0 && treatAmount == 0;

  /// Mới nhất trước.
  List<Expense> inMonth(DateTime m) =>
      [for (final e in _items) if (e.at.year == m.year && e.at.month == m.month) e]
        ..sort((a, b) => b.at.compareTo(a.at));

  int totalIn(DateTime m) => inMonth(m).fold(0, (s, e) => s + e.amount);

  /// Nhiều nhất trước.
  List<(SpendCategory, int)> byCategory(DateTime m) {
    final sums = <String, int>{};
    for (final e in inMonth(m)) {
      sums.update(e.category, (v) => v + e.amount, ifAbsent: () => e.amount);
    }
    return [for (final s in sums.entries) (SpendCategory.of(s.key), s.value)]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Còn được tiêu mỗi ngày tới hết tháng, sau khi chừa tiền trả nợ và hóa đơn. Âm là đã vượt ngân sách.
  int? get safePerDay {
    final b = budget, t = now();
    if (b == null) return null;
    final left = b - totalIn(t) - reserved;
    final days = daysBetween(t, DateTime(t.year, t.month + 1));
    return left < 0 ? left : left ~/ days;
  }

  /// Phần dư của một tháng đã qua mà chưa chuyển cho heo.
  int leftoverOf(DateTime m) {
    final b = budget;
    if (b == null || !monthOf(m).isBefore(monthOf(now())) || _swept.contains(_tag(m)) || inMonth(m).isEmpty) return 0;
    final left = b - totalIn(m);
    return left > 0 ? left : 0;
  }

  Future<void> markSwept(DateTime m) {
    _swept.add(_tag(m));
    return _commit();
  }

  String _tag(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';

  /// Có tháng đã qua nào ghi chi tiêu mà không vượt ngân sách không.
  bool get keptABudget {
    final b = budget;
    if (b == null) return false;
    final months = {for (final e in _items) monthOf(e.at)};
    return months.any((m) => m.isBefore(monthOf(now())) && totalIn(m) <= b);
  }

  Future<void> eraseAll() async {
    _items = [];
    _swept = {};
    _wishes = [];
    _bills = [];
    _debts = [];
    avalanche = true;
    debtExtra = skippedTotal = hourly = roundTo = treatAmount = 0;
    treatCategory = null;
    budget = null;
    categoryBudgets = {};
    final p = await SharedPreferences.getInstance();
    await p.remove(_badKey);
    await _commit();
  }
}
