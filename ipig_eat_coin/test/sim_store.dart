import 'dart:async';

import 'package:ipig_eat_coin/services/store_backend.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// Cửa hàng giả lập có trạng thái: nhớ gói đang có, gia hạn, hết hạn, hoàn tiền, đổi gói.
/// Dùng cho kịch bản test và tool/store_demo.dart, không nằm trong app phát hành.
class SimStore implements StoreBackend {
  static const prices = {PlanPeriod.weekly: 16.99, PlanPeriod.monthly: 44.99, PlanPeriod.yearly: 159.99};
  static const _days = {PlanPeriod.weekly: 7, PlanPeriod.monthly: 30, PlanPeriod.yearly: 365};
  static String idOf(PlanPeriod p) => 'com.nicepeople.voicechanger.pro.${p.name}';

  final _events = StreamController<StoreEvent>.broadcast();
  bool trialUsed = false;
  Object? buyError;
  StoreEventStatus next = StoreEventStatus.purchased;
  PlanPeriod? lastBought;

  /// Hỏi người dùng kết quả của lần mua (bản demo hiện một bảng để chọn).
  Future<StoreEventStatus> Function(SubPlan)? ask;

  (PlanPeriod, DateTime)? _owned;
  (PlanPeriod, DateTime)? _elsewhere;

  DateTime _until(PlanPeriod p) =>
      DateTime.now().add(Duration(days: p == PlanPeriod.weekly && !trialUsed ? 3 : _days[p]!));

  StoreEvent _bought() => StoreEvent(StoreEventStatus.purchased,
      entitlement: StoreEntitlement(idOf(_owned!.$1), _owned!.$2));

  void grant(PlanPeriod p) {
    _owned = (p, _until(p));
    trialUsed = true;
    _events.add(_bought());
  }

  void renew() {
    final (p, d) = _owned!;
    _owned = (p, d.add(Duration(days: _days[p]!)));
    _events.add(_bought());
  }

  void switchTo(PlanPeriod p) => grant(p);
  void expire() => _owned = null;

  /// Cửa hàng báo giao dịch đã đổi (bị thu hồi), danh sách quyền trở nên trống.
  void refund() {
    final e = _bought();
    _owned = null;
    _events.add(e);
  }

  void ownElsewhere(PlanPeriod p) => _elsewhere = (p, _until(p));

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Future<List<SubPlan>> plans() async => [
        for (final e in prices.entries)
          SubPlan(
              id: idOf(e.key), period: e.key, price: e.value, priceString: '\$${e.value}',
              trialDays: e.key == PlanPeriod.weekly && !trialUsed ? 3 : 0,
              product: ProductDetails(
                  id: idOf(e.key), title: '', description: '', price: '\$${e.value}', rawPrice: e.value, currencyCode: 'USD')),
      ];

  @override
  Future<List<StoreEntitlement>> entitlements() async {
    final o = _owned;
    return o == null || o.$2.isBefore(DateTime.now()) ? [] : [StoreEntitlement(idOf(o.$1), o.$2)];
  }

  @override
  Future<void> buy(SubPlan plan) async {
    if (buyError != null) throw buyError!;
    final r = await ask?.call(plan) ?? next;
    if (r == StoreEventStatus.purchased) {
      lastBought = plan.period;
      return grant(plan.period);
    }
    _events.add(StoreEvent(r, message: r == StoreEventStatus.failed ? 'Card declined' : null));
  }

  @override
  Future<void> sync() async => _owned ??= _elsewhere;
}
