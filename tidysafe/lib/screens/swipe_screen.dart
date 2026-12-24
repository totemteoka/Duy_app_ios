import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../services/device.dart';
import '../services/platform.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'actions.dart';
import 'viewer_screen.dart';

/// Chọn một tháng để dọn bằng cách vuốt.
class MonthsScreen extends StatelessWidget {
  const MonthsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CleanerStore>();
    final months = <(int, int), List<Media>>{};
    for (final m in s.all) {
      (months[(m.created.year, m.created.month)] ??= []).add(m);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Swipe to clean')),
      body: months.isEmpty
          ? const EmptyNote(icon: Icons.photo_library_outlined, title: 'No photos yet', text: 'Your photos will show up here month by month.')
          : Narrow(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                for (final e in months.entries)
                  Builder(builder: (context) {
                    final left = [for (final m in e.value) if (!s.kept.contains(m.id)) m];
                    return Panel(
                      padding: EdgeInsets.zero,
                      child: ToolRow(
                        icon: left.isEmpty ? Icons.check_circle : Icons.calendar_month,
                        color: left.isEmpty ? const Color(0xFF0E8F83) : AppColors.blue,
                        title: '${monthNames[e.key.$2 - 1]} ${e.key.$1}',
                        subtitle: left.isEmpty
                            ? 'All reviewed'
                            : '${countText(left.length)} to review · ${sizeText(left.fold(0, (n, m) => n + m.bytes))}',
                        onTap: left.isEmpty
                            ? null
                            : () => push(context, SwipeScreen(items: left, title: '${monthNames[e.key.$2 - 1]} ${e.key.$1}')),
                      ),
                    );
                  }),
                if (s.kept.isNotEmpty)
                  TextButton(onPressed: s.forgetKept, child: const Text('Review everything again')),
              ]),
            ),
    );
  }
}

/// Vuốt trái để xóa, vuốt phải để giữ. Chỉ xóa thật ở cuối, sau khi người dùng xác nhận.
class SwipeScreen extends StatefulWidget {
  const SwipeScreen({super.key, required this.items, required this.title});
  final List<Media> items;
  final String title;

  @override
  State<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends State<SwipeScreen> with SingleTickerProviderStateMixin {
  final List<bool> _drop = [];
  double _dx = 0;
  bool _busy = false;
  late final CleanerStore _store = context.read<CleanerStore>();
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));

  int get _at => _drop.length;
  bool get _finished => _at >= widget.items.length;
  List<Media> get _doomed => [for (final (i, d) in _drop.indexed) if (d) widget.items[i]];

  @override
  void initState() {
    super.initState();
    _store; // lấy sẵn vì dispose không đọc được context
  }

  @override
  void dispose() {
    _fly.dispose();
    // Thoát giữa chừng vẫn nhớ những tấm đã chọn giữ.
    final keep = [for (final (i, d) in _drop.indexed) if (!d) widget.items[i].id];
    if (keep.isNotEmpty) Future.microtask(() => _store.keep(keep));
    super.dispose();
  }

  Future<void> _go(bool drop) async {
    if (_fly.isAnimating || _finished) return;
    final from = _dx, to = MediaQuery.sizeOf(context).width * (drop ? -1.3 : 1.3);
    void move() => setState(() => _dx = from + (to - from) * _fly.value);
    _fly.addListener(move);
    await _fly.forward(from: 0);
    _fly.removeListener(move);
    if (!mounted) return;
    setState(() {
      _drop.add(drop);
      _dx = 0;
    });
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    final want = _doomed;
    final gone = await deleteMedia(context, want);
    if (!mounted) return;
    setState(() => _busy = false);
    if (gone.isNotEmpty) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final doomed = _doomed;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo),
            onPressed: _drop.isEmpty || _busy ? null : () => setState(_drop.removeLast)),
      ]),
      body: SafeArea(
        child: Narrow(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: _finished ? _summary(doomed) : _cards(doomed),
          ),
        ),
      ),
    );
  }

  Widget _cards(List<Media> doomed) {
    final d = context.read<Device>();
    final m = widget.items[_at];
    final next = _at + 1 < widget.items.length ? widget.items[_at + 1] : null;
    Widget card(Media m) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(
            color: const Color(0xFFDDE4F2),
            child: Picture(DeviceImage.photo(d, m.id, 1200), fit: BoxFit.contain, label: mediaLabel(m))));
    final pull = (_dx / 110).clamp(-1.0, 1.0);
    return Column(children: [
      LinearProgressIndicator(value: _at / widget.items.length, borderRadius: BorderRadius.circular(4), minHeight: 6),
      const SizedBox(height: 8),
      Text('${_at + 1} of ${widget.items.length} · ${doomed.length} to delete', style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 12),
      Expanded(
        child: Stack(fit: StackFit.expand, children: [
          if (next != null) ExcludeSemantics(child: card(next)),
          GestureDetector(
            onTap: () => push(context, ViewerScreen(items: [m], start: 0)),
            onHorizontalDragUpdate: (e) => _fly.isAnimating ? null : setState(() => _dx += e.delta.dx),
            onHorizontalDragEnd: (e) {
              final v = e.primaryVelocity ?? 0;
              if (_dx.abs() > 110 || (v.abs() > 700 && v.sign == _dx.sign)) {
                _go(_dx < 0);
              } else {
                setState(() => _dx = 0);
              }
            },
            child: Transform.translate(
              offset: Offset(_dx, 0),
              child: Transform.rotate(
                angle: _dx / 1800,
                child: Stack(fit: StackFit.expand, children: [
                  card(m),
                  if (pull != 0)
                    Align(
                      alignment: pull < 0 ? Alignment.topRight : Alignment.topLeft,
                      child: Opacity(
                        opacity: pull.abs(),
                        child: Container(
                          margin: const EdgeInsets.all(20),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                              color: pull < 0 ? AppColors.danger : const Color(0xFF0E8F83),
                              borderRadius: BorderRadius.circular(12)),
                          child: Text(pull < 0 ? 'DELETE' : 'KEEP',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      Text('${dateText(m.created)} · ${m.isVideo ? '${lengthText(m.durationMs)} video · ' : ''}${sizeText(m.bytes)}',
          style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
              onPressed: () => _go(true)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0E8F83)),
              icon: const Icon(Icons.favorite_outline),
              label: const Text('Keep'),
              onPressed: () => _go(false)),
        ),
      ]),
      if (doomed.isNotEmpty)
        TextButton(
            onPressed: _busy ? null : _delete,
            child: Text('Finish now and delete ${doomed.length}', style: const TextStyle(color: AppColors.danger))),
    ]);
  }

  Widget _summary(List<Media> doomed) => doomed.isEmpty
      ? EmptyNote(
          icon: Icons.verified_outlined,
          title: 'You kept everything',
          text: 'This month is reviewed.',
          action: 'Done',
          onAction: () => Navigator.pop(context))
      : EmptyNote(
          icon: Icons.delete_sweep_outlined,
          title: '${plural(doomed.length, 'item')} to delete',
          text: 'That is ${sizeText(doomed.fold(0, (n, m) => n + m.bytes))}. '
              '${!Phone.android ? 'They move to Recently Deleted, where you can bring them back for up to 30 days.' : Phone.sdk >= 30 ? 'They move to the trash, where you can bring them back for up to 30 days.' : 'They are deleted for good.'}',
          action: 'Delete ${doomed.length}',
          onAction: _busy ? null : _delete);
}
