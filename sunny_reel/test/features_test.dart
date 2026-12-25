import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunny_reel/dress_screen.dart';
import 'package:sunny_reel/movie_screen.dart';
import 'package:sunny_reel/outfit.dart';
import 'package:sunny_reel/painter.dart';
import 'package:sunny_reel/pro/paywall_screen.dart';
import 'package:sunny_reel/pro/premium_service.dart';
import 'package:sunny_reel/pro/store_backend.dart';
import 'package:sunny_reel/reel_store.dart';
import 'package:sunny_reel/soundtrack.dart';
import 'package:sunny_reel/title_card.dart';
import 'package:sunny_reel/week_store.dart';

import 'sim_store.dart';

Uint8List _fill(int n, int r, int g, int b) => Uint8List.fromList([for (var i = 0; i < n; i++) ...[r, g, b, 255]]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('tranh: có nét mực ở ranh giới, mảng phẳng không bị bẩn, không trong suốt', () {
    const w = 120, h = 80;
    final px = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        // Dải đen và trắng ở đáy để ảnh có đủ sáng tối như ảnh thật.
        final c = y > 70 ? (x < 60 ? [0, 0, 0] : [255, 255, 255]) : x < 60 ? [230, 190, 120] : [90, 130, 180], j = (y * w + x) * 4;
        px.setAll(j, [...c, 255]);
      }
    }
    paintPicture(px, w, h);
    int sum(int x) => px[(40 * w + x) * 4] + px[(40 * w + x) * 4 + 1] + px[(40 * w + x) * 4 + 2];
    final edge = [for (var x = 55; x < 66; x++) sum(x)].reduce((a, b) => a < b ? a : b);
    expect(edge, lessThan(sum(100)), reason: 'nét viền phải tối hơn cả mảng tối');
    expect(sum(20), sum(30));
    expect([for (var i = 3; i < px.length; i += 4) px[i]].toSet(), {255});
  });

  test('đo cảnh: sáng, xanh, đỏ', () {
    expect(Scene.of(_fill(50, 250, 240, 200)).light, greaterThan(.9));
    expect(Scene.of(_fill(50, 80, 150, 230)).blue, 1);
    expect(Scene.of(_fill(50, 200, 40, 40)).red, 1);
    expect(Scene.of(_fill(50, 90, 90, 90)).blue + Scene.of(_fill(50, 90, 90, 90)).red, 0);
  });

  group('thử thách tuần', () {
    test('tuần đổi vào thứ Hai và phần thưởng nào cũng có nhãn', () {
      expect(weekOf(DateTime(2026, 12, 27, 23, 59)), weekOf(DateTime(2026, 12, 21)));
      expect(weekOf(DateTime(2026, 12, 28)), weekOf(DateTime(2026, 12, 27)) + 1);
      expect([for (final c in Challenge.all) c.sticker], unorderedEquals(prizeStickers));
    });

    test('đủ số thì trao nhãn đúng một lần, sang tuần tính lại, mở lại app vẫn nhớ', () async {
      var now = DateTime(2026, 12, 21, 17);
      while (Challenge.of(weekOf(now)).sticker != 'flower') {
        now = now.add(const Duration(days: 7));
      }
      final s = WeekStore(clock: () => now);
      await s.load();
      expect(s.add(ShotKind.photo, const Scene()), isFalse);
      expect(s.progress, 0);
      expect([for (var i = 0; i < 4; i++) s.add(ShotKind.painting, const Scene())], [false, false, true, false]);
      expect(s.earned, {'flower'});
      await pumpEventQueue();
      final again = WeekStore(clock: () => now);
      await again.load();
      expect(again.done, isTrue);
      now = now.add(const Duration(days: 7));
      expect(again.progress, 0);
      expect(again.earned, {'flower'});
    });

    test('ba tranh miễn phí mỗi tuần, vẽ hỏng được trả lượt, PRO không giới hạn', () async {
      var now = DateTime(2026, 12, 21);
      final s = WeekStore(clock: () => now);
      await s.load();
      expect([for (var i = 0; i < 4; i++) s.usePainting(pro: false)], [true, true, true, false]);
      expect(s.usePainting(pro: true), isTrue);
      s.givePaintingBack(pro: false);
      expect(s.usePainting(pro: false), isTrue);
      now = now.add(const Duration(days: 7));
      expect(s.paintingsLeft, 3);
    });
  });

  test('nhạc nền: đúng độ dài, lặp hết bài, vào và ra êm', () {
    final tune = mixWav(null, null, 1000);
    final d = ByteData.sublistView(tune);
    for (var i = 44; i < tune.length; i += 2) {
      d.setInt16(i, 10000, Endian.little);
    }
    final out = mixWav(tune, null, 5000), o = ByteData.sublistView(out);
    expect(out.length, 44 + 22050 * 5 * 2);
    expect(o.getUint32(40, Endian.little), out.length - 44);
    int at(double s) => o.getInt16(44 + (s * 22050).round() * 2, Endian.little);
    expect(at(0), 0);
    expect(at(2.5), 7000);
    expect(at(4.99).abs(), lessThan(200));
  });

  test('phim lấy cảnh bảy ngày qua theo thứ tự thời gian, bỏ phim đã dựng', () {
    final now = DateTime(2026, 12, 25);
    Shot shot(int daysAgo, [String pre = '']) => Shot(File('$pre${now.subtract(Duration(days: daysAgo)).millisecondsSinceEpoch}.jpg'));
    final a = shot(1), b = shot(3), old = shot(20);
    expect(weekShots([a, shot(0, 'movie_'), b, old], now), [b, a]);
    expect(weekShots([old], now), [old]);
    expect(spanText(DateTime(2026, 12, 19), DateTime(2026, 12, 25)), 'Dec 19 - 25, 2026');
    expect(spanText(DateTime(2026, 12, 29), DateTime(2027, 1, 3)), 'Dec 29 - Jan 3, 2027');
  });

  test('nhãn dán không che màn hình lật; trang phục được nhớ', () async {
    expect(Outfit.keepOff(const Offset(400, 600)), const Offset(400, 625));
    expect(Outfit.keepOff(const Offset(1100, 600)), const Offset(1100, 600));
    expect(Outfit.keepOff(const Offset(5000, -80)), const Offset(1620, 40));
    final o = Outfit();
    await o.change(() => o
      ..machine = 'mint'
      ..bracelet = ''
      ..stickers = [Stuck('wave', const Offset(900, 600))]);
    final again = Outfit();
    await again.load();
    expect([again.machine, again.bracelet, again.stickers.single.id, again.stickers.single.at], ['mint', '', 'wave', const Offset(900, 600)]);
  });

  for (final screen in const [Size(844, 390), Size(360, 740)]) {
  group('màn trang điểm và gói PRO ${screen.width > screen.height ? 'ngang' : 'dọc'}', () {
    late SimStore store;
    late PremiumService pro;
    late Outfit outfit;
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    Future<void> open(WidgetTester t, {bool trialUsed = false}) async {
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = screen;
      addTearDown(t.view.reset);
      store = SimStore()..trialUsed = trialUsed;
      pro = PremiumService(backend: store);
      await pro.init();
      outfit = Outfit();
      await t.pumpWidget(MultiProvider(providers: [
        ChangeNotifierProvider.value(value: outfit),
        ChangeNotifierProvider.value(value: WeekStore()),
        ChangeNotifierProvider.value(value: pro),
      ], child: const MaterialApp(home: DressScreen())));
      await settle(t);
    }

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      pro.dispose();
    }

    testWidgets('máy miễn phí đổi ngay, máy PRO mở màn mua, mua xong dùng được', (t) async {
      await open(t);
      await t.tap(find.byTooltip('Cherry soda'));
      await settle(t);
      expect(outfit.machine, 'cherry');
      await t.tap(find.byTooltip('Midnight'));
      await settle(t);
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(outfit.machine, 'cherry');
      expect(find.text(r'3-day free trial, then $16.99 per week. Auto-renews until cancelled.'), findsOneWidget);
      await t.tap(find.text('Start Free Trial'));
      await settle(t);
      expect(find.byType(PaywallScreen), findsNothing);
      expect(pro.activeProductId, 'com.honghoa.sunnyreel.pro.weekly');
      await t.tap(find.byTooltip('Midnight'));
      await settle(t);
      expect(outfit.machine, 'midnight');
      await close(t);
    });

    for (final (plan, line) in const [('Monthly', r'$44.99 per month. Auto-renews until cancelled.'), ('Yearly', r'$159.99 per year. Auto-renews until cancelled.')]) {
      testWidgets('gói $plan: hủy thì ở lại, mua thì mở khóa, hoàn tiền thì khóa', (t) async {
        await open(t);
        await t.tap(find.text('Get PRO'));
        await settle(t);
        await t.ensureVisible(find.text(plan));
        await t.tap(find.text(plan));
        await settle(t);
        expect(find.text(line), findsOneWidget);
        store.next = StoreEventStatus.cancelled;
        await t.tap(find.text('Subscribe'));
        await settle(t);
        expect(pro.isPremium, isFalse);
        expect(find.byType(PaywallScreen), findsOneWidget);
        store.next = StoreEventStatus.purchased;
        await t.tap(find.text('Subscribe'));
        await settle(t);
        expect(pro.isPremium, isTrue);
        expect(find.text('PRO is on'), findsOneWidget);
        store.refund();
        pro.debugForgetGrant();
        await pro.refresh();
        await settle(t);
        expect(find.text('Get PRO'), findsOneWidget);
        await close(t);
      });
    }

    testWidgets('khôi phục, và không mời dùng thử lần hai', (t) async {
      await open(t, trialUsed: true);
      await t.tap(find.text('Get PRO'));
      await settle(t);
      expect(find.text('Start Free Trial'), findsNothing);
      store.ownElsewhere(PlanPeriod.yearly);
      await t.tap(find.text('Restore Purchases'));
      await settle(t);
      expect(pro.isPremium, isTrue);
      await close(t);
    });

    testWidgets('dán, gỡ nhãn và nhãn thưởng còn khóa', (t) async {
      await open(t);
      final before = outfit.stickers.length;
      await t.ensureVisible(find.byTooltip('star sticker'));
      await t.tap(find.byTooltip('star sticker'));
      await settle(t);
      expect(outfit.stickers.length, before + 1);
      await t.tap(find.descendant(of: find.byType(FittedBox).first, matching: find.byWidgetPredicate((w) => w is Image && '${w.image}'.contains('sticker_star'))));
      await settle(t);
      expect(outfit.stickers.length, before);
      final locked = prizeStickers.firstWhere((s) => s != WeekStore().challenge.sticker);
      await t.ensureVisible(find.byTooltip('$locked sticker'));
      await t.tap(find.byTooltip('$locked sticker'));
      await settle(t);
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(outfit.stickers.length, before);
      await close(t);
    });
  });
  }
}
