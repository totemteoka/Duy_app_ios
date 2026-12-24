import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../services/device.dart';
import '../services/history_store.dart';
import '../services/platform.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'actions.dart';
import 'home_tab.dart';
import 'viewer_screen.dart';

/// Nén nhiều ảnh lớn một lượt. Có xong mọi bản nhỏ rồi mới xin xóa bản gốc;
/// người dùng không cho xóa thì bỏ các bản nhỏ, thư viện trở về như cũ.
class ShrinkScreen extends StatefulWidget {
  const ShrinkScreen({super.key});

  @override
  State<ShrinkScreen> createState() => _ShrinkScreenState();
}

class _ShrinkScreenState extends State<ShrinkScreen> {
  static const _minBytes = 1500000, _batch = 500;
  final Set<String> _picked = {};
  bool _small = false, _stop = false;
  int? _done;
  int _total = 0;

  void _toggle(Media m) => setState(() => _picked.contains(m.id) ? _picked.remove(m.id) : _picked.add(m.id));

  Future<void> _start(List<Media> chosen) async {
    final store = context.read<CleanerStore>(), history = context.read<HistoryStore>(), device = context.read<Device>();
    final n = await allowance(context, FreeUse.shrink, chosen.length, 'photo');
    if (n == 0 || !mounted) return;
    final list = chosen.take(n).toList();
    setState(() {
      _done = 0;
      _total = list.length;
      _stop = false;
    });
    final ready = <Media, ({String id, int bytes})>{};
    var skipped = 0;
    String? error;
    for (final m in list) {
      if (_stop || !mounted) break;
      try {
        final r = await device.shrinkPhoto(m.id, small: _small);
        r == null ? skipped++ : ready[m] = r;
      } catch (e) {
        debugPrint('Shrink: $e');
        error = errorText(e);
      }
      if (mounted) setState(() => _done = _done! + 1);
    }

    final saved = ready.entries.fold(0, (s, e) => s + e.key.bytes - e.value.bytes);
    var gone = false;
    if (ready.isNotEmpty) {
      Future<void> discard() => device.discardCopies([for (final r in ready.values) r.id]);
      try {
        gone = await store.delete(ready.keys, log: null, copies: {for (final e in ready.entries) e.key.id: e.value.id});
        if (!gone) await discard();
      } catch (e) {
        debugPrint('Originals: $e');
        if (Phone.android) {
          // Có thể đã xóa được một phần, nên giữ hết các bản nhỏ.
          error = 'Some originals could not be deleted. The smaller copies were kept too.';
        } else {
          // iOS đổi tất cả trong một lần, hỏng thì ảnh gốc còn nguyên.
          error = errorText(e);
          await discard().catchError((Object e) => debugPrint('Discard: $e'));
        }
      }
    }
    if (gone) await history.add(CleanKind.shrink, ready.length, saved);
    if (mounted && gone) await spend(context, FreeUse.shrink, ready.length);
    if (mounted) {
      setState(() {
        _done = null;
        _picked.clear();
      });
      final rest = skipped == 0 ? '' : ' ${plural(skipped, 'photo')} skipped, as shrinking would not help or would lose something.';
      toast(
          context,
          gone
              ? 'Saved ${sizeText(saved)} in ${plural(ready.length, 'photo')}.$rest${error == null ? '' : ' $error'}${Phone.afterDelete}'
              : error ?? (ready.isEmpty ? 'Nothing was changed.$rest' : 'Nothing was changed. Your originals are still there.'));
    }
    if (ready.isNotEmpty) await store.scan();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CleanerStore>();
    // Bỏ ảnh yêu thích vì bản mới sẽ mất dấu yêu thích.
    final items = [
      for (final m in s.all)
        if (!m.isVideo && !m.isScreenshot && !m.isFavorite && m.bytes >= _minBytes) m,
    ]..sort((a, b) => b.bytes.compareTo(a.bytes));
    final chosen = [for (final m in items) if (_picked.contains(m.id)) m].take(_batch).toList();
    final busy = _done != null;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Shrink photos'), actions: [
          if (items.isNotEmpty && !busy)
            TextButton(
              onPressed: () =>
                  setState(() => chosen.isEmpty ? _picked.addAll([for (final m in items.take(_batch)) m.id]) : _picked.clear()),
              child: Text(chosen.isEmpty ? 'Select all' : 'Clear'),
            ),
        ]),
        body: !s.access.ok
            ? const AccessNote()
            : busy
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_stop ? 'Finishing' : '$_done of $_total',
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink)),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(value: _done! / _total, minHeight: 8, borderRadius: BorderRadius.circular(4)),
                        const SizedBox(height: 12),
                        const Text('Keep TidySafe open until it is done.', style: TextStyle(color: AppColors.muted)),
                        const SizedBox(height: 20),
                        OutlinedButton(onPressed: _stop ? null : () => setState(() => _stop = true), child: const Text('Stop here')),
                      ]),
                    ),
                  )
                : items.isEmpty
                    ? EmptyNote(
                        icon: Icons.photo_size_select_large,
                        title: s.scanning ? 'Looking for photos' : 'No large photos',
                        text: s.scanning ? 'This takes a moment the first time.' : 'Photos over 1.5 MB will show up here.')
                    : CustomScrollView(slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          sliver: SliverToBoxAdapter(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                  '${plural(items.length, 'photo')} · ${sizeText(items.fold(0, (n, m) => n + m.bytes))}\n'
                                  'Smaller copies replace the originals. Date and place are kept.',
                                  style: const TextStyle(color: AppColors.muted, height: 1.4)),
                              const SizedBox(height: 8),
                              Wrap(spacing: 8, children: [
                                ChoiceChip(
                                    label: const Text('High quality'),
                                    selected: !_small,
                                    onSelected: (_) => setState(() => _small = false)),
                                ChoiceChip(
                                    label: const Text('Smallest'), selected: _small, onSelected: (_) => setState(() => _small = true)),
                              ]),
                              Text(
                                  _small
                                      ? 'Up to 2048 pixels wide. Fine on a phone, not for large prints.'
                                      : 'Up to 3072 pixels wide. Looks the same on a phone and prints well.',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                            ]),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverGrid.builder(
                            gridDelegate: mediaGrid,
                            itemCount: items.length,
                            itemBuilder: (_, i) => MediaTile(
                                media: items[i],
                                selected: _picked.contains(items[i].id),
                                onSelect: () => _toggle(items[i]),
                                onOpen: () => push(
                                    context,
                                    ViewerScreen(
                                        items: items, start: i, selected: (m) => _picked.contains(m.id), onToggle: _toggle))),
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ]),
        bottomNavigationBar: chosen.isEmpty || busy
            ? null
            : BottomBar(
                child: FilledButton.icon(
                    icon: const Icon(Icons.photo_size_select_large),
                    label: Text('Shrink ${countText(chosen.length)} · ${sizeText(chosen.fold(0, (n, m) => n + m.bytes))}'),
                    onPressed: () => _start(chosen))),
      ),
    );
  }
}
