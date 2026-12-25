import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import 'movie_screen.dart';
import 'painting.dart';
import 'reel_store.dart';
import 'style.dart';

/// Cuộn băng: xem lại, lưu, gửi, xóa, vẽ thành tranh và dựng phim.
class ReelScreen extends StatelessWidget {
  const ReelScreen({super.key, required this.reel});
  final ReelStore reel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: reel,
        builder: (context, _) {
          final all = reel.shots;
          void view(Shot s) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShotScreen(shot: s, reel: reel)));
          return Scaffold(
            body: SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Row(children: [
                    PaperTag(label: 'Back', onTap: () => Navigator.pop(context), child: const Icon(Icons.arrow_back)),
                    const SizedBox(width: 10),
                    const Expanded(
                        child: Text('My reel',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Tint.line))),
                    if (all.any((s) => !s.isMovie))
                      PaperTag(
                          color: Tint.sun,
                          onTap: () async {
                            final made = await Navigator.push(context, MaterialPageRoute<Shot>(builder: (_) => MovieScreen(reel: reel)));
                            if (made != null && context.mounted) view(made);
                          },
                          child: const Text('Make a movie')),
                  ]),
                ),
                Expanded(
                  child: all.isEmpty
                      ? const Center(
                          child: Text('The reel is empty.\nPress the red button to fill it.',
                              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: Tint.line)))
                      : GridView.extent(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          maxCrossAxisExtent: 220, mainAxisSpacing: 14, crossAxisSpacing: 14, childAspectRatio: 1.16,
                          children: [
                            for (final (i, s) in all.indexed)
                              ShotCard(key: ValueKey(s.file.path), shot: s, tilt: const [-.018, .012, -.006, .02][i % 4], onTap: () => view(s)),
                          ],
                        ),
                ),
              ]),
            ),
          );
        },
      );
}

/// Tấm ảnh rửa của một cảnh. [number] lớn hơn 0 là thứ tự đã chọn.
class ShotCard extends StatelessWidget {
  const ShotCard({super.key, required this.shot, required this.tilt, this.number = 0, required this.onTap});
  final Shot shot;
  final double tilt;
  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: shot.isMovie ? 'Movie' : shot.isVideo ? 'Clip' : 'Photo',
        child: GestureDetector(
          onTap: onTap,
          child: Transform.rotate(
            angle: tilt,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
              decoration: BoxDecoration(
                  color: number > 0 ? Tint.sun : Colors.white,
                  border: Border.all(color: Tint.line, width: 2.5),
                  boxShadow: const [BoxShadow(color: Color(0x552B1D26), offset: Offset(3, 4))]),
              child: Column(children: [
                Expanded(
                  child: Stack(fit: StackFit.expand, children: [
                    FutureBuilder<Uint8List?>(
                        future: shot.thumb(),
                        builder: (_, s) => s.data == null
                            ? const ColoredBox(color: Tint.shade)
                            : Image.memory(s.data!, fit: BoxFit.cover, cacheWidth: 480, gaplessPlayback: true)),
                    if (number > 0)
                      Align(
                          alignment: Alignment.topLeft,
                          child: CircleAvatar(
                              radius: 15, backgroundColor: Tint.red,
                              child: Text('$number', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)))),
                  ]),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  Icon(shot.isMovie ? Icons.movie_creation_outlined : shot.isVideo ? Icons.videocam_outlined : Icons.photo_outlined, size: 16, color: Tint.line),
                  const SizedBox(width: 5),
                  Text('${shot.at.day}/${shot.at.month}  ${shot.at.hour}:${'${shot.at.minute}'.padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Tint.line)),
                ]),
              ]),
            ),
          ),
        ),
      );
}

/// Xem một ảnh hoặc một đoạn phim.
class ShotScreen extends StatefulWidget {
  const ShotScreen({super.key, required this.shot, required this.reel});
  final Shot shot;
  final ReelStore reel;

  @override
  State<ShotScreen> createState() => _ShotScreenState();
}

class _ShotScreenState extends State<ShotScreen> {
  VideoPlayerController? _player;
  bool _busy = false;
  Shot get _shot => widget.shot;

  @override
  void initState() {
    super.initState();
    if (_shot.isVideo) {
      final p = _player = VideoPlayerController.file(_shot.file);
      p.initialize().then((_) {
        if (!mounted) return;
        p
          ..setLooping(true)
          ..play();
        setState(() {});
      }).catchError((Object e) => debugPrint('Play: $e'));
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _try(Future<String?> Function() job) async {
    setState(() => _busy = true);
    String? say;
    try {
      say = await job();
    } on GalException catch (e) {
      say = e.type == GalExceptionType.permissionDenied ? 'Allow saving to your library in Settings first.' : 'This could not be saved.';
    } catch (e) {
      debugPrint('Shot: $e');
      say = 'That did not work. Please try again.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (say != null) toast(context, say);
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Delete this shot?'),
              content: const Text('It is erased from your reel for good. Copies you saved to your library stay.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
              ],
            ));
    if (yes != true || !mounted) return;
    final nav = Navigator.of(context);
    await _try(() async {
      await widget.reel.remove([_shot]);
      nav.pop();
      return null;
    });
  }

  Future<void> _paint() async {
    setState(() => _busy = true);
    final made = await paintIt(context, widget.reel, _shot.file.path);
    if (!mounted) return;
    setState(() => _busy = false);
    if (made != null) {
      await Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => ShotScreen(shot: made, reel: widget.reel)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _player, tall = MediaQuery.orientationOf(context) == Orientation.portrait;
    final buttons = [
      PaperTag(onTap: () => Navigator.pop(context), child: const Text('Back')),
      PaperTag(
          color: Tint.sun,
          onTap: _busy
              ? null
              : () => _try(() async {
                    _shot.isVideo ? await Gal.putVideo(_shot.file.path) : await Gal.putImage(_shot.file.path);
                    return 'Saved to your library.';
                  }),
          child: const Text('Save')),
      Builder(
          builder: (button) => PaperTag(
              onTap: _busy
                  ? null
                  : () => _try(() async {
                        final box = button.findRenderObject()! as RenderBox;
                        await SharePlus.instance.share(ShareParams(
                            files: [XFile(_shot.file.path)], sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size));
                        return null;
                      }),
              child: const Text('Share'))),
      if (!_shot.isVideo) ...[
        PaperTag(onTap: _busy ? null : _paint, child: const Text('Paint it')),
        ],
      PaperTag(onTap: _busy ? null : _delete, child: const Text('Delete')),
    ];
    return Scaffold(
      backgroundColor: Tint.line,
      body: SafeArea(
        child: Flex(direction: tall ? Axis.vertical : Axis.horizontal, children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: p == null
                  ? Stack(fit: StackFit.expand, children: [
                      Center(child: InteractiveViewer(child: Image.file(_shot.file))),
                      if (_busy) const Center(child: CircularProgressIndicator(color: Tint.sun)),
                    ])
                  : !p.value.isInitialized
                      ? const Center(child: CircularProgressIndicator(color: Tint.sun))
                      : GestureDetector(
                          onTap: () => p.value.isPlaying ? p.pause() : p.play(),
                          child: Center(child: AspectRatio(aspectRatio: p.value.aspectRatio, child: VideoPlayer(p)))),
            ),
          ),
          if (tall)
            Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 10), child: Wrap(alignment: WrapAlignment.center, children: buttons))
          else
            SizedBox(
                width: 130,
                child: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, spacing: 10, children: buttons)))),
        ]),
      ),
    );
  }
}
