import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../engine/editor_controller.dart';
import '../engine/photo.dart';
import '../engine/renderer.dart';
import '../models/edit_state.dart';
import '../services/vision.dart';
import '../theme.dart';
import '../widgets/effect_panel.dart';
import 'editor_screen.dart';
import 'export_sheet.dart';

const maxBatch = 30;

class _Job {
  _Job(this.path);
  final String path;
  EditState state = const EditState();
  ui.Image? thumb;
  bool failed = false;
}

/// Che nhiều ảnh một lượt. Chỉ mở một ảnh cỡ đầy đủ tại một thời điểm để không tràn bộ nhớ.
class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key, required this.paths});
  final List<String> paths;
  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  late final _jobs = [for (final p in widget.paths) _Job(p)];
  final _targets = {Target.faces};
  EffectSpec _fx = const EffectSpec(EffectKind.blur, level: 7);
  String? _progress;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _each('Loading', (job, photo) async {});
  }

  @override
  void dispose() {
    for (final j in _jobs) {
      j.thumb?.dispose();
    }
    super.dispose();
  }

  /// Chạy [work] lần lượt cho từng ảnh rồi vẽ lại ảnh nhỏ. Thoát màn hình thì dừng.
  Future<void> _each(String label, Future<void> Function(_Job, Photo) work) async {
    for (final (i, job) in _jobs.indexed) {
      if (!mounted) return;
      setState(() => _progress = '$label ${i + 1} of ${_jobs.length}…');
      Photo? photo;
      try {
        photo = await Photo.open(job.path);
        await work(job, photo);
        final t = await renderDocument(photo, job.state, maxSide: 480);
        if (!mounted) return t.dispose();
        job.thumb?.dispose();
        job.thumb = t;
        job.failed = false;
      } on VisionUnsupported {
        if (mounted) {
          toast(context, 'This feature is not available on this device.');
          setState(() => _progress = null);
        }
        return;
      } catch (e) {
        debugPrint('Batch ${job.path}: $e');
        job.failed = true;
      } finally {
        photo?.dispose();
      }
    }
    if (mounted) setState(() => _progress = null);
  }

  Future<void> _process() async {
    var finished = false;
    await _each('Checking', (job, photo) async {
      final found = await Vision.instance.detect(photo, _targets);
      job.state = const EditState();
      job.state = job.state.withItems(EditorController.newShapes(found, job.state, photo.size, _fx));
      finished = true;
    });
    if (mounted && finished) setState(() => _done = true);
  }

  Future<void> _edit(_Job job) async {
    final Photo photo;
    try {
      photo = await Photo.open(job.path);
    } catch (_) {
      if (mounted) toast(context, 'This photo could not be opened.');
      return;
    }
    if (!mounted) return photo.dispose();
    final s = await Navigator.push<EditState>(context,
        MaterialPageRoute(builder: (_) => EditorScreen(photo: photo, initial: job.state, returnState: true)));
    if (s == null || !mounted) return;
    setState(() => _progress = 'Updating…');
    try {
      final p = await Photo.open(job.path);
      if (s.focus?.kind == FocusKind.subject) p.backgroundMask = await Vision.instance.backgroundMask(p);
      final t = await renderDocument(p, s, maxSide: 480);
      p.dispose();
      job.thumb?.dispose();
      job.thumb = t;
      job.state = s;
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _export(BuildContext anchor, {required bool share}) async {
    final paths = <String>[];
    await _each('Saving', (job, photo) async {
      if (job.state.focus?.kind == FocusKind.subject) {
        photo.backgroundMask = await Vision.instance.backgroundMask(photo);
      }
      paths.add(await exportPhoto(photo, job.state));
    });
    if (!mounted || paths.isEmpty) return;
    if (share) {
      if (anchor.mounted) await sharePhotos(anchor, paths);
      return;
    }
    final error = await saveToPhotos(paths);
    if (!mounted) return;
    final missed = _jobs.length - paths.length;
    toast(context, error ?? (missed == 0 ? '${paths.length} photos saved.' : '${paths.length} photos saved, $missed failed.'));
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null;
    return Scaffold(
      appBar: AppBar(title: Text('${_jobs.length} ${_jobs.length == 1 ? 'photo' : 'photos'}')),
      body: SafeArea(
        child: Column(children: [
          if (busy) const LinearProgressIndicator(minHeight: 3),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220, mainAxisSpacing: 8, crossAxisSpacing: 8),
              itemCount: _jobs.length,
              itemBuilder: (_, i) => _tile(_jobs[i], busy),
            ),
          ),
          Container(
            width: double.infinity,
            color: AppColors.panel,
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: _controls(busy)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tile(_Job job, bool busy) {
    final n = job.state.items.length;
    return GestureDetector(
      onTap: busy ? null : () => _edit(job),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(
            color: AppColors.card,
            child: job.failed
                ? const Icon(Icons.broken_image_outlined, color: AppColors.muted)
                : job.thumb == null
                    ? null
                    : RawImage(image: job.thumb, fit: BoxFit.cover),
          ),
          if (_done && !job.failed)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: n == 0 ? const Color(0xE6B3261E) : Colors.black87, borderRadius: BorderRadius.circular(8)),
                child: Text(n == 0 ? 'Nothing covered' : '$n covered',
                    style: const TextStyle(fontSize: 11, color: Colors.white)),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _controls(bool busy) {
    if (busy) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(_progress!, textAlign: TextAlign.center));
    }
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w);
    if (_done) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        pad(const Text('Check every photo before sharing. Tap one to fix it.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted))),
        const SizedBox(height: 10),
        pad(Row(children: [
          IconButton(
              tooltip: 'Change settings',
              icon: const Icon(Icons.tune),
              onPressed: () => setState(() => _done = false)),
          Expanded(
            child: Builder(
                builder: (a) =>
                    OutlinedButton(onPressed: () => _export(a, share: true), child: const Text('Share All'))),
          ),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: () => _export(context, share: false), child: const Text('Save All'))),
        ])),
      ]);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ScrollRow([
        for (final t in Target.values)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilterChip(
              label: Text(t.label),
              selected: _targets.contains(t),
              onSelected: (v) => setState(() {
                v ? _targets.add(t) : _targets.remove(t);
                // "All text" đã gồm cả số và email.
                if (v && t == Target.text) _targets.remove(Target.numbers);
                if (v && t == Target.numbers) _targets.remove(Target.text);
              }),
            ),
          ),
      ]),
      const SizedBox(height: 10),
      EffectPanel(value: _fx, onChanged: (v, _) => setState(() => _fx = v)),
      const SizedBox(height: 8),
      pad(SizedBox(
        width: double.infinity,
        height: 50,
        child: FilledButton(
            onPressed: _targets.isEmpty ? null : _process,
            child: const Text('Find & Hide', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
      )),
    ]);
  }
}
