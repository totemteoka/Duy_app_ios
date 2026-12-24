import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/device.dart';
import '../theme.dart';
import '../widgets/thumb.dart';

/// Xem lớn, lướt ngang qua cả nhóm. [selected] có thì cho chọn ngay trong lúc xem.
class ViewerScreen extends StatefulWidget {
  const ViewerScreen({super.key, required this.items, required this.start, this.selected, this.onToggle});
  final List<Media> items;
  final int start;
  final bool Function(Media)? selected;
  final void Function(Media)? onToggle;

  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  late int _at = widget.start;
  late final _pages = PageController(initialPage: widget.start);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = context.read<Device>();
    final m = widget.items[_at];
    final on = widget.selected?.call(m);
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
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
                itemBuilder: (_, i) => BigPicture(
                  image: DeviceImage.photo(d, widget.items[i].id, 1600),
                  label: mediaLabel(widget.items[i]),
                  onPlay: widget.items[i].isVideo ? () => playVideo(context, id: widget.items[i].id) : null,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(children: [
                Expanded(
                  child: Text('${dateText(m.created)}\n${m.width} × ${m.height} · ${sizeText(m.bytes)}',
                      style: const TextStyle(color: Colors.white, height: 1.4)),
                ),
                if (on != null)
                  FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: on ? AppColors.danger : Colors.white24, foregroundColor: Colors.white),
                      icon: Icon(on ? Icons.delete : Icons.delete_outline),
                      label: Text(on ? 'Will delete' : 'Keep'),
                      onPressed: () {
                        widget.onToggle!(m);
                        setState(() {});
                      }),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class BigPicture extends StatelessWidget {
  const BigPicture({super.key, required this.image, this.label, this.onPlay});
  final ImageProvider image;
  final String? label;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        InteractiveViewer(maxScale: 5, child: Picture(image, fit: BoxFit.contain, label: label)),
        if (onPlay != null)
          IconButton.filled(
              tooltip: 'Play',
              iconSize: 44,
              style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
              icon: const Icon(Icons.play_arrow_rounded),
              onPressed: onPlay),
      ]);
}

Future<void> playVideo(BuildContext context, {String? id, String? path}) async {
  try {
    await context.read<Device>().play(id: id, path: path);
  } catch (e) {
    if (context.mounted) toast(context, errorText(e));
  }
}
