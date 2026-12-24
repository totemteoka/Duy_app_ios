import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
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

class VideosTab extends StatelessWidget {
  const VideosTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CleanerStore>();
    final list = s.videos;
    if (!s.access.ok) return const AccessNote();
    if (list.isEmpty) {
      return EmptyNote(
          icon: Icons.videocam_outlined,
          title: s.scanning ? 'Looking for videos' : 'No large videos',
          text: s.scanning ? 'This takes a moment the first time.' : 'Videos over 10 MB will show up here, ready to shrink.');
    }
    return CustomScrollView(slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        sliver: SliverToBoxAdapter(
          child: Text(
              '${plural(list.length, 'video')} · ${sizeText(list.fold(0, (n, m) => n + m.bytes))}\n'
              'Pick one to make it smaller. You choose whether to keep the original.',
              style: const TextStyle(color: AppColors.muted, height: 1.45)),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        sliver: SliverGrid.builder(
          gridDelegate: mediaGrid,
          itemCount: list.length,
          itemBuilder: (_, i) => MediaTile(media: list[i], onOpen: () => push(context, CompressScreen(video: list[i]))),
        ),
      ),
    ]);
  }
}

class CompressScreen extends StatefulWidget {
  const CompressScreen({super.key, required this.video, this.folder});
  final Media video;

  /// Nơi đặt file tạm; mặc định là thư mục tạm của app.
  final Directory? folder;

  @override
  State<CompressScreen> createState() => _CompressScreenState();
}

class _CompressScreenState extends State<CompressScreen> {
  static const _levels = [
    ('high', 'High quality', 'Up to 1080p, looks the same on a phone'),
    ('medium', 'Balanced', 'Up to 720p, good for sharing'),
    ('small', 'Smallest', 'Up to 540p, for videos you rarely watch'),
  ];

  late final Device _device = context.read<Device>();
  final Map<String, int> _guess = {};
  String _level = 'medium';
  double? _progress;
  bool _saving = false;
  String? _path;
  int _size = 0;

  Media get v => widget.video;

  @override
  void initState() {
    super.initState();
    _estimate();
  }

  Future<void> _estimate() async {
    for (final l in _levels) {
      try {
        final n = await _device.estimate(v.id, l.$1);
        if (!mounted) return;
        if (n > 0) setState(() => _guess[l.$1] = n);
      } catch (e) {
        debugPrint('Estimate: $e');
      }
    }
  }

  void _clear() {
    final p = _path;
    _path = null;
    if (p != null) File(p).delete().ignore();
  }

  @override
  void dispose() {
    if (_progress != null) _device.cancelCompress();
    _clear();
    super.dispose();
  }

  Future<void> _start() async {
    if (await allowance(context, FreeUse.video, 1, 'video') == 0 || !mounted) return;
    setState(() => _progress = 0);
    int? size;
    String? path, error;
    try {
      final dir = widget.folder ?? await getTemporaryDirectory();
      path = '${dir.path}/small_${DateTime.now().millisecondsSinceEpoch}.mp4';
      size = await _device.compress(v.id, _level, path, (p) {
        if (mounted && _progress != null) setState(() => _progress = p);
      });
    } catch (e) {
      error = errorText(e);
    }
    if (!mounted) {
      if (size != null) File(path!).delete().ignore();
      return;
    }
    setState(() => _progress = null);
    if (error != null) return toast(context, error);
    if (size == null) return;
    if (size >= v.bytes * .95) {
      File(path!).delete().ignore();
      return toast(context, 'This video is already well compressed. Try a smaller size.');
    }
    setState(() {
      _path = path;
      _size = size!;
    });
  }

  Future<void> _save({required bool replace}) async {
    final store = context.read<CleanerStore>(), history = context.read<HistoryStore>();
    setState(() => _saving = true);
    try {
      await _device.saveVideo(_path!, v.id);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, errorText(e));
      }
      return;
    }
    // Bản nén đã nằm trong Photos rồi mới động tới bản gốc.
    var gone = false;
    if (replace) {
      try {
        gone = await store.delete([v], log: null);
      } catch (e) {
        debugPrint('Original: $e');
      }
    }
    if (gone) await history.add(CleanKind.video, 1, v.bytes - _size);
    if (!mounted) return;
    await spend(context, FreeUse.video, 1);
    if (!mounted) return;
    _clear();
    toast(context, gone
        ? 'Saved ${sizeText(v.bytes - _size)}.${Phone.afterDelete}'
        : 'The smaller copy is in ${Phone.photos}. The original was kept.');
    Navigator.pop(context);
    store.scan();
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null;
    return PopScope(
      canPop: !busy && !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Compress video')),
        body: SafeArea(
          child: Narrow(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              SizedBox(
                height: 230,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: ColoredBox(
                    color: Colors.black,
                    child: BigPicture(
                        image: DeviceImage.photo(_device, v.id, 1200),
                        label: mediaLabel(v),
                        onPlay: busy ? null : () => playVideo(context, id: v.id)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text('${dateText(v.created)} · ${v.width} × ${v.height} · ${lengthText(v.durationMs)} · ${sizeText(v.bytes)}',
                  textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              if (_path != null) ..._result() else if (busy) ..._working() else ..._choices(),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _choices() => [
        for (final l in _levels)
          Panel(
            padding: EdgeInsets.zero,
            onTap: () => setState(() => _level = l.$1),
            child: MergeSemantics(
              child: ListTile(
                selected: _level == l.$1,
                leading: Icon(_level == l.$1 ? Icons.radio_button_checked : Icons.radio_button_off),
                title: Text(l.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(l.$3),
                trailing: _guess[l.$1] == null
                    ? null
                    : Text(_guess[l.$1]! < v.bytes ? 'about ${sizeText(_guess[l.$1]!)}' : 'no gain',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(icon: const Icon(Icons.compress), label: const Text('Compress'), onPressed: _start),
      ];

  List<Widget> _working() => [
        Panel(
          child: Column(children: [
            Text('${(_progress! * 100).round()}%',
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: _progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
            const SizedBox(height: 12),
            const Text('Keep TidySafe open until it is done.', style: TextStyle(color: AppColors.muted)),
          ]),
        ),
        OutlinedButton(onPressed: _device.cancelCompress, child: const Text('Stop')),
      ];

  List<Widget> _result() => [
        Panel(
          child: Column(children: [
            Text('${((1 - _size / v.bytes) * 100).round()}% smaller',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF0E8F83))),
            const SizedBox(height: 6),
            Text('${sizeText(v.bytes)}  →  ${sizeText(_size)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.ink)),
            TextButton.icon(
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Watch the smaller version'),
                onPressed: () => playVideo(context, path: _path)),
          ]),
        ),
        FilledButton(
            onPressed: _saving ? null : () => _save(replace: true), child: const Text('Save and delete original')),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: _saving ? null : () => _save(replace: false), child: const Text('Save and keep both')),
        TextButton(onPressed: _saving ? null : () => setState(_clear), child: const Text('Discard')),
      ];
}
