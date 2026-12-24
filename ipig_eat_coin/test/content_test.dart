// Phòng của heo, nhiệm vụ, bài học, máy tính, khoản vay, hóa đơn, thử thách tự tạo, tổng kết năm.
import 'package:flutter_test/flutter_test.dart';
import 'package:ipig_eat_coin/main.dart';
import 'package:ipig_eat_coin/models/calc.dart';
import 'package:ipig_eat_coin/models/goal.dart';
import 'package:ipig_eat_coin/models/lessons.dart';
import 'package:ipig_eat_coin/models/money.dart';
import 'package:ipig_eat_coin/models/recurring.dart';
import 'package:ipig_eat_coin/models/room.dart';
import 'package:ipig_eat_coin/models/tools.dart';
import 'package:ipig_eat_coin/screens/paywall_screen.dart';
import 'package:ipig_eat_coin/services/goal_store.dart';
import 'package:ipig_eat_coin/services/premium_service.dart';
import 'package:ipig_eat_coin/services/reminder_planner.dart';
import 'package:ipig_eat_coin/services/store_backend.dart';
import 'package:ipig_eat_coin/widgets/room_art.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sim_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  late GoalStore store;
  GoalStore fresh() => GoalStore(clock: () => now, schedule: (_) async {});

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 3, 10, 9);
    store = fresh();
  });

  Future<Goal> goal() =>
      store.create(name: 'Trip', target: 100000, currencyCode: 'USD', end: addDays(now, 99));
  Future<void> loan({String name = 'Car', int balance = 100000, double rate = 20, int pay = 5000, int day = 15}) =>
      store.spend.saveDebt(name: name, balance: balance, rate: rate, payment: pay, dueDay: day);

  group('phép tính', () {
    test('vay 1.000 lãi 20%: khớp công thức trả góp chuẩn và số trong bài học', () {
      expect(payoff(100000, 20, 2500)!.months, 67);
      expect(payoff(100000, 20, 2500)!.interest, closeTo(66166, 60));
      expect(payoff(100000, 20, 5000)!.months, 25);
      expect(payoff(100000, 20, 5000)!.interest, closeTo(22661, 40));
      expect(payoff(100000, 0, 5000), (months: 20, interest: 0));
      expect(payoff(100000, 20, 1500), isNull, reason: 'trả ít hơn tiền lãi thì không bao giờ hết');
    });

    test('lãi cao trước không bao giờ tốn hơn nợ nhỏ trước', () {
      const a = Debt(id: 'a', name: 'Card', balance: 500000, start: 500000, rate: 24, payment: 15000);
      const b = Debt(id: 'b', name: 'Phone', balance: 40000, start: 40000, rate: 5, payment: 2000);
      final high = payDebts([a, b], 10000, avalanche: true)!, small = payDebts([a, b], 10000, avalanche: false)!;
      expect(high.interest, lessThan(small.interest));
      expect(small.order.first.$1, 'Phone');
      expect(payDebts([a, b], 20000, avalanche: true)!.months, lessThan(high.months));
    });

    test('lãi kép', () {
      expect(growth(0, 10000, 5, 360), closeTo(8322586, 2));
      expect(growth(5000, 1000, 0, 12), 17000);
    });

    test('chia ô: đủ tổng, không ô nào bằng 0, xáo trộn không đổi số tiền', () {
      for (final n in [10, 30, 100, 200]) {
        for (final total in [2010000, 123457, 50001]) {
          for (final grow in [false, true]) {
            final p = splitAmount(total, n, growing: grow, unit: 100)!;
            expect(p.length, n);
            expect(p.reduce((a, b) => a + b), total);
            expect(p.every((v) => v > 0), true);
            final mixed = splitAmount(total, n, growing: grow, seed: 3, unit: 100)!;
            expect([...mixed]..sort(), [...p]..sort());
          }
        }
      }
      expect(splitAmount(9, 10), isNull);
    });

    test('mọi máy tính cho ra kết quả, kể cả tiền không có số lẻ', () {
      const sample = {FieldKind.money: 5000, FieldKind.percent: 5.5, FieldKind.count: 7};
      for (final code in ['USD', 'VND']) {
        for (final t in Tool.all) {
          final r = t.compute([for (final f in t.fields) sample[f.kind]!], Currency.of(code));
          expect(r.lines, isNotEmpty, reason: t.name);
          for (final l in r.lines) {
            expect(l.$2, isNot(anyOf(contains('NaN'), contains('Infinity'))), reason: t.name);
          }
        }
      }
    });
  });

  group('khoản vay trong kế hoạch chi tiêu', () {
    test('trừ khỏi tiền được tiêu, trả rồi thì không trừ hai lần', () async {
      final s = store.spend;
      await s.setBudget(total: 200000, categories: {}, currency: 'USD');
      await loan();
      expect(s.reserved, 5000);
      expect(s.safePerDay, 195000 ~/ 22);
      final r = await s.payDebt(s.debts.single, 5000);
      expect(r.interest, 1667, reason: '1.000 x 20% / 12');
      expect(s.debts.single.balance, 100000 + 1667 - 5000);
      expect(s.items.single.category, 'loan');
      expect(s.reserved, 0);
      expect(s.safePerDay, 195000 ~/ 22, reason: 'trả đúng số đã chừa thì mức tiêu không đổi');
      await s.payDebt(s.debts.single, 1000);
      expect(s.debts.single.balance, 100000 + 1667 - 6000, reason: 'lãi mỗi tháng chỉ tính một lần');
      now = DateTime(2027, 4, 2, 9);
      expect(s.reserved, 5000, reason: 'tháng mới lại phải trả');
    });

    test('kỳ cuối chỉ trả phần còn lại, rồi có huy hiệu', () async {
      await loan(balance: 3000, rate: 12, pay: 5000);
      expect(store.spend.reserved, 3030);
      final r = await store.spend.payDebt(store.spend.debts.single, 5000);
      expect(r.amount, 3030);
      expect(store.spend.debts.single.balance, 0);
      expect(store.spend.reserved, 0);
      expect(store.awards.keys, contains('debt'));
    });

    test('lưu, mở lại và xóa hết', () async {
      await loan(rate: 7.25, day: 31);
      await store.spend.setDebtPlan(extra: 5000, highestFirst: false);
      await store.spend
          .saveBill(name: 'Music', category: 'fun', plan: Recurring(every: Every.year, amount: 1200, first: now));
      final again = fresh();
      await again.load();
      final d = again.spend.debts.single;
      expect((d.rate, d.dueDay, d.payment), (7.25, 31, 5000));
      expect((again.spend.debtExtra, again.spend.avalanche), (5000, false));
      expect(again.spend.billsPerYear, 1200);
      await again.eraseAll();
      expect(again.spend.debts, isEmpty);
      expect(again.spend.bills, isEmpty);
      expect(again.world.acorns, 0);
    });

    test('dữ liệu của bản trước, chưa có khoản vay, vẫn mở được', () async {
      SharedPreferences.setMockInitialValues({
        'spend_v1': '{"currency":"EUR","budget":5000,"cats":{},"swept":[],'
            '"items":[{"id":"1","amount":100,"cat":"food","at":"2027-03-01T08:00:00.000"}]}'
      });
      await store.load();
      expect(store.spend.items.single.amount, 100);
      expect(store.spend.debts, isEmpty);
      expect(store.spend.avalanche, true);
    });

    test('hóa đơn: chừa tiền, trả thì sang kỳ sau, nhắc trước một ngày', () async {
      final s = store.spend;
      await s.saveBill(
          name: 'Rent', category: 'home', plan: Recurring(every: Every.month, amount: 90000, first: DateTime(2027, 3, 31)));
      await s.saveBill(
          name: 'Gym', category: 'health', plan: Recurring(every: Every.week, amount: 1000, first: DateTime(2027, 3, 12)));
      expect(s.reserved, 90000 + 3 * 1000, reason: 'phòng gym còn các ngày 12, 19, 26');
      await loan(day: 31);
      final r = planBills(s.bills, s.debts, now, 8, 0, s.currency);
      expect({for (final x in r) x.title: x.at}, {
        'Car is due tomorrow': DateTime(2027, 3, 30, 8),
        'Gym is due tomorrow': DateTime(2027, 3, 11, 8),
        'Rent is due tomorrow': DateTime(2027, 3, 30, 8),
      });
      await s.payBill(s.bills.last, write: true);
      expect(s.bills.last.plan.next, DateTime(2027, 4, 30));
      expect(s.items.single.note, 'Rent');
    });

    test('ngày 31 trong tháng ngắn, và hóa đơn năm nhuận', () async {
      await loan(day: 31);
      expect(nextDue(store.spend.debts.single, DateTime(2027, 2, 3)), DateTime(2027, 2, 28));
      final y = Recurring(every: Every.year, amount: 1, first: DateTime(2028, 2, 29));
      expect([y.occurrence(1), y.occurrence(4)], [DateTime(2029, 2, 28), DateTime(2032, 2, 29)]);
    });
  });

  group('phòng, nhiệm vụ, bài học', () {
    test('mỗi ngày ba việc khác nhau, mọi việc đều có lúc xuất hiện', () {
      final seen = <String>{};
      for (var i = 0; i < 60; i++) {
        final q = Quest.forDay(DateTime(2027, 1, 1 + i)).map((q) => q.id).toList();
        expect(q.toSet().length, 3);
        seen.addAll(q);
      }
      expect(seen.length, Quest.pool.length + 1);
    });

    test('nhận thưởng một lần, xong cả ba được thêm, hôm sau làm lại', () async {
      final g = await goal(), w = store.world;
      await store.addEntry(g.id, 100);
      final start = w.acorns; // huy hiệu đầu tiên
      expect(start, 20);
      final q = w.quests;
      expect(await w.claim(q[1]), 0, reason: 'chưa làm');
      expect(await w.claim(q[0]), 5);
      expect(await w.claim(q[0]), 0);
      await w.mark(q[1].id);
      await w.mark(q[2].id);
      expect(w.waiting, 2);
      expect(await w.claim(q[1]), 5);
      expect(await w.claim(q[2], pro: true), 30);
      now = addDays(now, 1);
      expect(w.waiting, 0);
      expect(w.isClaimed(Quest.feed), false);
    });

    test('mua đồ, đặt, cất, mở lại vẫn còn', () async {
      final w = store.world, plant = RoomItem.of('l_plant')!;
      expect(await w.buy(plant), false);
      await w.earn(50);
      expect(await w.buy(plant), true);
      expect(w.acorns, 20);
      expect(await w.buy(plant), true);
      expect(w.acorns, 20, reason: 'không trừ hai lần');
      final again = fresh();
      await again.load();
      expect(again.world.placed(RoomSlot.left)!.id, 'l_plant');
      await again.world.toggle(plant);
      expect(again.world.placed(RoomSlot.left), isNull);
      await again.world.toggle(RoomItem.of('wall_mint')!);
      expect(again.world.placed(RoomSlot.wall)!.id, 'wall_mint', reason: 'tường không cất được');
    });

    test('nội dung bài học hợp lệ', () {
      final all = [for (final c in Chapter.all) ...c.lessons];
      expect(all.length, 24);
      expect({for (final l in all) l.id}.length, 24);
      for (final l in all) {
        expect(l.right, inInclusiveRange(0, l.answers.length - 1));
        expect(l.body.length, 3, reason: l.id);
      }
      expect({for (final i in RoomItem.all) i.id}.length, RoomItem.all.length);
    });

    test('học lại không được thưởng thêm', () async {
      final l = Chapter.all.first.lessons.first;
      expect(await store.world.finishLesson(l), 10);
      expect(await store.world.finishLesson(l), 0);
      expect(store.awards.keys, contains('learn1'));
    });
  });

  test('thử thách tự tạo: lưu, mở ô, nhắc khi chậm', () async {
    final g = await store.create(
        name: 'Boxes',
        target: 10000,
        currencyCode: 'USD',
        end: addDays(now, 9),
        kind: GoalKind.custom,
        boxes: splitAmount(10000, 10)!);
    expect(g.slots, 10);
    expect(g.fedToday(now), false);
    await store.addEntry(g.id, g.slotValue(1), slot: 1);
    await store.addEntry(g.id, g.slotValue(2), slot: 2);
    final again = fresh();
    await again.load();
    final h = again.selected!;
    expect(h.filledSlots, {1, 2});
    final r = planReminders([h], now, 20, 0);
    expect(r.first.at.day, 12, reason: 'mở trước một ô nên mai không cần nhắc');
    for (var n = 3; n <= 10; n++) {
      await again.addEntry(h.id, h.slotValue(n), slot: n);
    }
    expect(again.selected!.reached, true);
  });

  group('giao diện', () {
    late PremiumService premium;

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 70));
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
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
      }
      await t.ensureVisible(f);
      await settle(t);
      await t.tap(f);
      await settle(t);
    }

    Future<void> tab(WidgetTester t, String name) =>
        tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));

    testWidgets('nhập khoản vay, thấy trong ngân sách, trả một kỳ', (t) async {
      await store.spend.setBudget(total: 200000, categories: {}, currency: 'USD');
      await open(t);
      await tab(t, 'Spending');
      await tap(t, find.text('Loans'));
      await tap(t, find.text('Add a loan'));
      await tap(t, find.text('Save loan'));
      expect(find.text('Give it a name'), findsOneWidget);
      await t.enterText(find.byKey(const Key('loanName')), 'Car');
      await t.enterText(find.byKey(const Key('loanBalance')), '1000');
      await t.enterText(find.byKey(const Key('loanRate')), '7,5');
      await t.enterText(find.byKey(const Key('loanPay')), '50');
      await tap(t, find.text('Save loan'));
      expect(store.spend.debts.single.rate, 7.5);
      expect(find.text('7.5% a year'), findsOneWidget);
      await tap(t, find.byTooltip('Back'));
      expect(find.text('Loans and bills still to pay'), findsOneWidget);
      expect(find.text(r'$1,950'), findsOneWidget);
      await tap(t, find.text('Loans'));
      await tap(t, find.text('I paid this'));
      await tap(t, find.text('Paid'));
      expect(store.spend.items.single.amount, 5000);
      expect(find.text('Pay extra'), findsOneWidget);
      await tap(t, find.textContaining('Payoff plan'));
      expect(find.byType(PaywallScreen), findsOneWidget);
      await close(t);
    });

    testWidgets('thêm hóa đơn và trả', (t) async {
      await open(t);
      await tab(t, 'Spending');
      await tap(t, find.text('Bills and subscriptions'));
      await tap(t, find.text('Add a bill'));
      await t.enterText(find.byKey(const Key('billName')), 'Music');
      await t.enterText(find.byKey(const Key('billAmount')), '10');
      await tap(t, find.text('Save bill'));
      expect(find.textContaining(r'$120 a year'), findsOneWidget);
      expect(find.text('Remind me the day before'), findsOneWidget);
      await store.setReminder(on: true);
      await settle(t);
      expect(find.text('Remind me the day before'), findsNothing);
      await tap(t, find.text('Paid'));
      await tap(t, find.text('Write it down'));
      expect(store.spend.items.single.amount, 1000);
      expect(store.spend.bills.single.plan.done, 1);
      await close(t);
    });

    testWidgets('bài học: sai rồi đúng; chương PRO bị khóa; máy tính lập được heo', (t) async {
      await open(t);
      await tab(t, 'Learn');
      final l = Chapter.all.first.lessons.first;
      await tap(t, find.text(l.title));
      await tap(t, find.text(l.answers[0]));
      expect(store.world.lessonsDone, 0);
      await tap(t, find.text(l.answers[l.right]));
      expect(store.world.lessonsDone, 1);
      await tap(t, find.text('Done'));
      await tap(t, find.text('What interest really is'));
      expect(find.byType(PaywallScreen), findsOneWidget);
      await tap(t, find.byTooltip('Close'));
      await tap(t, find.text('Emergency fund'));
      await t.enterText(find.byKey(const Key('tool0')), '1500');
      await t.enterText(find.byKey(const Key('tool1')), '3');
      await settle(t);
      expect(find.text(r'$4,500'), findsOneWidget);
      await tap(t, find.text('Make it a piggy'));
      await tap(t, find.text('Start saving'));
      expect((store.selected!.name, store.selected!.target), ('Emergency fund', 450000));
      await close(t);
    });

    testWidgets('phòng: vuốt heo, nhận hạt, đổi đồ', (t) async {
      await goal();
      await store.world.earn(100);
      while (!store.world.quests.any((q) => q.id == 'pet')) {
        now = addDays(now, 1);
      }
      await open(t);
      await tab(t, 'Room');
      await tap(t, find.byKey(const Key('pig')));
      await tap(t, find.text('Collect'));
      expect(store.world.acorns, 105);
      await tap(t, find.text('Left corner'));
      await tap(t, find.text('Bookshelf'));
      expect(store.world.ownedCount, 0, reason: 'thiếu 5 hạt');
      await tap(t, find.text('Plant'));
      await tap(t, find.text('Get it'));
      expect(store.world.placed(RoomSlot.left)!.id, 'l_plant');
      expect(find.text('In the room'), findsOneWidget);
      await close(t);
    });

    testWidgets('PRO tạo thử thách riêng', (t) async {
      await open(t, pro: true);
      await tap(t, find.text('Set a savings goal'));
      await tap(t, find.text('Make your own'));
      await tap(t, find.text('Trip'));
      await t.scrollUntilVisible(find.byKey(const Key('target')), 200, scrollable: find.byType(Scrollable).first);
      await t.enterText(find.byKey(const Key('target')), '550');
      await tap(t, find.text('10'));
      await tap(t, find.text('Growing'));
      expect(find.text(r'10 boxes from $10 to $100.'), findsOneWidget);
      await tap(t, find.text('Start saving'));
      final g = store.selected!;
      expect(g.boxes, [for (var i = 1; i <= 10; i++) i * 1000]);
      expect(find.text('Pick any box today'), findsOneWidget);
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
      await store.spend.setBudget(total: 98765432, categories: {}, currency: 'USD');
      await loan(name: 'A long name for the car loan', balance: 123456789, pay: 2345678);
      await loan(name: 'Card', balance: 12345678, pay: 345678, rate: 23.99);
      await store.spend.saveBill(
          name: 'A very long subscription name', category: 'fun', plan: Recurring(every: Every.month, amount: 1234567, first: now));
      await open(t, pro: true);
      Future<void> through() async {
        for (var i = 0; i < 9; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -380));
          await t.pump(const Duration(milliseconds: 200));
        }
        await settle(t);
      }

      for (final name in ['Room', 'Learn', 'Awards', 'Spending']) {
        await tab(t, name);
        await through();
      }
      for (final item in ['Loans', 'Bills and subscriptions']) {
        await tab(t, 'Room');
        await tab(t, 'Spending');
        await tap(t, find.text(item).first);
        await through();
        await tap(t, find.byTooltip('Back'));
      }
      await tab(t, 'Awards');
      await tap(t, find.byTooltip('Your year'));
      await through();
      await tap(t, find.byTooltip('Back'));
      await tab(t, 'Learn');
      await tap(t, find.text('Loan check'));
      for (final (i, v) in ['1000000', '20', '20000', '5000'].indexed) {
        await tap(t, find.byKey(Key('tool$i')));
        await t.enterText(find.byKey(Key('tool$i')), v);
      }
      await through();
      await close(t);
    });

    testWidgets('vẽ được mọi món đồ', (t) async {
      await t.pumpWidget(MaterialApp(
          home: ListView(children: [
        for (final i in RoomItem.all) SizedBox(width: 60, height: 9, child: CustomPaint(painter: RoomItemPainter(i))),
        SizedBox(height: 60, child: CustomPaint(painter: RoomPainter(RoomItem.all))),
      ])));
      await t.pumpWidget(const SizedBox());
    });
  });
}
