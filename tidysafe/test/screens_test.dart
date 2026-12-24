import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tidysafe/models/media.dart';
import 'package:tidysafe/models/person.dart';
import 'package:tidysafe/screens/contacts_screen.dart';
import 'package:tidysafe/screens/paywall_screen.dart';
import 'package:tidysafe/screens/videos_tab.dart';
import 'package:tidysafe/services/cleaner_store.dart';
import 'package:tidysafe/services/device.dart';
import 'package:tidysafe/services/history_store.dart';
import 'package:tidysafe/services/platform.dart';
import 'package:tidysafe/services/premium_service.dart';
import 'package:tidysafe/services/store_backend.dart';
import 'package:tidysafe/services/vault_store.dart';
import 'package:tidysafe/theme.dart';
import 'package:tidysafe/widgets/thumb.dart';

import 'fake_device.dart';
import 'mem_fs.dart';
import 'sim_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeDevice d;
  late HistoryStore h;
  late CleanerStore c;
  late VaultStore v;
  late SimStore shop;
  late PremiumService p;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 14; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  setUp(() {
    MemFs.install();
    SharedPreferences.setMockInitialValues({});
    d = FakeDevice()
      ..media = [
        photo('a', seed: 1, bytes: 4000000), photo('b', seed: 1, bytes: 4000000, at: 900),
        for (var i = 0; i < 30; i++) photo('s$i', shot: true, bytes: 1000000, at: 5000 + i * 700),
        video('big'),
      ]
      ..contacts = const [
        Person(id: '1', name: 'Anna Lee', phones: ['+84912345678'], emails: ['a@x.com']),
        Person(id: '2', name: 'Anna Lee', phones: ['0912345678']),
        Person(id: '3', phones: ['555000111']),
      ];
  });

  Future<void> open(WidgetTester t, {bool pro = false, Size size = const Size(390, 844), double text = 1}) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    h = HistoryStore();
    c = CleanerStore(d, h);
    v = VaultStore(d, Directory('/vault'));
    shop = SimStore();
    if (pro) shop.grant(PlanPeriod.yearly);
    p = PremiumService(backend: shop);
    await p.init();
    await t.pumpWidget(testApp(d, premium: p, history: h, vault: v, cleaner: c, owner: (_) async => true));
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    p.dispose();
    await t.pump(const Duration(seconds: 5));
  }

  Future<void> tapText(WidgetTester t, Finder f) async {
    // Danh sách dài chưa dựng phần nằm ngoài màn thì cuộn tới.
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).hitTestable().last);
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  testWidgets('ảnh trùng: chọn sẵn bản thừa rồi xóa, ghi lịch sử, trừ lượt', (t) async {
    await open(t);
    await tapText(t, find.text('Duplicates'));
    await tapText(t, find.textContaining('Delete 1 ·'));
    expect(d.log, ['delete b']);
    expect(find.text('All tidy here'), findsOneWidget);
    expect(h.left(FreeUse.photos), 19);
    expect(h.totalBytes, 4000000);
    await close(t);
  });

  testWidgets('ảnh app chat: lọc theo app, tuổi; đổi lọc thì bỏ chọn; chỉ xóa thứ đang chọn', (t) async {
    Phone.android = true;
    addTearDown(() => Phone.android = false);
    int ago(int days) => (DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch - day) ~/ 1000;
    d.media = [
      photo('cam', at: ago(500)),
      photo('zNew', at: ago(2), chat: ChatApp.zalo, bytes: 1000000),
      photo('zOld', at: ago(400), chat: ChatApp.zalo, bytes: 2000000),
      video('wOld', at: ago(400), chat: ChatApp.whatsapp, bytes: 30000000),
    ];
    await open(t);
    expect(find.text('3 items · 33 MB'), findsOneWidget);
    await tapText(t, find.text('Chat photos and videos'));
    expect(find.byType(MediaTile), findsNWidgets(3));
    expect(find.textContaining('Telegram'), findsNothing);
    await tapText(t, find.text('Select all'));
    expect(find.textContaining('Delete 3 ·'), findsOneWidget);
    await tapText(t, find.textContaining('Zalo ·'));
    expect(find.textContaining('Delete 3'), findsNothing);
    expect(find.byType(MediaTile), findsNWidgets(2));
    await tapText(t, find.text('Over 1 year'));
    await tapText(t, find.text('Select all'));
    await tapText(t, find.textContaining('Delete 1 ·'));
    expect(d.log, ['delete zOld']);
    expect(find.text('Nothing this old'), findsOneWidget);
    expect([for (final m in c.all) m.id], unorderedEquals(['cam', 'zNew', 'wOld']));
    expect(h.left(FreeUse.photos), 19);
    await close(t);
  });

  testWidgets('iPhone chỉ hiện mục ảnh app chat khi tìm thấy; màn nhỏ chữ to không vỡ', (t) async {
    d.media = [photo('cam')];
    await open(t);
    expect(find.text('Chat photos and videos'), findsNothing);
    await close(t);
    d.media = [for (final a in ChatApp.values) photo(a.name, chat: a)];
    await open(t);
    await tapText(t, find.text('Chat photos and videos'));
    expect(find.textContaining('The chats themselves are not changed'), findsOneWidget);
    await close(t);
    Phone.android = true;
    addTearDown(() => Phone.android = false);
    await open(t, size: const Size(320, 568), text: 1.6);
    await tapText(t, find.text('Chat photos and videos'));
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('bản miễn phí xóa 20 mỗi ngày; hết thì mời PRO; PRO thì không giới hạn', (t) async {
    await open(t);
    await tapText(t, find.text('Screenshots'));
    await tapText(t, find.text('Select all'));
    await tapText(t, find.textContaining('Delete 30 ·'));
    expect(find.text('20 deletions left today'), findsOneWidget);
    await tapText(t, find.text('Do the first 20'));
    expect(c.piles[Pile.screenshots], hasLength(10));
    await tapText(t, find.textContaining('Delete 10 ·'));
    expect(find.byType(PaywallScreen), findsOneWidget);
    shop.grant(PlanPeriod.monthly);
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    await tapText(t, find.textContaining('Delete 10 ·'));
    expect(c.piles[Pile.screenshots], isEmpty);
    await close(t);
  });

  testWidgets('từ chối ở bảng hỏi của iOS: không mất ảnh, không mất lượt', (t) async {
    d.allowDelete = false;
    await open(t);
    await tapText(t, find.text('Duplicates'));
    await tapText(t, find.textContaining('Delete 1 ·'));
    expect(h.left(FreeUse.photos), 20);
    expect(c.duplicates, hasLength(1));
    await close(t);
  });

  testWidgets('vuốt: trái là xóa, phải là giữ, hoàn tác được, chỉ xóa khi bấm cuối', (t) async {
    d.media = [photo('x', at: 3), photo('y', at: 2), photo('z', at: 1)];
    await open(t);
    await tapText(t, find.text('Swipe'));
    await tapText(t, find.text('November 2026'));
    final card = find.byType(GestureDetector).hitTestable();
    await t.drag(card.at(0), const Offset(-250, 0));
    await settle(t);
    expect(find.text('2 of 3 · 1 to delete'), findsOneWidget);
    await tapText(t, find.byTooltip('Undo'));
    expect(find.text('1 of 3 · 0 to delete'), findsOneWidget);
    await tapText(t, find.text('Delete'));
    await tapText(t, find.text('Keep'));
    await tapText(t, find.text('Keep'));
    expect(d.log, isEmpty);
    await tapText(t, find.text('Delete 1'));
    expect(d.log, ['delete x']);
    expect(c.kept, {'y', 'z'});
    expect(find.text('All reviewed'), findsOneWidget);
    await close(t);
  });

  testWidgets('nén video: xem kết quả, lưu, xóa bản gốc', (t) async {
    await open(t);
    await tapText(t, find.text('Videos'));
    await t.pumpWidget(MultiProvider(providers: [
      Provider<Device>.value(value: d),
      ChangeNotifierProvider.value(value: h),
      ChangeNotifierProvider.value(value: c),
      ChangeNotifierProvider.value(value: p),
    ], child: MaterialApp(theme: buildTheme(), home: Scaffold(body: Builder(builder: (x) => TextButton(
        onPressed: () => Navigator.push(x, MaterialPageRoute(builder: (_) =>
            CompressScreen(video: d.media.firstWhere((m) => m.isVideo), folder: Directory('/tmp')))),
        child: const Text('go')))))));
    await tapText(t, find.text('go'));
    expect(find.text('about 60 MB'), findsOneWidget);
    await tapText(t, find.text('Compress'));
    expect(find.text('80% smaller'), findsOneWidget);
    await tapText(t, find.text('Save and delete original'));
    expect(d.log, ['saveVideo', 'delete big']);
    expect(h.totalBytes, 160000000);
    expect(h.left(FreeUse.video), 0);
    await close(t);
  });

  testWidgets('danh bạ: sao lưu trước rồi mới gộp; không sao lưu được thì không đụng tới', (t) async {
    await open(t);
    Widget app() => MultiProvider(providers: [
          Provider<Device>.value(value: d),
          ChangeNotifierProvider.value(value: h),
          ChangeNotifierProvider.value(value: p),
        ], child: MaterialApp(theme: buildTheme(), home: ContactsScreen(folder: Directory('/x'))));
    d.failBackup = true;
    await t.pumpWidget(app());
    await settle(t);
    await tapText(t, find.text('Merge'));
    await tapText(t, find.widgetWithText(TextButton, 'Merge').last);
    expect(d.log, isEmpty);
    expect(d.contacts, hasLength(3));
    d.failBackup = false;
    ScaffoldMessenger.of(t.element(find.byType(ContactsScreen))).clearSnackBars();
    await settle(t);
    await tapText(t, find.text('Merge'));
    await tapText(t, find.widgetWithText(TextButton, 'Merge').last);
    expect(d.log, ['backup', 'merge 1<2']);
    expect(find.text('No duplicates'), findsOneWidget);
    await close(t);
  });

  Future<void> pin(WidgetTester t, String code) async {
    for (final n in code.split('')) {
      await t.tap(find.descendant(of: find.byType(Row), matching: find.text(n)).last);
      await t.pump(const Duration(milliseconds: 20));
    }
    await settle(t);
  }

  testWidgets('két: đặt mã, khóa khi rời app, mở bằng Face ID, hết PRO vẫn lấy đồ ra được', (t) async {
    await open(t);
    await tapText(t, find.text('Vault'));
    await tapText(t, find.text('Create passcode'));
    await pin(t, '135790');
    await pin(t, '111111');
    expect(find.textContaining('did not match'), findsOneWidget);
    await pin(t, '135790');
    await pin(t, '135790');
    expect(find.text('The vault is empty'), findsOneWidget);
    await v.add([for (var i = 0; i < 12; i++) photo('v$i')]); // như lúc còn PRO
    await settle(t);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(find.byType(DecoratedBox), findsWidgets);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(t);
    expect(v.unlocked, isFalse);
    expect(find.text('Enter your passcode'), findsOneWidget);
    await pin(t, '000000');
    expect(find.text('Wrong passcode'), findsOneWidget);
    await tapText(t, find.byIcon(Icons.face));
    expect(find.text('Media (12)'), findsOneWidget);

    await tapText(t, find.text('Add from Photos'));
    expect(find.byType(PaywallScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle(t);
    await t.tap(find.bySemanticsLabel(RegExp('^Select Photo in vault')).first);
    await settle(t);
    await tapText(t, find.text('To Photos (1)'));
    expect(v.items, hasLength(11));
    expect(d.log, ['restore']);
    await close(t);
  });

  testWidgets('ghi chú tự lưu khi quay lại', (t) async {
    await open(t);
    await v.setPin('123456');
    await tapText(t, find.text('Vault'));
    await tapText(t, find.text('Notes (0)'));
    await tapText(t, find.text('New note'));
    await t.enterText(find.byType(TextField), 'Safe code\n42');
    await t.pageBack();
    await settle(t);
    expect(find.text('Safe code'), findsOneWidget);
    await close(t);
  });

  // Các mục dưới có trên cả hai hệ, nên chạy lần lượt từng hệ.
  final phones = ValueVariant({'Android', 'iPhone'});
  void testBoth(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (t) async {
        Phone.android = phones.currentValue == 'Android';
        addTearDown(() => Phone.android = false);
        await body(t);
      }, variant: phones);

  testBoth('nén ảnh hàng loạt: thay bản gốc, bỏ qua ảnh nhỏ sẵn, ghi lịch sử', (t) async {
    d.media = [
      photo('p1', bytes: 5000000), photo('p2', bytes: 4000000, at: 900), photo('p3', bytes: 3000000, at: 1800),
      photo('fav', bytes: 9000000, fav: true, at: 2700), photo('tiny', bytes: 900000, at: 3600),
    ];
    d.tooSmall = {'p3'};
    await open(t);
    await tapText(t, find.text('Tools'));
    await tapText(t, find.text('Shrink photos'));
    expect(find.byType(MediaTile), findsNWidgets(3));
    await tapText(t, find.text('Select all'));
    await tapText(t, find.textContaining('Shrink 3 ·'));
    await settle(t);
    expect(d.log, ['delete p1,p2']);
    expect(h.records.single.kind, CleanKind.shrink);
    expect(h.totalBytes, 7000000);
    expect(h.left(FreeUse.shrink), 8);
    expect([for (final m in c.all) m.id], unorderedEquals(['p1_small', 'p2_small', 'p3', 'fav', 'tiny']));
    await close(t);
  });

  testBoth('nén ảnh: không cho xóa bản gốc thì bỏ bản nhỏ; lỗi thì không xóa gì', (t) async {
    d.media = [photo('p1', bytes: 5000000)];
    d.allowDelete = false;
    await open(t);
    await tapText(t, find.text('Tools'));
    await tapText(t, find.text('Shrink photos'));
    for (final fail in [false, true]) {
      d.failShrink = fail;
      await tapText(t, find.text('Select all'));
      await tapText(t, find.textContaining('Shrink 1 ·'));
      await settle(t);
      expect([for (final m in d.media) m.id], ['p1']);
    }
    expect(d.log, ['discard p1_small']);
    expect(h.left(FreeUse.shrink), 10);
    await close(t);
  });

  testBoth('quét giấy tờ: xem, đổi tên, xóa; bản miễn phí giữ 3 bản', (t) async {
    await open(t);
    await v.setPin('123456');
    await tapText(t, find.text('Vault'));
    await tapText(t, find.text('Scans (0)'));
    for (var i = 0; i < 3; i++) {
      await tapText(t, find.text('Scan a document'));
    }
    expect(v.docs, hasLength(3));
    await tapText(t, find.text('Scan a document'));
    expect(find.byType(PaywallScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle(t);
    await tapText(t, find.text('Scan 3'));
    expect(find.textContaining('Page 1 of 2'), findsOneWidget);
    await tapText(t, find.byTooltip('Rename'));
    await t.enterText(find.byType(TextField), 'Passport');
    await tapText(t, find.text('Save'));
    expect(find.text('Passport'), findsOneWidget);
    await tapText(t, find.byTooltip('Delete'));
    await tapText(t, find.text('Delete'));
    expect(v.docs, hasLength(2));
    expect(find.text('Scans (2)'), findsOneWidget);
    await close(t);
  });

  testBoth('sao lưu cần PRO và mật khẩu khớp; khôi phục thì miễn phí', (t) async {
    await open(t);
    await v.setPin('123456');
    await v.saveNote(null, 'Hi');
    await tapText(t, find.text('Vault'));
    await tapText(t, find.byTooltip('Backup'));
    await tapText(t, find.text('Create backup'));
    expect(find.byType(PaywallScreen), findsOneWidget);
    shop.grant(PlanPeriod.weekly);
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    await tapText(t, find.text('Create backup'));
    Future<void> fill(String a, String b) async {
      await t.enterText(find.byType(TextField).at(0), a);
      await t.enterText(find.byType(TextField).at(1), b);
      await tapText(t, find.text('Continue'));
    }

    await fill('short', 'short');
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    await fill('long password', 'other password');
    expect(find.text('The passwords do not match.'), findsOneWidget);
    await fill('long password', 'long password');
    expect(d.backupPassword, 'long password');
    expect(find.textContaining('Last backup:'), findsOneWidget);

    await v.removeNote(v.notes.single);
    await tapText(t, find.text('Choose a backup file'));
    await t.enterText(find.byType(TextField), 'wrong');
    await tapText(t, find.widgetWithText(FilledButton, 'Restore'));
    expect(find.text('Wrong password'), findsOneWidget);
    expect(v.notes, isEmpty);
    await tapText(t, find.text('Choose a backup file'));
    await t.enterText(find.byType(TextField), 'long password');
    await tapText(t, find.widgetWithText(FilledButton, 'Restore'));
    expect(v.notes.single.text, 'Hi');
    await close(t);
  });

  testBoth('màn mới không vỡ bố cục khi màn nhỏ, chữ to', (t) async {
    d.media = [photo('p1', bytes: 5000000)];
    await open(t, size: const Size(320, 568), text: 1.6);
    await v.setPin('123456');
    await v.scan();
    await tapText(t, find.text('Vault'));
    await tapText(t, find.text('Scans (1)'));
    await tapText(t, find.text('Scan 1'));
    expect(t.takeException(), isNull);
    await t.binding.handlePopRoute();
    await settle(t);
    await tapText(t, find.byTooltip('Backup'));
    expect(t.takeException(), isNull);
    await t.binding.handlePopRoute();
    await settle(t);
    await tapText(t, find.text('Tools'));
    await tapText(t, find.text('Shrink photos'));
    await tapText(t, find.text('Select all'));
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('iPhone: đổi ảnh bị lỗi thì bỏ bản nhỏ, ảnh gốc còn nguyên', (t) async {
    d.media = [photo('p1', bytes: 5000000)];
    d.failSwap = true;
    await open(t);
    await tapText(t, find.text('Tools'));
    await tapText(t, find.text('Shrink photos'));
    await tapText(t, find.text('Select all'));
    await tapText(t, find.textContaining('Shrink 1 ·'));
    await settle(t);
    expect(find.text('Photos said no'), findsOneWidget);
    expect(d.log, ['discard p1_small']);
    expect(h.records, isEmpty);
    expect(h.left(FreeUse.shrink), 10);
    await close(t);
  });

  testWidgets('chưa cho quyền ảnh: mời, rồi quét sau khi đồng ý', (t) async {
    d.photos = Access.ask;
    await open(t);
    expect(find.text('Duplicates'), findsNothing);
    await tapText(t, find.text('Continue').first);
    expect(find.text('Duplicates'), findsOneWidget);
    await close(t);
  });

  for (final (name, size, text) in [
    ('iPhone SE chữ to', const Size(320, 568), 1.6),
    ('iPad', const Size(1024, 1366), 1.0),
  ]) {
    testWidgets('không vỡ bố cục trên $name', (t) async {
      d.events = [PastEvent('e', 'Dentist', 'Home', DateTime(2020))];
      await open(t, size: size, text: text);
      await h.add(CleanKind.photos, 3, 5000000);
      await v.setPin('123456');
      await v.add([photo('q')]);
      await v.saveNote(null, 'Hi');
      Future<void> visit(String label) async {
        await tapText(t, find.text(label));
        expect(t.takeException(), isNull, reason: label);
        await t.binding.handlePopRoute();
        await settle(t);
      }

      await visit('Swipe');
      await visit('Duplicates');
      for (final tab in ['Videos', 'Vault', 'Tools']) {
        await tapText(t, find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
        expect(t.takeException(), isNull, reason: tab);
      }
      for (final s in ['Contacts', 'Past events', 'History', 'Weekly reminder', 'Storage widget']) {
        await visit(s);
      }
      await tapText(t, find.byTooltip('Settings'));
      expect(t.takeException(), isNull);
      await visit('Get TidySafe PRO');
      await close(t);
    });
  }
}
