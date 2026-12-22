import 'dart:async';

import 'package:daily_horoscope_plus/screens/paywall_screen.dart';
import 'package:daily_horoscope_plus/services/premium_service.dart';
import 'package:daily_horoscope_plus/services/store_backend.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _weekly = 'com.nicepeople.smarthoro.pro.weekly';

SubPlan _plan(PlanPeriod period, double price, {int trial = 0}) {
  final id = 'com.nicepeople.smarthoro.pro.${period.name}';
  return SubPlan(
    id: id,
    period: period,
    price: price,
    priceString: '\$$price',
    trialDays: trial,
    product: ProductDetails(
        id: id, title: '', description: '', price: '\$$price', rawPrice: price, currencyCode: 'USD'),
  );
}

/// Cửa hàng giả: mỗi lần mua trả về [next].
class _FakeStore implements StoreBackend {
  final _events = StreamController<StoreEvent>.broadcast();
  Object? planError;
  Object? entitlementError;
  Object? buyError;
  StoreEvent? next;
  List<StoreEntitlement> owned = [];
  int planLoads = 0;
  SubPlan? bought;

  void push(StoreEvent e) => _events.add(e);

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Future<List<SubPlan>> plans() async {
    planLoads++;
    if (planError != null) throw planError!;
    // Cố tình sai thứ tự: app phải tự sắp xếp.
    return [
      _plan(PlanPeriod.yearly, 179.99),
      _plan(PlanPeriod.weekly, 19.99, trial: 3),
      _plan(PlanPeriod.monthly, 49.99),
    ];
  }

  @override
  Future<List<StoreEntitlement>> entitlements() async {
    if (entitlementError != null) throw entitlementError!;
    return owned;
  }

  @override
  Future<void> buy(SubPlan plan) async {
    bought = plan;
    if (buyError != null) throw buyError!;
    push(next!);
  }

  @override
  Future<void> sync() async {}
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 50));

DateTime _in(Duration d) => DateTime.now().add(d);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeStore store;
  late PremiumService p;

  setUp(() {
    store = _FakeStore();
    p = PremiumService(backend: store);
  });
  tearDown(() => p.dispose());

  Future<void> pump(WidgetTester t) async {
    await p.init();
    await t.pumpWidget(ChangeNotifierProvider<PremiumService>.value(
        value: p, child: const MaterialApp(home: PaywallScreen())));
    await t.pump(const Duration(milliseconds: 100));
  }

  group('mua gói', () {
    test('thành công thì mở PRO', () async {
      await p.init();
      store.next = StoreEvent(StoreEventStatus.purchased,
          entitlement: StoreEntitlement(_weekly, _in(const Duration(days: 3))));
      expect(await p.buy(p.plans.first), isNull);
      expect(p.isPremium, isTrue);
      expect(p.activeProductId, _weekly);
      expect(p.busy, isFalse);
      // Danh sách quyền chưa kịp cập nhật ngay sau khi mua: không được khóa lại.
      await p.refresh();
      expect(p.isPremium, isTrue);
    });

    test('hủy thì không báo lỗi và không mở PRO', () async {
      await p.init();
      store.next = const StoreEvent(StoreEventStatus.cancelled);
      expect(await p.buy(p.plans.first), isNull);
      expect(p.isPremium, isFalse);
    });

    test('chờ duyệt (Ask to Buy) thì báo và chưa mở PRO', () async {
      await p.init();
      store.next = const StoreEvent(StoreEventStatus.pending);
      expect(await p.buy(p.plans.first), contains('waiting for approval'));
      expect(p.isPremium, isFalse);
      // Phụ huynh duyệt sau đó.
      store.owned = [StoreEntitlement(_weekly, _in(const Duration(days: 7)))];
      store.push(StoreEvent(StoreEventStatus.purchased, entitlement: store.owned.first));
      await _settle();
      expect(p.isPremium, isTrue);
    });

    test('cửa hàng báo lỗi thì hiện thông báo và mở lại nút', () async {
      await p.init();
      store.buyError = PlatformException(code: 'x', message: 'Store down');
      expect(await p.buy(p.plans.first), 'Store down');
      expect(p.busy, isFalse);
    });
  });

  group('quyền PRO', () {
    test('còn hạn thì mở lúc khởi động, hết hạn thì khóa', () async {
      store.owned = [StoreEntitlement(_weekly, _in(const Duration(days: 1)))];
      await p.init();
      expect(p.isPremium, isTrue);
      store.owned = [];
      await p.refresh();
      expect(p.isPremium, isFalse);
    });

    test('mất mạng/lỗi thì giữ nguyên PRO đang có', () async {
      store.owned = [StoreEntitlement(_weekly, _in(const Duration(days: 1)))];
      await p.init();
      store.entitlementError = Exception('offline');
      await p.refresh();
      expect(p.isPremium, isTrue);
    });

    test('giao dịch hoàn tiền đến ngoài lúc mua không mở PRO', () async {
      await p.init();
      store.push(StoreEvent(StoreEventStatus.purchased,
          entitlement: StoreEntitlement(_weekly, _in(const Duration(days: 5)))));
      await _settle();
      expect(p.isPremium, isFalse);
    });

    test('khôi phục', () async {
      await p.init();
      expect(await p.restore(), 'No previous purchases found.');
      store.owned = [StoreEntitlement(_weekly, _in(const Duration(days: 1)))];
      expect(await p.restore(), 'PRO restored.');
      expect(p.isPremium, isTrue);
    });
  });

  group('màn PRO', () {
    testWidgets('tải gói lỗi: hiện lỗi, bấm thử lại thì hiện gói', (t) async {
      store.planError = PlatformException(code: 'storekit2_products_error');
      await pump(t);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Code: storekit2_products_error'), findsOneWidget);
      store.planError = null;
      await t.tap(find.text('Try Again'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Weekly'), findsOneWidget);
      expect(find.text('Start Free Trial'), findsOneWidget);
    });

    testWidgets('chọn gói năm thì giữ gói năm và mua đúng gói năm', (t) async {
      await pump(t);
      expect(find.textContaining('3-day free trial, then'), findsOneWidget);
      await t.tap(find.text('Yearly'));
      await t.pump(const Duration(milliseconds: 100));
      p.notifyListeners();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining(r'$179.99 per year'), findsOneWidget);
      store.next = const StoreEvent(StoreEventStatus.cancelled);
      await t.tap(find.text('Subscribe'));
      await t.pump(const Duration(milliseconds: 100));
      expect(store.bought?.period, PlanPeriod.yearly);
    });
  });
}
