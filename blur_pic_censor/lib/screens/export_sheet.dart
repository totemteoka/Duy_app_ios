import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../engine/photo.dart';
import '../models/edit_state.dart';
import '../theme.dart';

/// Lưu file vào thư viện ảnh. Trả về null nếu xong, hoặc câu báo lỗi.
Future<String?> saveToPhotos(List<String> paths) async {
  try {
    if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
      return 'Allow access to Photos in Settings to save your picture.';
    }
    for (final p in paths) {
      await Gal.putImage(p);
    }
    return null;
  } on GalException catch (e) {
    return e.type.message;
  }
}

Future<void> sharePhotos(BuildContext context, List<String> paths) async {
  // iPad cần biết vị trí để neo bảng chia sẻ.
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
      files: [for (final p in paths) XFile(p)],
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size));
}

/// Lưu hoặc chia sẻ video vừa làm xong. Trả về true nếu đã lưu hoặc chia sẻ.
Future<bool> deliverVideo(BuildContext context, String path, {required String note}) async {
  Future<String?> keep() async {
    try {
      if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
        return 'Allow access to Photos in Settings to save your video.';
      }
      await Gal.putVideo(path);
      return null;
    } on GalException catch (e) {
      return e.type.message;
    }
  }

  return await showModalBottomSheet<bool>(
        context: context,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Your video is ready', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(note, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                    onPressed: () async {
                      final error = await keep();
                      if (!c.mounted || !context.mounted) return;
                      toast(context, error ?? 'Video saved to Photos.');
                      Navigator.pop(c, error == null);
                    },
                    icon: const Icon(Icons.download),
                    label: const Text('Save to Photos')),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: Builder(
                    builder: (a) => OutlinedButton.icon(
                        onPressed: () async {
                          await sharePhotos(a, [path]);
                          if (c.mounted) Navigator.pop(c, true);
                        },
                        icon: const Icon(Icons.ios_share),
                        label: const Text('Share'))),
              ),
            ]),
          ),
        ),
      ) ??
      false;
}

/// Trả về true nếu ảnh đã được lưu hoặc chia sẻ.
Future<bool> showExportSheet(BuildContext context, Photo photo, EditState state, {bool transparent = false}) async =>
    await showModalBottomSheet<bool>(
        context: context, isScrollControlled: true, builder: (_) => ExportSheet(photo: photo, state: state, transparent: transparent)) ??
    false;

class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key, required this.photo, required this.state, this.transparent = false});

  /// Nền trong suốt chỉ giữ được trong PNG.
  final bool transparent;
  final Photo photo;
  final EditState state;
  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  double _max = double.infinity;
  late ExportFormat _format = widget.transparent ? ExportFormat.png : ExportFormat.jpeg;
  bool _busy = false;

  late final Size _full = widget.state.content(widget.photo.size).size;

  Size _size(double max) => _full.longestSide <= max ? _full : _full * (max / _full.longestSide);

  Future<void> _run(BuildContext anchor, {required bool share}) async {
    setState(() => _busy = true);
    try {
      final path = await exportPhoto(widget.photo, widget.state, maxSide: _max, format: _format);
      if (share) {
        if (anchor.mounted) await sharePhotos(anchor, [path]);
        if (mounted) Navigator.pop(context, true);
        return;
      }
      final error = await saveToPhotos([path]);
      if (!mounted) return;
      toast(context, error ?? 'Saved to Photos.');
      Navigator.pop(context, error == null);
    } catch (e) {
      debugPrint('Export error: $e');
      if (!mounted) return;
      toast(context, 'Could not save the photo. Try a smaller size.');
      Navigator.pop(context, false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            const Text('Save photo', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final (label, max) in const [
                ('Full', double.infinity), ('Large', 2048.0), ('Medium', 1280.0), ('Small', 800.0),
              ])
                if (max == double.infinity || max < _full.longestSide)
                  ChoiceChip(
                    label: Text('$label  ${_size(max).width.round()}×${_size(max).height.round()}'),
                    selected: _max == max,
                    onSelected: _busy ? null : (_) => setState(() => _max = max),
                  ),
            ]),
            const SizedBox(height: 10),
            SegmentedButton<ExportFormat>(
              segments: [
                if (!widget.transparent) const ButtonSegment(value: ExportFormat.jpeg, label: Text('JPEG (smaller)')),
                const ButtonSegment(value: ExportFormat.png, label: Text('PNG (best quality)')),
              ],
              selected: {_format},
              showSelectedIcon: false,
              onSelectionChanged: _busy ? null : (v) => setState(() => _format = v.first),
            ),
            const SizedBox(height: 14),
            const Row(children: [
              Icon(Icons.verified_user_outlined, size: 20, color: AppColors.accent),
              SizedBox(width: 10),
              Expanded(
                child: Text('Location, date and camera details are removed from the saved copy. Your original stays untouched.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted)),
              ),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _run(context, share: false),
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download),
                label: const Text('Save to Photos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 50,
              child: Builder(
                builder: (anchor) => OutlinedButton.icon(
                    onPressed: _busy ? null : () => _run(anchor, share: true),
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Share or Email')),
              ),
            ),
          ]),
        ),
      );
}
