import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../services/device.dart';
import '../services/history_store.dart';
import '../services/premium_service.dart';
import '../services/vault_store.dart';
import '../services/platform.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'actions.dart';
import 'backup_screen.dart';
import 'doc_screen.dart';
import 'home_tab.dart';
import 'paywall_screen.dart';
import 'viewer_screen.dart';

/// Hỏi Face ID, Touch ID hoặc mật mã của máy. null là máy không đặt khóa nào.
Future<bool?> confirmOwner(String reason) async {
  final auth = LocalAuthentication();
  try {
    if (!await auth.isDeviceSupported()) return null;
    return await auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
  } catch (e) {
    debugPrint('Auth: $e');
    return false;
  }
}

typedef ConfirmOwner = Future<bool?> Function(String reason);

class VaultTab extends StatelessWidget {
  const VaultTab({super.key, this.confirm = confirmOwner});
  final ConfirmOwner confirm;

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultStore>();
    if (v.unlocked) return const _Contents();
    return v.hasPin ? _Locked(confirm: confirm) : const _Setup();
  }
}

/// Đặt mã lần đầu: nhập hai lần cho chắc.
class _Setup extends StatefulWidget {
  const _Setup();

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  bool _started = false;

  @override
  Widget build(BuildContext context) => _started
      ? NewPin(onDone: context.read<VaultStore>().setPin)
      : EmptyNote(
          icon: Icons.lock_outline,
          title: 'Your private vault',
          text: 'Keep photos, videos, scanned papers and notes behind a passcode, away from ${Phone.photos}. '
              'TidySafe never uploads them. Deleting TidySafe deletes the vault, so make a backup now and then.',
          action: 'Create passcode',
          onAction: () => setState(() => _started = true));
}

class NewPin extends StatefulWidget {
  const NewPin({super.key, required this.onDone});
  final Future<void> Function(String) onDone;

  @override
  State<NewPin> createState() => _NewPinState();
}

class _NewPinState extends State<NewPin> {
  String? _first;
  String _note = 'You will need it to open the vault.';

  Future<bool> _enter(String pin) async {
    if (_first == null) {
      setState(() {
        _first = pin;
        _note = 'Enter it once more.';
      });
      return true;
    }
    if (pin != _first) {
      setState(() {
        _first = null;
        _note = 'The codes did not match. Start again.';
      });
      return false;
    }
    try {
      await widget.onDone(pin);
    } catch (e) {
      if (mounted) setState(() => _note = errorText(e));
    }
    return true;
  }

  @override
  Widget build(BuildContext context) =>
      PinPad(title: _first == null ? 'Choose a 6-digit passcode' : 'Repeat the passcode', note: _note, onPin: _enter);
}

class _Locked extends StatefulWidget {
  const _Locked({required this.confirm});
  final ConfirmOwner confirm;

  @override
  State<_Locked> createState() => _LockedState();
}

class _LockedState extends State<_Locked> {
  String? _note;

  Future<bool> _try(String pin) async {
    final v = context.read<VaultStore>();
    final r = await v.tryPin(pin);
    if (!mounted) return true;
    setState(() => _note = switch (r) {
          PinResult.ok => null,
          PinResult.wrong => 'Wrong passcode',
          PinResult.wait => 'Too many tries. Wait ${v.waitSeconds} seconds.',
        });
    return r == PinResult.ok;
  }

  Future<void> _owner() async {
    final v = context.read<VaultStore>();
    final ok = await widget.confirm('Open your private vault');
    if (ok == true) return v.openAsOwner();
    if (ok == null && mounted) setState(() => _note = Phone.lockHint);
  }

  /// Quên mã: chủ máy xác nhận bằng Face ID hoặc mật mã máy rồi đặt mã mới, đồ trong két còn nguyên.
  Future<void> _forgot() async {
    final nav = Navigator.of(context);
    final v = context.read<VaultStore>();
    final ok = await widget.confirm('Confirm it is you to set a new vault passcode');
    if (!mounted) return;
    if (ok != true) {
      return setState(() => _note = ok == null
          ? Phone.lockHint
          : 'We could not confirm it is you.');
    }
    await nav.push(MaterialPageRoute(
        builder: (c) => Scaffold(
            appBar: AppBar(title: const Text('New passcode')),
            body: NewPin(onDone: (p) async {
              await v.setPin(p);
              nav.pop();
            }))));
  }

  @override
  Widget build(BuildContext context) => PinPad(
        title: 'Enter your passcode',
        note: _note,
        onPin: _try,
        onOwner: context.watch<VaultStore>().biometrics ? _owner : null,
        onForgot: _forgot,
      );
}

class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.title, this.note, required this.onPin, this.onOwner, this.onForgot});
  final String title;
  final String? note;

  /// Trả về false nếu mã sai, để rung báo.
  final Future<bool> Function(String) onPin;
  final VoidCallback? onOwner, onForgot;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  bool _busy = false;

  Future<void> _tap(String n) async {
    if (_busy || _pin.length >= VaultStore.pinLength) return;
    setState(() => _pin += n);
    HapticFeedback.selectionClick();
    if (_pin.length < VaultStore.pinLength) return;
    _busy = true;
    await Future<void>.delayed(const Duration(milliseconds: 90)); // kịp thấy chấm cuối sáng lên
    final ok = await widget.onPin(_pin);
    if (!ok) HapticFeedback.heavyImpact();
    _busy = false;
    if (mounted) setState(() => _pin = '');
  }

  Widget _key(Widget child, String label, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.all(7),
        child: SizedBox(
          width: 70,
          height: 70,
          child: Semantics(
            label: label,
            button: true,
            excludeSemantics: true,
            onTap: onTap,
            child: Material(
                color: Colors.white,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap, child: Center(child: child))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, size: 40, color: AppColors.blue),
            const SizedBox(height: 10),
            Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 6),
            Text(widget.note ?? ' ', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 14),
            Semantics(
              label: '${_pin.length} of ${VaultStore.pinLength} digits entered',
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < VaultStore.pinLength; i++)
                  Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _pin.length ? AppColors.blue : null,
                          border: Border.all(color: AppColors.blue, width: 1.6))),
              ]),
            ),
            const SizedBox(height: 14),
            for (final row in const ['123', '456', '789'])
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final n in row.split('')) _key(_digit(n), n, () => _tap(n)),
              ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              widget.onOwner == null
                  ? const SizedBox(width: 84)
                  : _key(Icon(Phone.android ? Icons.fingerprint : Icons.face, size: 28, color: AppColors.blue), 'Use ${Phone.face}', widget.onOwner),
              _key(_digit('0'), '0', () => _tap('0')),
              _key(const Icon(Icons.backspace_outlined, color: AppColors.ink), 'Delete digit',
                  () => _pin.isEmpty || _busy ? null : setState(() => _pin = _pin.substring(0, _pin.length - 1))),
            ]),
            if (widget.onForgot != null) TextButton(onPressed: widget.onForgot, child: const Text('Forgot passcode?')),
          ]),
        ),
      );

  static Widget _digit(String n) =>
      Text(n, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w600, color: AppColors.ink));
}

enum _Part { media, docs, notes }

/// Bên trong két.
class _Contents extends StatefulWidget {
  const _Contents();

  @override
  State<_Contents> createState() => _ContentsState();
}

class _ContentsState extends State<_Contents> {
  _Part _part = _Part.media;
  String? _busy;
  final Set<String> _picked = {};

  Future<void> _add() async {
    final v = context.read<VaultStore>(), store = context.read<CleanerStore>();
    final pro = context.read<PremiumService>().isPremium;
    final room = pro ? null : freeVaultItems - v.media.length;
    if (room != null && room <= 0) {
      return openPaywall(context, reason: 'The free vault holds $freeVaultItems items. Go PRO to keep as many as you like.');
    }
    final list = await push<List<Media>>(context, PickScreen(limit: room));
    if (list == null || list.isEmpty || !mounted) return;
    setState(() => _busy = 'Moving 0 of ${list.length}');
    final r = await v.add(list, onProgress: (n) {
      if (mounted) setState(() => _busy = 'Moving $n of ${list.length}');
    });
    if (mounted) setState(() => _busy = null);
    if (!mounted) return;
    if (r.error != null) toast(context, r.error!);
    if (r.done.isEmpty) return;
    if (!await confirm(
            context,
            'Remove from ${Phone.photos}?',
            '${plural(r.done.length, 'item')} now in your vault. Delete the originals so they are only here? '
                '${!Phone.android ? 'Also empty Recently Deleted in Photos.' : Phone.sdk >= 30 ? 'They stay in the trash of your gallery for up to 30 days unless you empty it.' : ''}',
            'Delete originals') ||
        !mounted) {
      return;
    }
    try {
      await store.delete(r.done, log: null);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  Future<void> _put(VaultStore v, List<VaultItem> list) async {
    setState(() => _busy = 'Returning to ${Phone.photos}');
    final r = await v.putBack(list);
    if (!mounted) return;
    setState(() {
      _busy = null;
      _picked.clear();
    });
    toast(context, r.error ?? '${plural(r.done, 'item')} back in ${Phone.photos}.');
    context.read<CleanerStore>().scan();
  }

  Future<void> _delete(VaultStore v, List<VaultItem> list) async {
    if (!await confirm(context, 'Delete ${plural(list.length, 'item')}?',
        'They are erased from the vault for good. This cannot be undone.', 'Delete')) {
      return;
    }
    try {
      await v.remove(list);
      if (mounted) setState(_picked.clear);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  Future<void> _scan() async {
    final v = context.read<VaultStore>();
    if (!context.read<PremiumService>().isPremium && v.docs.length >= freeVaultDocs) {
      return openPaywall(context, reason: 'The free vault holds $freeVaultDocs scans. Go PRO to keep as many as you like.');
    }
    setState(() => _busy = 'Opening the scanner');
    try {
      await v.scan();
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
    if (mounted) setState(() => _busy = null);
  }

  void _note([VaultNote? n]) {
    final v = context.read<VaultStore>();
    if (n == null && !context.read<PremiumService>().isPremium && v.notes.length >= freeVaultNotes) {
      openPaywall(context, reason: 'The free vault holds $freeVaultNotes notes. Go PRO to write as many as you like.');
      return;
    }
    push(context, NoteScreen(note: n));
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultStore>();
    if (v.broken) {
      return const EmptyNote(
          icon: Icons.error_outline,
          title: 'The vault list could not be read',
          text: 'Your files are still on this device and have not been changed. Please restart your phone and try again, '
              'or contact support before deleting the app.');
    }
    final chosen = [for (final i in v.items) if (_picked.contains(i.id)) i];
    return Stack(children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
          child: Row(children: [
            Expanded(
              child: SegmentedButton(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: _Part.media, label: Text('Media (${v.media.length})')),
                  ButtonSegment(value: _Part.docs, label: Text('Scans (${v.docs.length})')),
                  ButtonSegment(value: _Part.notes, label: Text('Notes (${v.notes.length})')),
                ],
                selected: {_part},
                onSelectionChanged: (s) => setState(() {
                  _part = s.first;
                  _picked.clear();
                }),
              ),
            ),
            IconButton(
                tooltip: 'Backup',
                icon: const Icon(Icons.settings_backup_restore),
                onPressed: () => push(context, const BackupScreen())),
            IconButton(tooltip: 'Lock vault', icon: const Icon(Icons.lock_outline), onPressed: v.lock),
          ]),
        ),
        Expanded(
            child: switch (_part) {
          _Part.media => _grid(v.media),
          _Part.docs => _docList(v.docs),
          _Part.notes => _noteList(v),
        }),
        if (chosen.isNotEmpty)
          BottomBar(
            child: Row(children: [
              Expanded(
                  child: FilledButton(onPressed: () => _put(v, chosen), child: Text('${Phone.android ? 'To gallery' : 'To Photos'} (${chosen.length})'))),
              const SizedBox(width: 10),
              IconButton.filled(
                  tooltip: 'Delete from vault',
                  style: IconButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size(52, 52)),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(v, chosen)),
            ]),
          )
        else
          BottomBar(
            child: FilledButton.icon(
                icon: Icon(_part == _Part.docs ? Icons.document_scanner_outlined : Icons.add),
                label: Text(switch (_part) {
                  _Part.media => Phone.android ? 'Add from gallery' : 'Add from Photos',
                  _Part.docs => 'Scan a document',
                  _Part.notes => 'New note',
                }),
                onPressed: switch (_part) { _Part.media => _add, _Part.docs => _scan, _Part.notes => _note }),
          ),
      ]),
      if (_busy != null)
        Positioned.fill(
          child: ColoredBox(
            color: Colors.white70,
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 14),
                Text(_busy!, style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _docList(List<VaultItem> docs) => docs.isEmpty
      ? const EmptyNote(
          icon: Icons.document_scanner_outlined,
          title: 'No scans yet',
          text: 'Scan ID cards, contracts or receipts into a PDF that only opens here.')
      : Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            for (final i in docs)
              Panel(
                padding: EdgeInsets.zero,
                child: ListTile(
                    leading: SizedBox(
                        width: 44,
                        height: 56,
                        child: Picture(DeviceImage.file(
                            context.read<Device>(), context.read<VaultStore>().pathOf(i.file), 200, isVideo: false))),
                    title: Text(i.name!,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${plural(i.pages, 'page')} · ${sizeText(i.bytes)} · '
                        '${dateText(DateTime.fromMillisecondsSinceEpoch(i.createdMs))}'),
                    onTap: () => push(context, DocScreen(id: i.id))),
              ),
          ]),
        );

  Widget _grid(List<VaultItem> list) => list.isEmpty
      ? const EmptyNote(icon: Icons.photo_outlined, title: 'The vault is empty', text: 'Add photos and videos you want to keep to yourself.')
      : GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          gridDelegate: mediaGrid,
          itemCount: list.length,
          itemBuilder: (_, i) => VaultTile(
              item: list[i],
              selected: _picked.contains(list[i].id),
              onSelect: () =>
                  setState(() => _picked.contains(list[i].id) ? _picked.remove(list[i].id) : _picked.add(list[i].id)),
              onOpen: () => push(context, VaultViewer(items: list, start: i))),
        );

  Widget _noteList(VaultStore v) => v.notes.isEmpty
      ? const EmptyNote(icon: Icons.note_alt_outlined, title: 'No notes yet', text: 'Write down things only you should read.')
      : Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            for (final n in v.notes)
              Panel(
                padding: EdgeInsets.zero,
                child: ListTile(
                    title: Text(n.title.isEmpty ? 'Empty note' : n.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([dateText(n.updated), if (n.preview.isNotEmpty) n.preview].join(' · '),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _note(n)),
              ),
          ]),
        );
}

class VaultViewer extends StatefulWidget {
  const VaultViewer({super.key, required this.items, required this.start});
  final List<VaultItem> items;
  final int start;

  @override
  State<VaultViewer> createState() => _VaultViewerState();
}

class _VaultViewerState extends State<VaultViewer> {
  late final _pages = PageController(initialPage: widget.start);
  late int _at = widget.start;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = context.read<Device>(), v = context.read<VaultStore>();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text('${_at + 1} of ${widget.items.length}', style: const TextStyle(fontSize: 16))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: widget.items.length,
              onPageChanged: (i) => setState(() => _at = i),
              itemBuilder: (_, i) {
                final it = widget.items[i], path = v.pathOf(it.file);
                return BigPicture(
                    image: DeviceImage.file(d, path, 1800, isVideo: it.isVideo),
                    label: it.isVideo ? 'Video' : 'Photo',
                    onPlay: it.isVideo ? () => playVideo(context, path: path) : null);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('${dateText(DateTime.fromMillisecondsSinceEpoch(widget.items[_at].createdMs))} · ${sizeText(widget.items[_at].bytes)}',
                style: const TextStyle(color: Colors.white)),
          ),
        ]),
      ),
    );
  }
}

/// Viết ghi chú. Rời màn là tự lưu; xóa hết chữ là xóa ghi chú.
class NoteScreen extends StatefulWidget {
  const NoteScreen({super.key, this.note});
  final VaultNote? note;

  @override
  State<NoteScreen> createState() => _NoteScreenState();
}

class _NoteScreenState extends State<NoteScreen> {
  late final _text = TextEditingController(text: widget.note?.text);
  late final VaultStore _vault = context.read<VaultStore>();
  late final AppLifecycleListener _life;
  late VaultNote? _note = widget.note;
  bool _gone = false;
  Future<void> _saving = Future.value();

  @override
  void initState() {
    super.initState();
    _vault;
    // Màn này sẽ bị đóng khi app xuống nền, nên lưu ngay từ lúc sắp rời.
    _life = AppLifecycleListener(onInactive: _save);
  }

  Future<void> _save() {
    final text = _text.text;
    return _saving = _saving.then((_) async {
      if (_gone || text == (_note?.text ?? '')) return;
      if (text.trim().isEmpty) {
        final n = _note;
        _note = null;
        if (n != null) await _vault.removeNote(n);
      } else {
        _note = await _vault.saveNote(_note, text);
      }
    }).catchError((Object e) => debugPrint('Note: $e'));
  }

  @override
  void dispose() {
    _save().whenComplete(_text.dispose);
    _life.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    if (!await confirm(context, 'Delete this note?', 'This cannot be undone.', 'Delete')) return;
    _gone = true;
    final n = _note;
    if (n != null) await _vault.removeNote(n);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Note'), actions: [
          IconButton(tooltip: 'Delete note', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ]),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _text,
              autofocus: widget.note == null,
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              // Không cho bàn phím học những gì viết trong két.
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontSize: 17, height: 1.5),
              decoration: const InputDecoration(border: InputBorder.none, hintText: 'Write something private'),
            ),
          ),
        ),
      );
}

/// Chọn ảnh, video để đưa vào két.
class PickScreen extends StatefulWidget {
  const PickScreen({super.key, this.limit});
  final int? limit;

  @override
  State<PickScreen> createState() => _PickScreenState();
}

class _PickScreenState extends State<PickScreen> {
  final Set<String> _picked = {};

  void _tap(Media m) {
    final cap = widget.limit;
    if (!_picked.contains(m.id) && cap != null && _picked.length >= cap) {
      return toast(context, 'The free vault has room for ${plural(cap, 'more item')}.');
    }
    setState(() => _picked.contains(m.id) ? _picked.remove(m.id) : _picked.add(m.id));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CleanerStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Add to vault')),
      body: !s.access.ok
          ? const AccessNote()
          : s.all.isEmpty
              ? EmptyNote(
                  icon: Icons.photo_library_outlined,
                  title: s.scanning ? 'Loading your photos' : 'No photos',
                  text: s.scanning ? 'The first check can take a little while.' : 'There is nothing to add yet.')
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: mediaGrid,
                  itemCount: s.all.length,
                  itemBuilder: (_, i) => MediaTile(
                      media: s.all[i], selected: _picked.contains(s.all[i].id), onSelect: () => _tap(s.all[i]))),
      bottomNavigationBar: _picked.isEmpty
          ? null
          : BottomBar(
              child: FilledButton(
                  onPressed: () => Navigator.pop(context, [for (final m in s.all) if (_picked.contains(m.id)) m]),
                  child: Text('Move ${plural(_picked.length, 'item')} to vault'))),
    );
  }
}
