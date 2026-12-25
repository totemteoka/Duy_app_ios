// Kịch bản đủ vòng đời cho cả 3 gói, đi qua giao diện thật của app. Cửa hàng là giả lập:
// giao dịch thật chỉ thử được bằng Sandbox trên iPhone.

import 'package:limbry/game/life.dart';
import 'package:limbry/main.dart';
import 'package:limbry/screens/paywall_screen.dart';
import 'package:limbry/services/app_store.dart';
import 'package:limbry/services/premium_service.dart';
import 'package:limbry/services/store_backend.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sim_store.dart';

const _tick = Duration(milliseconds: 60);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SimStore store;
  late PremiumService p;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(_tick);
    }
  }

  Future<void> openApp(WidgetTester t, {bool trialUsed = false}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390, 844); // cỡ iPhone thường
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    store = SimStore()..trialUsed = trialUsed;
    p = PremiumService(backend: store);
    await p.init();
    await t.pumpWidget(LimbryApp(store: AppStore()..onboarded = true, life: LifeStore(), premium: p));
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    p.dispose();
  }

  Future<void> openSettings(WidgetTester t) async {
    if (find.byTooltip('Settings').evaluate().isEmpty) return; // đang ở màn Settings rồi
    await t.tap(find.byTooltip('Settings'));
    await settle(t);
  }

  Future<void> choose(WidgetTester t, PlanPeriod plan) async {
    await openSettings(t);
    await t.tap(find.text('Get Limbry PRO'));
    await settle(t);
    final name = '${plan.name[0].toUpperCase()}${plan.name.substring(1)}';
    // Chữ của môi trường test rộng hơn thật nên gói cuối có thể nằm dưới mép.
    await t.scrollUntilVisible(find.text(name), 60, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await t.tap(find.text(name));
    await settle(t);
  }

  Future<void> confirm(WidgetTester t, PlanPeriod plan) async {
    await t.tap(find.text(plan == PlanPeriod.weekly && !store.trialUsed ? 'Start Free Trial' : 'Subscribe'));
    await settle(t);
  }

  const billing = {
    PlanPeriod.weekly: r'3-day free trial, then $16.99 per week. Auto-renews until cancelled.',
    PlanPeriod.monthly: r'$44.99 per month. Auto-renews until cancelled.',
    PlanPeriod.yearly: r'$159.99 per year. Auto-renews until cancelled.',
  };

  for (final plan in PlanPeriod.values) {
    group('gói ${plan.name}', () {
      testWidgets('hủy, chờ duyệt, lỗi, rồi mua được', (t) async {
        await openApp(t);
        await choose(t, plan);
        expect(find.text(billing[plan]!), findsOneWidget);

        store.next = StoreEventStatus.cancelled;
        await confirm(t, plan);
        expect(p.isPremium, isFalse);
        expect(find.byType(PaywallScreen), findsOneWidget, reason: 'hủy thì ở lại màn PRO');
        expect(find.byType(SnackBar), findsNothing, reason: 'người dùng tự hủy thì không báo lỗi');

        store.next = StoreEventStatus.failed;
        await confirm(t, plan);
        expect(find.text('Card declined'), findsOneWidget);
        expect(p.isPremium, isFalse);
        ScaffoldMessenger.of(t.element(find.byType(PaywallScreen))).clearSnackBars();
        await settle(t);

        store.next = StoreEventStatus.pending;
        await confirm(t, plan);
        expect(find.textContaining('waiting for approval'), findsOneWidget);
        expect(p.isPremium, isFalse);
        ScaffoldMessenger.of(t.element(find.byType(PaywallScreen))).clearSnackBars();
        await settle(t);

        store.next = StoreEventStatus.purchased;
        await confirm(t, plan);
        expect(store.lastBought, plan);
        expect(p.isPremium, isTrue);
        expect(p.activeProductId, 'com.honghoa.limbry.pro.${plan.name}');
        expect(find.byType(PaywallScreen), findsNothing, reason: 'mua xong thì quay lại app');
        expect(find.text('Limbry PRO is on'), findsOneWidget);
        await close(t);
      });

      testWidgets('phụ huynh duyệt sau thì tự mở PRO', (t) async {
        await openApp(t);
        await choose(t, plan);
        store.next = StoreEventStatus.pending;
        await confirm(t, plan);
        store.grant(plan);
        await settle(t);
        expect(p.isPremium, isTrue);
        await close(t);
      });

      testWidgets('gia hạn giữ PRO; hết hạn thì khóa; mở lại app vẫn đúng', (t) async {
        await openApp(t);
        store.grant(plan);
        await settle(t);
        final first = p.expiresAt!;
        store.renew();
        await settle(t);
        expect(p.isPremium, isTrue);
        expect(p.expiresAt!.isAfter(first), isTrue);

        final again = PremiumService(backend: store); // như tắt app mở lại
        await again.init();
        expect(again.isPremium, isTrue);
        again.dispose();

        store.expire();
        await p.refresh();
        await settle(t);
        expect(p.isPremium, isFalse);
        await openSettings(t);
        expect(find.text('Get Limbry PRO'), findsOneWidget);
        await close(t);
      });

      testWidgets('hoàn tiền thì khóa ngay', (t) async {
        await openApp(t);
        store.grant(plan);
        await settle(t);
        expect(p.isPremium, isTrue);
        store.refund();
        await settle(t);
        expect(p.isPremium, isFalse);
        await close(t);
      });

      testWidgets('khôi phục trên máy mới', (t) async {
        await openApp(t);
        await choose(t, plan);
        store.ownElsewhere(plan);
        await t.tap(find.text('Restore Purchases'));
        await settle(t);
        expect(p.isPremium, isTrue);
        expect(p.activeProductId, endsWith(plan.name));
        await close(t);
      });
    });
  }

  for (final (from, to) in [
    (PlanPeriod.weekly, PlanPeriod.monthly), (PlanPeriod.monthly, PlanPeriod.yearly), (PlanPeriod.weekly, PlanPeriod.yearly),
  ]) {
    testWidgets('nâng ${from.name} lên ${to.name}', (t) async {
      await openApp(t);
      store.grant(from);
      await settle(t);
      store.switchTo(to); // đổi gói trong mục Subscriptions của cửa hàng
      await settle(t);
      expect(p.isPremium, isTrue);
      expect(p.activeProductId, endsWith(to.name));
      await close(t);
    });
  }

  testWidgets('đã dùng thử rồi thì không mời dùng thử nữa', (t) async {
    await openApp(t, trialUsed: true);
    await choose(t, PlanPeriod.weekly);
    expect(find.textContaining('trial,'), findsNothing);
    expect(find.text('Subscribe'), findsOneWidget);
    await close(t);
  });

  testWidgets('dùng thử xong rồi mất gói ngay trong lúc mở app: không mời dùng thử lần hai', (t) async {
    await openApp(t);
    await choose(t, PlanPeriod.weekly);
    await confirm(t, PlanPeriod.weekly);
    expect(p.isPremium, isTrue);
    store.refund();
    // Ngay sau khi mua app chưa vội khóa; hoàn tiền thật luôn đến muộn hơn một phút.
    p.debugForgetGrant();
    await p.refresh();
    await settle(t);
    expect(p.isPremium, isFalse);
    await choose(t, PlanPeriod.weekly);
    expect(find.text('Start Free Trial'), findsNothing);
    expect(find.text('Subscribe'), findsOneWidget);
    await close(t);
  });

  testWidgets('khôi phục khi chưa mua gì', (t) async {
    await openApp(t);
    await choose(t, PlanPeriod.yearly);
    await t.tap(find.text('Restore Purchases'));
    await settle(t);
    expect(find.text('No previous purchases found.'), findsOneWidget);
    expect(p.isPremium, isFalse);
    await close(t);
  });

  testWidgets('mất mạng khi mua: báo lỗi, bấm lại được', (t) async {
    await openApp(t);
    await choose(t, PlanPeriod.monthly);
    store.buyError = PlatformException(code: 'net', message: 'No internet connection');
    await confirm(t, PlanPeriod.monthly);
    expect(find.text('No internet connection'), findsOneWidget);
    expect(p.busy, isFalse);
    store
      ..buyError = null
      ..next = StoreEventStatus.purchased;
    ScaffoldMessenger.of(t.element(find.byType(PaywallScreen))).clearSnackBars();
    await settle(t);
    await confirm(t, PlanPeriod.monthly);
    expect(p.isPremium, isTrue);
    await close(t);
  });
}
