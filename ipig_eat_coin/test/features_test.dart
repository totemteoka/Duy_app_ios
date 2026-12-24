// Tính năng mở rộng: tự để dành, huy hiệu, chi tiêu, danh sách chờ, khóa app, CSV.
import 'package:flutter_test/flutter_test.dart';
import 'package:ipig_eat_coin/main.dart';
import 'package:ipig_eat_coin/models/awards.dart';
import 'package:ipig_eat_coin/models/goal.dart';
import 'package:ipig_eat_coin/models/recurring.dart';
import 'package:ipig_eat_coin/screens/paywall_screen.dart';
import 'package:ipig_eat_coin/services/csv_export.dart';
import 'package:ipig_eat_coin/services/goal_store.dart';
import 'package:ipig_eat_coin/services/premium_service.dart';
import 'package:ipig_eat_coin/services/reminder_planner.dart';
import 'package:ipig_eat_coin/services/store_backend.dart';
import 'package:ipig_eat_coin/widgets/lock_gate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sim_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  late GoalStore store;

  GoalStore fresh() => GoalStore(clock: () => now, schedule: (_) async {});

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 1, 31, 9);
    store = fresh();
  });

  Future<Goal> goal({int target = 100000, Recurring? r, GoalKind kind = GoalKind.flexible, int unit = 0, bool reverse = false}) =>
      store.create(
          name: 'Trip',
          target: kind == GoalKind.flexible ? target : Goal.challengeTarget(kind, unit),
          currencyCode: 'USD',
          end: kind == GoalKind.flexible ? addDays(now, 365) : Goal.challengeEnd(kind, now),
          kind: kind,
          unitAmount: unit,
          reverse: reverse,
          recurring: r);

  group('tự để dành', () {
    test('ngày 31 hằng tháng không bị trôi, ghi bù khi lâu không mở app', () async {
      final g = await goal(r: Recurring(every: Every.month, amount: 1000, first: DateTime(2027, 1, 31)));
      expect(store.byId(g.id)!.saved, 1000);
      now = DateTime(2027, 4, 30, 9);
      await store.applyRecurring();
      expect([for (final e in store.byId(g.id)!.entries) (e.at.month, e.at.day)], [(1, 31), (2, 28), (3, 31), (4, 30)]);
      await store.applyRecurring();
      expect(store.byId(g.id)!.entries.length, 4, reason: 'chạy lại không ghi trùng');
    });

    test('heo đầy thì dừng, tăng mục tiêu không bị ghi bù', () async {
      final g = await goal(target: 2000, r: Recurring(every: Every.day, amount: 1000, first: DateTime(2027, 2, 1)));
      now = DateTime(2027, 2, 10, 9);
      await store.applyRecurring();
      expect(store.byId(g.id)!.saved, 2000);
      await store.update(store.byId(g.id)!.copyWith(target: 9000));
      expect(store.byId(g.id)!.saved, 2000);
      now = DateTime(2027, 2, 11, 9);
      await store.applyRecurring();
      expect(store.byId(g.id)!.saved, 3000);
    });

    test('lưu rồi mở lại vẫn còn', () async {
      await goal(r: Recurring(every: Every.week, amount: 500, first: DateTime(2027, 2, 3)));
      final again = fresh();
      await again.load();
      expect(again.selected!.recurring!.next, DateTime(2027, 2, 3));
      expect(again.selected!.recurring!.every, Every.week);
    });
  });

  group('thử thách mới', () {
    test('365 ngày và chạy ngược cộng đúng tổng', () async {
      for (final kind in GoalKind.values.where((k) => k != GoalKind.flexible)) {
        for (final rev in [false, true]) {
          final g = await goal(kind: kind, unit: 7, reverse: rev);
          final sum = [for (var n = 1; n <= g.slots; n++) g.slotValue(n)].fold(0, (a, b) => a + b);
          expect(sum, g.target, reason: '$kind $rev');
        }
      }
      expect(Goal.challengeTarget(GoalKind.penny365, 1), 66795);
    });

    test('nhanh chậm của thử thách chạy ngược', () async {
      final g = await goal(kind: GoalKind.week52, unit: 100, reverse: true);
      expect(g.slotValue(1), 5200);
      expect(g.aheadBy(addDays(now, 7)), -5200);
      expect(g.aheadBy(addDays(now, 14)), -(5200 + 5100));
    });
  });

  group('huy hiệu và cấp', () {
    test('chuỗi ngày, cấp, và không mất khi xóa heo', () async {
      final g = await goal();
      for (var i = 0; i < 3; i++) {
        await store.addEntry(g.id, 100);
        now = addDays(now, 1);
      }
      expect(store.awards.keys, containsAll(['first', 'streak3']));
      expect(store.level, 2);
      expect(store.takeFreshAwards().length, 2);
      expect(store.takeFreshAwards(), isEmpty);
      await store.delete(g.id);
      final again = fresh();
      await again.load();
      expect(again.awards.keys, containsAll(['first', 'streak3']));
      expect(again.level, 2);
      expect(again.takeFreshAwards(), isEmpty, reason: 'mở lại không báo lần nữa');
      await again.eraseAll();
      expect(again.awards, isEmpty);
      expect(again.level, 1);
    });

    test('chuỗi dài nhất tính cả quãng đã đứt', () async {
      final g = await goal();
      for (final d in [0, 1, 2, 3, 6, 7]) {
        now = DateTime(2027, 3, 1 + d, 9);
        await store.addEntry(g.id, 100);
      }
      expect(bestStreakOf(store.active), 4);
    });
  });

  group('chi tiêu', () {
    test('ngân sách, mức mỗi ngày, phần dư tháng trước', () async {
      final s = store.spend;
      await s.setBudget(total: 30000, categories: {}, currency: 'USD');
      await store.addExpense(10000, 'food');
      expect(s.safePerDay, 20000, reason: 'ngày 31 là ngày cuối tháng');
      expect(s.leftoverOf(now), 0, reason: 'tháng chưa hết thì chưa có phần dư');
      now = DateTime(2027, 2, 1, 9);
      expect(s.leftoverOf(DateTime(2027, 1)), 20000);
      expect(s.safePerDay, 30000 ~/ 28);
      await store.addExpense(31000, 'bills');
      expect(s.safePerDay, -1000);
      expect(store.awards.keys, contains('budget'));
      await s.markSwept(DateTime(2027, 1));
      expect(s.leftoverOf(DateTime(2027, 1)), 0);
      final again = fresh();
      await again.load();
      expect(again.spend.items.length, 2);
      expect(again.spend.leftoverOf(DateTime(2027, 1)), 0);
    });

    test('làm tròn và phụ thu đi vào heo', () async {
      final g = await goal();
      await store.spend.setRules(round: 100, category: 'food', treat: 200);
      expect(await store.addExpense(475, 'food'), 225);
      expect(await store.addExpense(500, 'bills'), 0);
      expect(await store.addExpense(501, 'bills'), 99);
      expect(store.byId(g.id)!.saved, 324);
    });

    test('khác loại tiền thì không bỏ nhầm vào heo', () async {
      await store.create(name: 'Nha', target: 1000000, currencyCode: 'VND', end: addDays(now, 30));
      await store.spend.setRules(round: 100);
      expect(await store.addExpense(475, 'food'), 0);
      expect(store.selected!.saved, 0);
    });

    test('nhắc khi món chờ tới hạn', () async {
      await store.spend.addWish('Shoes', 9000, 3);
      final r = planWishes(store.spend.wishes, now, 8, 0);
      expect(r.single.at, DateTime(2027, 2, 3, 8));
    });

    test('CSV: dấu phẩy, ngoặc kép và công thức', () async {
      final g = await goal();
      await store.addEntry(g.id, 123450, note: 'a, "b"');
      await store.addExpense(1005, 'food', note: '=1+1');
      final lines = buildCsv(store.active, store.spend).split('\r\n');
      expect(lines[1], '2027-01-31,Saved,Trip,1234.50,USD,"a, ""b"""');
      expect(lines[2], "2027-01-31,Spent,Eating out,-10.05,USD,'=1+1");
    });
  });

  group('giao diện', () {
    late PremiumService premium;

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    Future<void> open(WidgetTester t, {bool pro = false}) async {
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
      await settle(t);
      await t.tap(f);
      await settle(t);
    }

    testWidgets('ghi chi tiêu, sửa, xóa, đặt ngân sách', (t) async {
      await open(t);
      await tap(t, find.text('Spending'));
      await tap(t, find.text('Expense'));
      await t.enterText(find.byKey(const Key('amount')), '12.50');
      await t.enterText(find.byKey(const Key('note')), 'Pizza');
      await tap(t, find.text('Save'));
      expect(store.spend.items.single.amount, 1250);
      await tap(t, find.byTooltip('Budget'));
      await t.enterText(find.byKey(const Key('budget')), '100');
      expect(find.text('Open category limits'), findsOneWidget);
      await tap(t, find.text('Save budget'));
      expect(find.text(r'spent of $100'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Pizza'), 150, scrollable: find.byType(Scrollable).first);
      await tap(t, find.text('Pizza'));
      await tap(t, find.text('Delete expense'));
      expect(store.spend.items, isEmpty);
      await close(t);
    });

    testWidgets('danh sách chờ: bỏ qua thì tiền vào heo, mua thì ghi chi tiêu', (t) async {
      final g = await goal();
      await store.spend.addWish('Shoes', 9000, 3);
      await store.spend.addWish('Lamp', 2000, 1);
      await open(t);
      await tap(t, find.text('Spending'));
      await tap(t, find.text('Think it over'));
      await tap(t, find.text('Skip it').last); // Shoes, hạn xa hơn nên đứng sau
      await tap(t, find.text('Feed the piggy'));
      expect(store.byId(g.id)!.saved, 9000);
      expect(store.spend.skippedTotal, 9000);
      await tap(t, find.text('I bought it'));
      expect(store.spend.items.single.note, 'Lamp');
      expect(store.spend.wishes, isEmpty);
      await close(t);
    });

    testWidgets('bản miễn phí: luật tự để dành, đồ chưa đạt và CSV mở màn PRO', (t) async {
      await goal();
      await open(t);
      for (final (tab, item) in [('Spending', 'Save while you spend'), ('Awards', 'Crown')]) {
        await tap(t, find.text(tab));
        await tap(t, find.text(item));
        expect(find.byType(PaywallScreen), findsOneWidget, reason: item);
        await tap(t, find.byTooltip('Close'));
      }
      expect(store.selected!.outfit, 0);
      await close(t);
    });

    testWidgets('PRO: mặc đồ, đặt tự để dành hằng tuần', (t) async {
      await goal();
      await open(t, pro: true);
      await tap(t, find.text('Awards'));
      await tap(t, find.text('Crown'));
      expect(store.selected!.outfit, 7);
      await tap(t, find.text('Piggy'));
      await tap(t, find.text('Trip'));
      await tap(t, find.byTooltip('Options for Trip'));
      await tap(t, find.text('Edit'));
      await tap(t, find.text('Every week'));
      await t.scrollUntilVisible(find.text('Save changes'), 200, scrollable: find.byType(Scrollable).first);
      await tap(t, find.text('Save changes'));
      expect(store.selected!.recurring, isNull, reason: 'chưa nhập số tiền');
      await t.scrollUntilVisible(find.byKey(const Key('auto')), -200, scrollable: find.byType(Scrollable).first);
      await t.enterText(find.byKey(const Key('auto')), '25');
      await t.scrollUntilVisible(find.text('Save changes'), 200, scrollable: find.byType(Scrollable).first);
      await tap(t, find.text('Save changes'));
      expect(store.selected!.recurring!.amount, 2500);
      expect(store.selected!.outfit, 7, reason: 'sửa heo không làm mất đồ');
      await close(t);
    });

    testWidgets('màn nhỏ, chữ to: các màn mới không tràn', (t) async {
      t.view.physicalSize = const Size(320 * 2, 568 * 2);
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final g = await goal();
      await store.addEntry(g.id, 1234567);
      await store.spend.setBudget(total: 12345678, categories: {'food': 1000000}, currency: 'USD');
      await store.addExpense(2345678, 'food');
      await store.spend.addWish('A very long thing to want for once', 1234567, 3);
      await store.spend.setHourly(1500);
      await open(t, pro: true);
      await tap(t, find.text('Spending'));
      for (var i = 0; i < 6; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await settle(t);
      }
      await tap(t, find.text('Expense'));
      await t.tapAt(const Offset(20, 40));
      await settle(t);
      await tap(t, find.text('Awards'));
      for (var i = 0; i < 6; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await settle(t);
      }
      await close(t);
    });

    testWidgets('khóa app: che nội dung tới khi xác nhận đúng', (t) async {
      await store.setLock(true);
      bool? answer = false;
      await t.pumpWidget(ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(home: LockGate(confirm: (_) async => answer, child: const Text('secret')))));
      await settle(t);
      expect(find.text('Unlock'), findsOneWidget);
      answer = true;
      await t.tap(find.text('Unlock'));
      await settle(t);
      expect(find.text('Unlock'), findsNothing);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      answer = false;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(t);
      expect(find.text('Unlock'), findsOneWidget, reason: 'quay lại từ nền thì hỏi lại');
      await t.pumpWidget(const SizedBox());
    });
  });
}
