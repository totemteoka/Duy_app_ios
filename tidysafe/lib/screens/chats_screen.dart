import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../services/platform.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'actions.dart';
import 'viewer_screen.dart';

/// Ảnh và video do Zalo, WhatsApp, Telegram lưu vào máy, lọc theo app và theo tuổi.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  static const _ages = [(0, 'Any age'), (30, 'Over 1 month'), (182, 'Over 6 months'), (365, 'Over 1 year')];
  final Set<String> _picked = {};
  ChatApp? _app;
  int _days = 0;
  bool _largest = false, _busy = false;

  /// Đổi bộ lọc thì bỏ chọn hết, để không xóa nhầm thứ đang bị ẩn.
  void _filter(VoidCallback change) => setState(() {
        change();
        _picked.clear();
      });

  void _toggle(Media m) => setState(() => _picked.contains(m.id) ? _picked.remove(m.id) : _picked.add(m.id));

  Future<void> _delete(List<Media> chosen) async {
    setState(() => _busy = true);
    final gone = await deleteMedia(context, chosen);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _picked.removeAll(gone.map((m) => m.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = context.watch<CleanerStore>().chats;
    int size(Iterable<Media> l) => l.fold(0, (n, m) => n + m.bytes);
    final apps = [for (final a in ChatApp.values) if (all.any((m) => m.chat == a)) a];
    // App vừa bị xóa hết ảnh thì nút lọc của nó cũng mất, nên quay về xem tất cả.
    final app = apps.contains(_app) ? _app : null;
    final before = DateTime.now().subtract(Duration(days: _days));
    final items = [
      for (final m in all)
        if ((app == null || m.chat == app) && (_days == 0 || m.created.isBefore(before))) m,
    ];
    if (_largest) items.sort((a, b) => b.bytes.compareTo(a.bytes));
    final chosen = [for (final m in items) if (_picked.contains(m.id)) m];

    return Scaffold(
      appBar: AppBar(title: const Text('Chat photos and videos'), actions: [
        if (items.isNotEmpty)
          TextButton(
            onPressed: () => setState(() => chosen.isEmpty ? _picked.addAll([for (final m in items) m.id]) : _picked.clear()),
            child: Text(chosen.isEmpty ? 'Select all' : 'Clear'),
          ),
      ]),
      body: all.isEmpty
          ? const EmptyNote(icon: Icons.verified_outlined, title: 'All tidy here', text: 'There are no saved chat photos or videos left.')
          : CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                        Phone.android
                            ? 'Deleted items also disappear from the chat on this phone and may not download again.'
                            : 'These are the copies your chat apps saved to Photos. The chats themselves are not changed.',
                        style: const TextStyle(color: AppColors.muted, height: 1.4)),
                    const SizedBox(height: 8),
                    if (apps.length > 1)
                      Wrap(spacing: 8, children: [
                        for (final a in [null, ...apps])
                          ChoiceChip(
                              label: Text('${a?.label ?? 'All'} · ${sizeText(size(all.where((m) => a == null || m.chat == a)))}'),
                              selected: app == a,
                              onSelected: (_) => _filter(() => _app = a)),
                      ]),
                    Wrap(spacing: 8, children: [
                      for (final (days, label) in _ages)
                        ChoiceChip(label: Text(label), selected: _days == days, onSelected: (_) => _filter(() => _days = days)),
                      FilterChip(
                          label: const Text('Largest first'),
                          selected: _largest,
                          onSelected: (v) => setState(() => _largest = v)),
                    ]),
                  ]),
                ),
              ),
              if (items.isEmpty)
                const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyNote(icon: Icons.verified_outlined, title: 'Nothing this old', text: 'Try a shorter time.'))
              else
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
      bottomNavigationBar: chosen.isEmpty
          ? null
          : DangerBar(
              label: 'Delete ${countText(chosen.length)} · ${sizeText(size(chosen))}',
              onPressed: _busy ? null : () => _delete(chosen)),
    );
  }
}
