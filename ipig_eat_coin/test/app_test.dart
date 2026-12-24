// Đi qua các luồng chính bằng giao diện thật.
import 'package:flutter_test/flutter_test.dart';
import 'package:ipig_eat_coin/main.dart';
import 'package:ipig_eat_coin/models/goal.dart';
import 'package:ipig_eat_coin/screens/home_screen.dart';
import 'package:ipig_eat_coin/screens/paywall_screen.dart';
import 'package:ipig_eat_coin/services/goal_store.dart';
import 'package:ipig_eat_coin/services/premium_service.dart';
import 'package:ipig_eat_coin/services/store_backend.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sim_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GoalStore store;
  late PremiumService premium;
  late DateTime now;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> open(WidgetTester t, {bool pro = false}) async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 3, 1, 9);
    store = GoalStore(clock: () => now, schedule: (_) async {});
    final sim = SimStore();
    if (pro) sim.grant(PlanPeriod.yearly);
    premium = PremiumService(backend: sim);
    await premium.init();
    await t.pumpWidget(PiggyApp(store: store, premium: premium));
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    premium.dispose();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(f);
    await settle(t);
  }

  Future<void> tapText(WidgetTester t, String s) => tap(t, find.text(s));

  /// Danh sách cuộn chỉ dựng phần đang thấy, nên phải cuộn tới nút.
  Future<void> scrollTap(WidgetTester t, String s) async {
    await t.scrollUntilVisible(find.text(s), 150, scrollable: find.byType(Scrollable).first);
    await tapText(t, s);
  }

  Future<Goal> seed({int target = 10000, int days = 10, GoalKind kind = GoalKind.flexible, int unit = 0}) =>
      store.create(name: 'Trip', target: target, currencyCode: 'USD', end: addDays(now, days - 1), kind: kind, unitAmount: unit);

  testWidgets('tạo heo, bỏ tiền, lấy ra, xóa một khoản', (t) async {
    await open(t);
    await tapText(t, 'Set a savings goal');
    await scrollTap(t, 'Start saving');
    expect(store.active, isEmpty, reason: 'thiếu tên và số tiền thì không tạo');
    await t.scrollUntilVisible(find.byKey(const Key('name')), -150, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.byKey(const Key('name')), 'New bike');
    await t.enterText(find.byKey(const Key('target')), '1000');
    await settle(t);
    expect(find.text(r'About $10 a day for 100 days.'), findsOneWidget);
    await scrollTap(t, 'Start saving');
    expect(find.text('Feed your piggy today'), findsOneWidget);

    await tapText(t, 'Feed the piggy');
    expect(find.widgetWithText(TextField, '10'), findsOneWidget, reason: 'điền sẵn số hôm nay');
    await tapText(t, 'Save');
    expect(store.selected!.saved, 1000);
    expect(find.text('Piggy is full for today'), findsOneWidget);
    expect(find.text('1-day streak'), findsOneWidget);

    await tapText(t, 'Take money out');
    await t.enterText(find.byKey(const Key('amount')), '11');
    await tapText(t, 'Take out');
    expect(find.text(r'The piggy only has $10'), findsOneWidget);
    await t.enterText(find.byKey(const Key('amount')), '4');
    await tapText(t, 'Take out');
    expect(store.selected!.saved, 600);

    await tap(t, find.byTooltip('Delete entry').first);
    await tapText(t, 'Delete');
    expect(store.selected!.saved, 1000);
    await close(t);
  });

  testWidgets('hôm nay bỏ thiếu thì mai tự chia lại', (t) async {
    await open(t);
    await seed();
    await settle(t);
    expect(find.text(r'$10'), findsOneWidget);
    now = addDays(now, 5);
    await store.select(store.selected!.id);
    await settle(t);
    expect(find.text(r'$20'), findsOneWidget);
    expect(find.textContaining(r'$50 behind plan'), findsOneWidget);
    now = addDays(now, 10);
    await store.select(store.selected!.id);
    await settle(t);
    expect(find.text('Past the date'), findsOneWidget);
    expect(find.text('Change the date'), findsOneWidget);
    await close(t);
  });

  testWidgets('bản miễn phí: heo thứ hai và thử thách mở màn PRO', (t) async {
    await open(t);
    await tapText(t, 'Set a savings goal');
    await tapText(t, '52-week challenge');
    expect(find.byType(PaywallScreen), findsOneWidget);
    await tap(t, find.byTooltip('Close'));
    await seed();
    await tap(t, find.byTooltip('Back'));
    await tapText(t, 'Trip');
    await tapText(t, 'New piggy');
    expect(find.byType(PaywallScreen), findsOneWidget);
    await close(t);
  });

  testWidgets('hết PRO vẫn dùng được các heo đã tạo', (t) async {
    await open(t);
    await seed();
    final second = await store.create(name: 'Second', target: 500, currencyCode: 'USD', end: now);
    await settle(t);
    await tapText(t, 'Second');
    await tapText(t, 'Trip');
    expect(store.selected!.name, 'Trip');
    await store.addEntry(second.id, 100);
    expect(store.byId(second.id)!.saved, 100);
    await close(t);
  });

  testWidgets('PRO: tạo thử thách 52 tuần, điền và bỏ một ô', (t) async {
    await open(t, pro: true);
    await tapText(t, 'Set a savings goal');
    await tapText(t, '52-week challenge');
    await t.enterText(find.byKey(const Key('name')), 'Year');
    await settle(t);
    await t.scrollUntilVisible(find.textContaining(r'You finish with $1,378.'), 150,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining(r'You finish with $1,378.'), findsOneWidget);
    await scrollTap(t, 'Start saving');
    expect(store.selected!.target, 137800);
    await tap(t, find.text('3'));
    await tapText(t, r'Save $3');
    expect(store.selected!.filledSlots, {3});
    await tap(t, find.text('3'));
    await tapText(t, 'Empty it');
    expect(store.selected!.saved, 0);
    await close(t);
  });

  testWidgets('đạt mục tiêu, đập heo, bắt đầu heo mới không cần PRO', (t) async {
    await open(t);
    final g = await seed(target: 1000, days: 1);
    await store.addEntry(g.id, 1000);
    await settle(t);
    await tapText(t, 'Break the piggy');
    expect(find.text('Trip, saved in 1 day'), findsOneWidget);
    await tapText(t, 'Finish and enjoy it');
    expect(store.finished.length, 1);
    await tapText(t, 'Set a savings goal');
    expect(find.text('New piggy'), findsOneWidget);
    await close(t);
  });

  testWidgets('thống kê và xóa hết dữ liệu', (t) async {
    await open(t, pro: true);
    final g = await seed();
    await store.addEntry(g.id, 2500);
    await settle(t);
    await tap(t, find.byTooltip('Insights'));
    expect(find.text('Done by Mar 4, 2027'), findsOneWidget);
    await tap(t, find.byTooltip('Back'));
    await tap(t, find.byTooltip('Settings'));
    await scrollTap(t, 'Erase all data');
    await tapText(t, 'Erase');
    expect(find.text('Meet your piggy bank'), findsOneWidget);
    await close(t);
  });

  testWidgets('màn nhỏ, chữ to: không tràn', (t) async {
    t.view.physicalSize = const Size(320 * 2, 568 * 2);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t, pro: true);
    final g = await seed(target: 123456789);
    await store.addEntry(g.id, 12345678);
    await settle(t);
    expect(find.byType(HomeScreen), findsOneWidget);
    await tap(t, find.byTooltip('Insights'));
    await tap(t, find.byTooltip('Back'));
    await tap(t, find.byTooltip('Settings'));
    await tap(t, find.byTooltip('Back'));
    await tapText(t, 'Trip');
    await tapText(t, 'New piggy');
    await scrollTap(t, 'Start saving');
    await close(t);
  });
}
