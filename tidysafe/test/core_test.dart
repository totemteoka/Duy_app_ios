import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tidysafe/models/format.dart';
import 'package:tidysafe/models/grouping.dart';
import 'package:tidysafe/models/media.dart';
import 'package:tidysafe/models/person.dart';
import 'package:tidysafe/services/cleaner_store.dart';
import 'package:tidysafe/services/history_store.dart';
import 'package:tidysafe/services/reminder_service.dart';
import 'package:tidysafe/services/vault_store.dart';

import 'fake_device.dart';
import 'mem_fs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemFs fs;
  setUp(() {
    fs = MemFs.install();
    SharedPreferences.setMockInitialValues({});
  });

  group('gom ảnh', () {
    test('trùng: cùng hình và cùng dung lượng hoặc cùng giờ chụp', () {
      final g = findDuplicates([
        photo('a', seed: 1),
        photo('b', seed: 1, at: 9000), // lưu lại sau, cùng dung lượng
        photo('c', seed: 1, bytes: 1000000), // nén lại, cùng giờ chụp
        photo('d', seed: 1, bytes: 5, at: 77777), // cùng hình nhưng không có căn cứ
        photo('e', seed: 2),
      ]);
      expect(g, hasLength(1));
      expect(g.single.items.map((m) => m.id), ['a', 'b', 'c']);
      expect(g.single.extras.map((m) => m.id), ['b', 'c']);
    });

    test('ảnh yêu thích luôn được giữ, không bao giờ chọn sẵn để xóa', () {
      final g = findDuplicates([photo('a', seed: 1), photo('b', seed: 1, fav: true), photo('c', seed: 1, fav: true)]).single;
      expect(g.best.isFavorite, isTrue);
      expect(g.extras.map((m) => m.id), ['a']);
    });

    test('ảnh trơn một màu không bị coi là trùng', () {
      final a = photo('a'), b = photo('b');
      for (final m in [a, b]) {
        m.look = Look(1, '0' * 64, 1, 0, false);
      }
      expect(findDuplicates([a, b]), isEmpty);
      expect(findSimilar([a, b]), isEmpty);
    });

    test('gần giống: gần giờ, gần hình, gần màu; tấm nét nhất đứng đầu', () {
      final g = findSimilar([
        photo('a', seed: 1, sharp: 90),
        photo('b', seed: 1, flip: 20, at: 5, sharp: 300),
        photo('c', seed: 1, flip: 30, at: 10, sharp: 100),
        photo('late', seed: 1, at: 4000),
        photo('color', seed: 1, at: 6, color: 0xFF0000),
        photo('other', seed: 5, at: 7),
        photo('shot', seed: 1, at: 8, shot: true),
      ]);
      expect(g, hasLength(1));
      expect(g.single.items.map((m) => m.id), ['b', 'c', 'a']);
    });

    test('video trùng khi khớp hẳn dung lượng và thời lượng', () {
      expect(findDuplicates([video('a'), video('b', at: 100), video('c', ms: 1)]).single.items, hasLength(2));
    });
  });

  test('nhận ra app chat theo thư mục, cả đường dẫn cũ và mới', () {
    const root = '/storage/emulated/0/';
    expect(ChatApp.of('${root}WhatsApp/Media/WhatsApp Images/Sent'), ChatApp.whatsapp);
    expect(ChatApp.of('Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Video'), ChatApp.whatsapp);
    expect(ChatApp.of('Android/media/com.whatsapp.w4b/WhatsApp Business/Media'), ChatApp.whatsapp);
    expect(ChatApp.of('Pictures/Zalo'), ChatApp.zalo);
    expect(ChatApp.of('${root}zalo/picture'), ChatApp.zalo);
    expect(ChatApp.of('Movies/Telegram'), ChatApp.telegram);
    expect(ChatApp.of('DCIM/Camera'), isNull);
    expect(ChatApp.of('Pictures/Zalo trip'), isNull);
    expect(ChatApp.of(''), isNull);
    // iPhone gửi dòng 9 cột, không có thư mục.
    final row = <Object>['a', false, false, false, 1, 1, 1, 1, 0];
    expect(Media.fromRow(row).chat, isNull);
    expect(Media.fromRow([...row, 'Pictures/Zalo']).chat, ChatApp.zalo);
  });

  group('kho ảnh', () {
    test('chia nhóm, không đếm trùng, lưu kết quả cho lần sau', () async {
      final d = FakeDevice()
        ..media = [
          photo('a', seed: 1), photo('b', seed: 1),
          photo('s', shot: true, bytes: 1000000, at: 9999),
          photo('blur', sharp: 5, at: 20000), photo('blurFav', sharp: 5, fav: true, at: 30000),
          video('big'), video('rec', recording: true, bytes: 80000000), video('tiny', bytes: 100),
        ];
      final h = HistoryStore();
      final s = CleanerStore(d, h, cacheFile: File('/c.json'));
      await s.init();
      Iterable<String> ids(Pile p) => s.piles[p]!.map((m) => m.id);
      expect(ids(Pile.duplicates), hasLength(1));
      expect(ids(Pile.screenshots), ['s']);
      expect(ids(Pile.blurry), ['blur']);
      expect(ids(Pile.recordings), ['rec']);
      expect(ids(Pile.largeVideos), ['big']);
      expect(s.reviewBytes, 3000000 + 1000000 + 3000000 + 80000000);

      expect(d.analyzed, 8);
      await CleanerStore(d, h, cacheFile: File('/c.json')).init();
      expect(d.analyzed, 8, reason: 'lần sau lấy từ file đã lưu');

      await s.keep(['blur']);
      expect(ids(Pile.blurry), isEmpty);

      d.allowDelete = false;
      expect(await s.delete(s.piles[Pile.screenshots]!), isFalse);
      expect(ids(Pile.screenshots), ['s']);
      expect(h.records, isEmpty);
      d.allowDelete = true;
      expect(await s.delete(s.piles[Pile.screenshots]!), isTrue);
      expect(ids(Pile.screenshots), isEmpty);
      expect(h.totalBytes, 1000000);
    });
  });

  group('danh bạ', () {
    test('trùng số theo mọi cách viết, trùng email, trùng tên', () {
      final g = findSamePeople(const [
        Person(id: '1', name: 'Anna Lee', phones: ['+84 912 345 678']),
        Person(id: '2', name: 'anna  lee', phones: ['0912-345-678', '113']),
        Person(id: '3', name: 'Police', phones: ['113']),
        Person(id: '4', name: 'Bo', emails: ['Bo@x.com']),
        Person(id: '5', name: 'Bobby', emails: ['bo@x.com']),
        Person(id: '6', name: 'Cat', phones: ['555000111']),
        Person(id: '7', name: 'cat', emails: ['cat@x.com']),
        Person(id: '8', phones: ['555999888']),
      ]);
      expect([for (final x in g) x.people.map((p) => p.id).toSet()], [{'1', '2'}, {'4', '5'}, {'6', '7'}]);
      expect(g[0].sameName, isTrue);
      expect(g[1].sameName, isFalse, reason: 'khác tên thì không gộp hàng loạt');
      expect(g[0].keep.id, '2', reason: 'giữ thẻ nhiều thông tin hơn');
      expect(g[0].phones, hasLength(2));
    });
  });

  group('lượt miễn phí và lịch sử', () {
    test('đếm theo ngày, sang ngày mới thì có lại, nhớ qua lần mở sau', () async {
      var now = DateTime(2026, 11, 20, 23);
      final h = HistoryStore(now: () => now);
      await h.use(FreeUse.photos, 15);
      expect(h.left(FreeUse.photos), 5);
      final again = HistoryStore(now: () => now);
      await again.load();
      expect(again.left(FreeUse.photos), 5);
      await h.use(FreeUse.photos, 50);
      expect(h.left(FreeUse.photos), 0);
      now = DateTime(2026, 11, 21, 1);
      expect(h.left(FreeUse.photos), 20);
      await h.use(FreeUse.video, 1);
      expect(h.left(FreeUse.photos), 20);
      expect(h.left(FreeUse.video), 0);
    });

    test('gộp theo tuần', () async {
      var now = DateTime(2026, 11, 1, 12);
      final h = HistoryStore(now: () => now);
      await h.add(CleanKind.photos, 1, 100);
      now = DateTime(2026, 11, 9, 8);
      await h.add(CleanKind.photos, 1, 7);
      expect(h.weekly(3), [0, 100, 7]);
      expect(h.totalBytes, 107);
    });

    test('lần nhắc kế tiếp', () {
      final fri = DateTime(2026, 11, 20, 10);
      expect(nextWeekly(fri, DateTime.sunday, 9, 0), DateTime(2026, 11, 22, 9));
      expect(nextWeekly(fri, DateTime.friday, 11, 0), DateTime(2026, 11, 20, 11));
      expect(nextWeekly(fri, DateTime.friday, 10, 0), DateTime(2026, 11, 27, 10));
    });
  });

  group('két: quét và sao lưu', () {
    late FakeDevice d;
    var now = DateTime(2026, 12, 24, 9);
    Future<VaultStore> open(String at) async {
      final v = VaultStore(d, Directory(at), now: () => now = now.add(const Duration(seconds: 1)));
      await v.setPin('123456');
      return v;
    }

    setUp(() => d = FakeDevice());
    String last(VaultStore v) => v.items.first.file;

    test('quét lưu tên và số trang; thôi quét thì không có gì', () async {
      var v = await open('/vault');
      await v.scan();
      await v.rename(v.docs.single.id, 'Passport');
      d.scanPages = null;
      expect(await v.scan(), isNull);
      v = await open('/vault');
      expect(v.docs.single.name, 'Passport');
      expect(v.docs.single.pages, 2);
      expect(v.media, isEmpty);
      await v.remove(v.docs);
      expect(fs.files.keys.where((k) => k.endsWith('.pdf')), isEmpty);
    });

    test('khôi phục sang máy khác đủ ảnh, giấy tờ, ghi chú; lần hai không thêm gì', () async {
      final a = await open('/a');
      await a.add([photo('x')]);
      await a.scan();
      await a.saveNote(null, 'Safe code');
      final r = await a.backup('long password', (_) {});
      expect(r!.missing, 0);
      expect(a.backupAt, isNotNull);

      final b = await open('/b');
      await b.saveNote(null, 'Mine');
      expect(await b.restore('content://b', 'long password', (_) {}), (items: 2, notes: 1));
      expect(b.media, hasLength(1));
      expect(b.docs, hasLength(1));
      expect([for (final n in b.notes) n.text], containsAll(['Mine', 'Safe code']));
      for (final i in b.items) {
        expect(fs.files, contains('/b/${i.file}'));
      }
      expect(fs.files.keys.where((k) => k.contains('restore')), isEmpty);
      expect(await b.restore('content://b', 'long password', (_) {}), (items: 0, notes: 0));
      expect(b.items, hasLength(2));
    });

    test('file mất thì vẫn sao lưu phần còn lại và báo số thiếu', () async {
      final v = await open('/vault');
      await v.add([photo('x'), photo('y')]);
      fs.files.remove('/vault/${last(v)}');
      expect((await v.backup('long password', (_) {}))!.missing, 1);
      expect(d.backupFiles, hasLength(1));
    });

    test('sai mật khẩu, thôi chọn hay lỗi ghi: két không đổi', () async {
      final v = await open('/vault');
      await v.saveNote(null, 'Keep');
      await v.backup('long password', (_) {});
      final at = v.backupAt;
      await expectLater(v.restore('content://b', 'nope', (_) {}), throwsA(anything));
      expect(v.notes.single.text, 'Keep');
      expect(fs.files.keys.where((k) => k.contains('restore')), isEmpty);
      d.failBackup = true;
      await expectLater(v.backup('long password', (_) {}), throwsA(anything));
      // iPhone: viết xong mới hỏi chỗ cất, và người dùng có thể thôi ở bước đó.
      d.failBackup = false;
      d.finish = false;
      expect(await v.backup('long password', (_) {}), isNull);
      expect(v.backupAt, at);
      d.backupUri = null;
      expect(await v.backup('long password', (_) {}), isNull);
      expect(v.backupAt, at);
    });

    test('danh mục trong bản sao lưu hỏng giữa chừng: trả két về như cũ', () async {
      final v = await open('/vault');
      await v.add([photo('x')]);
      await v.backup('long password', (_) {});
      final w = await open('/w');
      d.backupIndex = d.backupIndex.replaceFirst('"notes":[]', '"notes":[{"id":1}]');
      await expectLater(w.restore('content://b', 'long password', (_) {}), throwsA(anything));
      expect(w.items, isEmpty);
      expect(fs.files.keys.where((k) => k.startsWith('/w/') && !k.endsWith('index.json')), isEmpty);
    });

    test('mở màn ngoài thì chưa khóa; đi quá 5 phút thì khóa; rời app bình thường khóa ngay', () async {
      final v = await open('/vault');
      await v.away(() async => expect(v.leave(), isFalse));
      expect(v.back(), isFalse);
      expect(v.unlocked, isTrue);
      await v.away(() async => v.leave());
      now = now.add(const Duration(minutes: 6));
      expect(v.back(), isTrue);
      expect(v.unlocked, isFalse);
      await v.openAsOwner();
      expect(v.leave(), isTrue);
      expect(v.unlocked, isFalse);
    });
  });

  group('két', () {
    late FakeDevice d;
    var now = DateTime(2026, 11, 20);
    setUp(() => d = FakeDevice());
    Future<VaultStore> open() async {
      final v = VaultStore(d, Directory('/vault'), now: () => now);
      await v.load();
      return v;
    }

    test('PIN: sai 5 lần phải chờ, chờ lâu dần, mở lại app vẫn phải chờ', () async {
      final v = await open();
      await v.setPin('123456');
      expect(v.unlocked, isTrue);
      v.lock();
      for (var i = 0; i < 4; i++) {
        expect(await v.tryPin('000000'), PinResult.wrong);
      }
      expect(await v.tryPin('000000'), PinResult.wait);
      final again = await open();
      expect(await again.tryPin('123456'), PinResult.wait);
      now = now.add(const Duration(seconds: 31));
      expect(await again.tryPin('000000'), PinResult.wait);
      expect(again.waitSeconds, 60);
      now = now.add(const Duration(seconds: 61));
      expect(await again.tryPin('123456'), PinResult.ok);
      final p = await SharedPreferences.getInstance();
      expect(p.getKeys().map((k) => '${p.get(k)}').join(), isNot(contains('123456')));
    });

    test('cất vào, mở lại vẫn còn, lấy ra; lỗi thì không mất gì', () async {
      var v = await open();
      await v.setPin('123456');
      final r = await v.add([photo('a'), video('b')]);
      expect(r.done, hasLength(2));
      await v.saveNote(null, 'Title\nbody');

      v = await open();
      await v.tryPin('123456');
      expect(v.items, hasLength(2));
      expect(v.notes.single.title, 'Title');

      d.failRestore = true;
      expect((await v.putBack([...v.items])).done, 0);
      expect(v.items, hasLength(2));
      d.failRestore = false;
      expect((await v.putBack([v.items.first])).done, 1);
      expect(v.items, hasLength(1));
      expect(fs.files.keys.where((f) => f.endsWith('.jpg')), hasLength(1));

      d.failExport = true;
      final bad = await v.add([photo('c')]);
      expect(bad.done, isEmpty);
      expect(bad.error, isNotNull);
    });

    test('danh mục hỏng thì không ghi đè', () async {
      final v = await open();
      await v.setPin('123456');
      await File('/vault/index.json').writeAsString('{oops');
      final again = await open();
      await again.tryPin('123456');
      expect(again.broken, isTrue);
      expect((await again.add([photo('a')])).done, isEmpty);
      expect(fs.text('/vault/index.json'), '{oops');
    });

    test('ghi nhiều lần cùng lúc vẫn ra bản cuối', () async {
      final v = await open();
      await v.setPin('123456');
      final n = await v.saveNote(null, 'x');
      await Future.wait([for (var i = 0; i < 10; i++) v.saveNote(n, 'v$i')]);
      final m = jsonDecode(fs.text('/vault/index.json')) as Map;
      expect((m['notes'] as List).single['text'], 'v9');
    });
  });

  test('định dạng', () {
    expect(sizeText(1500000000), '1.5 GB');
    expect(sizeText(128000000000), '128 GB');
    expect(sizeText(2400000), '2 MB');
    expect(lengthText(65000), '1:05');
    expect(lengthText(3725000), '1:02:05');
    expect(countText(12345), '12,345');
  });
}
