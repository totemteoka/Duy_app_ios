import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'actions.dart';
import 'viewer_screen.dart';

extension PileText on Pile {
  String get title => switch (this) {
        Pile.duplicates => 'Duplicates',
        Pile.similar => 'Similar photos',
        Pile.screenshots => 'Screenshots',
        Pile.blurry => 'Blurry photos',
        Pile.recordings => 'Screen recordings',
        Pile.largeVideos => 'Large videos',
      };

  IconData get icon => switch (this) {
        Pile.duplicates => Icons.copy_all_outlined,
        Pile.similar => Icons.burst_mode_outlined,
        Pile.screenshots => Icons.screenshot_outlined,
        Pile.blurry => Icons.blur_on,
        Pile.recordings => Icons.screen_share_outlined,
        Pile.largeVideos => Icons.video_file_outlined,
      };

  Color get color => switch (this) {
        Pile.duplicates => AppColors.blue,
        Pile.similar => const Color(0xFF7C3AED),
        Pile.screenshots => const Color(0xFF0E8F83),
        Pile.blurry => const Color(0xFFB45309),
        Pile.recordings => const Color(0xFFBE185D),
        Pile.largeVideos => const Color(0xFFC2410C),
      };

  bool get grouped => this == Pile.duplicates || this == Pile.similar;
}

/// Một nhóm cần dọn: xem, chọn rồi xóa. Trùng và gần giống thì chọn sẵn các bản thừa.
class PileScreen extends StatefulWidget {
  const PileScreen({super.key, required this.pile});
  final Pile pile;

  @override
  State<PileScreen> createState() => _PileScreenState();
}

class _PileScreenState extends State<PileScreen> {
  late final Set<String> _picked = {
    if (widget.pile.grouped) for (final m in context.read<CleanerStore>().piles[widget.pile] ?? <Media>[]) m.id,
  };
  bool _busy = false;

  void _toggle(Media m) => setState(() => _picked.contains(m.id) ? _picked.remove(m.id) : _picked.add(m.id));

  void _open(List<Media> list, int i) =>
      push(context, ViewerScreen(items: list, start: i, selected: (m) => _picked.contains(m.id), onToggle: _toggle));

  Future<void> _delete(List<Media> chosen, List<MediaGroup> groups) async {
    final whole = groups.where((g) => g.items.every((m) => _picked.contains(m.id))).length;
    if (whole > 0 &&
        !await confirm(context, 'Keep none of them?',
            'In ${plural(whole, 'group')} you picked every photo, so no copy will be left.', 'Delete all')) {
      return;
    }
    if (!mounted) return;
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
    final s = context.watch<CleanerStore>();
    final p = widget.pile;
    final groups = switch (p) { Pile.duplicates => s.duplicates, Pile.similar => s.similar, _ => <MediaGroup>[] };
    final items = p.grouped ? [for (final g in groups) ...g.items] : s.piles[p] ?? <Media>[];
    final chosen = [for (final m in items) if (_picked.contains(m.id)) m];
    final bytes = chosen.fold(0, (n, m) => n + m.bytes);
    Widget tile(List<Media> list, int i, {String? badge}) => MediaTile(
        media: list[i],
        badge: badge,
        selected: _picked.contains(list[i].id),
        onSelect: () => _toggle(list[i]),
        onOpen: () => _open(list, i));

    return Scaffold(
      appBar: AppBar(title: Text(p.title), actions: [
        if (items.isNotEmpty)
          TextButton(
            onPressed: () => setState(() {
              if (_picked.isNotEmpty) return _picked.clear();
              _picked.addAll([for (final m in p.grouped ? s.piles[p]! : items) m.id]);
            }),
            child: Text(_picked.isNotEmpty ? 'Clear' : p.grouped ? 'Pick extras' : 'Select all'),
          ),
      ]),
      body: items.isEmpty
          ? const EmptyNote(icon: Icons.verified_outlined, title: 'All tidy here', text: 'There is nothing left to review in this group.')
          : CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                sliver: SliverToBoxAdapter(child: Text(_hint(p), style: const TextStyle(color: AppColors.muted, height: 1.4))),
              ),
              if (p.grouped)
                SliverList.builder(
                  itemCount: groups.length,
                  itemBuilder: (_, g) {
                    final list = groups[g].items;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 0, 16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${plural(list.length, list.first.isVideo ? 'video' : 'photo')} · ${dateText(list.first.created)}',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 140,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(right: 16),
                            itemCount: list.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (_, i) => SizedBox(width: 125, child: tile(list, i, badge: i == 0 ? 'BEST' : null)),
                          ),
                        ),
                      ]),
                    );
                  },
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.builder(
                      gridDelegate: mediaGrid, itemCount: items.length, itemBuilder: (_, i) => tile(items, i)),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ]),
      bottomNavigationBar: chosen.isEmpty
          ? null
          : DangerBar(
              label: 'Delete ${countText(chosen.length)} · ${sizeText(bytes)}',
              onPressed: _busy ? null : () => _delete(chosen, groups)),
    );
  }

  static String _hint(Pile p) => switch (p) {
        Pile.duplicates => 'The best copy stays. Extra copies are picked for you; tap any photo to compare.',
        Pile.similar => 'Shots of the same scene taken within minutes. Check them before deleting, faces can differ.',
        Pile.screenshots => 'Pick the ones you no longer need.',
        Pile.blurry => 'These look out of focus. Nothing is picked, because some may still matter to you.',
        Pile.recordings => 'Screen recordings are often large and quickly forgotten.',
        Pile.largeVideos => 'Videos over 50 MB, largest first. You can also shrink them in the Videos tab.',
      };
}
