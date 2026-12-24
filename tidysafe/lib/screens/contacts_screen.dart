import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/person.dart';
import '../services/device.dart';
import '../services/history_store.dart';
import '../services/platform.dart';
import '../theme.dart';
import 'actions.dart';

/// Gộp liên hệ trùng, xóa liên hệ thiếu thông tin, sao lưu ra vCard.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key, this.folder});

  /// Nơi giữ bản sao lưu; mặc định là vùng riêng của app.
  final Directory? folder;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  late final Device _d = context.read<Device>();
  Access _access = Access.ask;
  List<Person>? _all;
  List<PersonGroup> _groups = [];
  String? _error;
  bool _busy = false, _backedUp = false;
  final Set<String> _picked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool ask = false}) async {
    try {
      final a = await _d.contactAccess(ask: ask);
      final list = a.ok ? await _d.listContacts() : null;
      if (!mounted) return;
      setState(() {
        _access = a;
        _all = list;
        _groups = list == null ? [] : findSamePeople(list);
        _picked.retainAll({for (final p in list ?? <Person>[]) p.id});
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<File> _backupFile() async {
    final dir = Directory('${(widget.folder ?? await getApplicationSupportDirectory()).path}/backups');
    await dir.create(recursive: true);
    return File('${dir.path}/TidySafe contacts ${DateTime.now().toIso8601String().substring(0, 10)}.vcf');
  }

  /// Luôn có bản sao lưu trước lần thay đổi đầu tiên. Không sao lưu được thì không đụng vào danh bạ.
  Future<void> _ensureBackup() async {
    if (_backedUp) return;
    final f = await _backupFile();
    if (!await f.exists()) await _d.backupContacts(f.path);
    _backedUp = true;
  }

  Future<void> _share(BuildContext button) async {
    final box = button.findRenderObject() as RenderBox?;
    final from = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final f = await _backupFile();
      final n = await _d.backupContacts(f.path);
      await SharePlus.instance.share(ShareParams(
          files: [XFile(f.path, mimeType: 'text/vcard')], text: '$n contacts', sharePositionOrigin: from));
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  Future<void> _merge(List<PersonGroup> groups) async {
    final n = await allowance(context, FreeUse.contacts, groups.length, 'merge');
    if (n == 0 || !mounted) return;
    final list = groups.take(n).toList();
    final ok = await confirm(
        context,
        'Merge ${plural(list.length, 'group')}?',
        Phone.android
            ? 'The cards are linked into one, and every number, email and note is kept. A backup is saved first.'
            : 'Phone numbers, emails and addresses are combined into one card. Notes on the extra cards cannot be read by '
                'apps and will be lost. A backup without photos and notes is saved first.',
        'Merge',
        danger: false);
    if (!ok || !mounted) return;
    await _work(CleanKind.contacts, FreeUse.contacts, () async {
      var done = 0, removed = 0;
      Object? trouble;
      for (final g in list) {
        try {
          await _d.mergeContacts(g.keep.id, [for (final p in g.people.skip(1)) p.id]);
          done++;
          removed += g.people.length - 1;
        } catch (e) {
          trouble = e;
        }
      }
      if (done == 0 && trouble != null) throw trouble;
      return (done, removed, trouble == null ? 'Merged ${plural(done, 'group')}.' : 'Merged $done of ${list.length}. ${errorText(trouble)}');
    });
  }

  Future<void> _delete() async {
    final ids = _picked.toList();
    final n = await allowance(context, FreeUse.contacts, ids.length, 'contact');
    if (n == 0 || !mounted) return;
    if (!await confirm(context, 'Delete ${plural(n, 'contact')}?',
            'They are removed from every device that shares this address book. A backup is saved first.', 'Delete') ||
        !mounted) {
      return;
    }
    await _work(CleanKind.contacts, FreeUse.contacts, () async {
      await _d.deleteContacts(ids.take(n).toList());
      return (n, n, 'Deleted ${plural(n, 'contact')}.');
    });
  }

  /// [job] trả về (số lượt dùng, số liên hệ đã bớt, câu báo).
  Future<void> _work(CleanKind kind, FreeUse use, Future<(int, int, String)> Function() job) async {
    final history = context.read<HistoryStore>();
    setState(() => _busy = true);
    try {
      await _ensureBackup();
      final (used, removed, text) = await job();
      await history.add(kind, removed, 0);
      if (mounted) await spend(context, use, used);
      if (mounted) toast(context, text);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final Widget body;
    if (_error != null) {
      body = EmptyNote(icon: Icons.error_outline, title: 'Could not open contacts', text: _error!, action: 'Try again', onAction: _load);
    } else if (!_access.ok) {
      final denied = _access == Access.denied;
      body = EmptyNote(
          icon: Icons.people_alt_outlined,
          title: denied ? 'Contacts access is off' : 'Tidy your contacts',
          text: denied
              ? 'Turn on Contacts for TidySafe in Settings.'
              : 'Find people saved twice and cards with missing details. Your contacts stay on this device.',
          action: denied ? 'Open Settings' : 'Continue',
          onAction: denied ? () => openAppSettings(context) : () => _load(ask: true));
    } else if (all == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _lists(all);
    }
    return PopScope(
      canPop: !_busy,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Contacts'),
            actions: [
              if (all != null)
                Builder(
                    builder: (c) => IconButton(
                        tooltip: 'Back up contacts',
                        icon: const Icon(Icons.ios_share),
                        onPressed: _busy ? null : () => _share(c))),
            ],
            bottom: all == null
                ? null
                : TabBar(tabs: [
                    Tab(text: 'Same person (${_groups.length})'),
                    Tab(text: 'Incomplete (${all.where((p) => p.noName || p.noReach).length})'),
                  ]),
          ),
          body: Stack(children: [
            body,
            if (_busy)
              const Positioned.fill(
                  child: ColoredBox(color: Colors.white60, child: Center(child: CircularProgressIndicator()))),
          ]),
        ),
      ),
    );
  }

  Widget _lists(List<Person> all) {
    final sure = [for (final g in _groups) if (g.sameName) g];
    final poor = [for (final p in all) if (p.noName || p.noReach) p];
    return TabBarView(children: [
      _groups.isEmpty
          ? const EmptyNote(icon: Icons.verified_outlined, title: 'No duplicates', text: 'Everyone is saved just once.')
          : Narrow(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (sure.length > 1) ...[
                  FilledButton(onPressed: () => _merge(sure), child: Text('Merge ${sure.length} clear matches')),
                  const SizedBox(height: 14),
                ],
                for (final g in _groups)
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.reason, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      for (final p in g.people)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(children: [
                            const Icon(Icons.person_outline, color: AppColors.blue, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text.rich(TextSpan(children: [
                              TextSpan(text: p.title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                              if (p.detail.isNotEmpty)
                                TextSpan(text: '\n${p.detail}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                            ]))),
                          ]),
                        ),
                      const Divider(height: 24),
                      if (!g.sameName)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Text('Different names. They may be two people sharing a number.',
                              style: TextStyle(color: Color(0xFFB45309), fontSize: 13)),
                        ),
                      Row(children: [
                        Expanded(
                          child: Text('Becomes ${g.keep.title}\n${[...g.phones, ...g.emails].join(' · ')}',
                              style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.ink)),
                        ),
                        TextButton(onPressed: () => _merge([g]), child: const Text('Merge')),
                      ]),
                    ]),
                  ),
              ]),
            ),
      poor.isEmpty
          ? const EmptyNote(icon: Icons.verified_outlined, title: 'All complete', text: 'Every card has a name and a way to reach them.')
          : Column(children: [
              Expanded(
                child: Narrow(
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    for (final p in poor)
                      Panel(
                        padding: EdgeInsets.zero,
                        child: CheckboxListTile(
                            value: _picked.contains(p.id),
                            title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(p.noName ? 'No name' : 'No phone or email'),
                            onChanged: (v) => setState(() => v! ? _picked.add(p.id) : _picked.remove(p.id))),
                      ),
                  ]),
                ),
              ),
              if (_picked.isNotEmpty) DangerBar(label: 'Delete ${_picked.length}', onPressed: _delete),
            ]),
    ]);
  }
}
