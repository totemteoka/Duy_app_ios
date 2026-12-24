import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../engine/editor_controller.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../video/tracks.dart';
import '../video/video_engine.dart';
import '../widgets/effect_panel.dart';
import 'export_sheet.dart';
import 'paywall_screen.dart';

/// Bản miễn phí xuất được video tới 15 giây.
const freeVideoMs = 15000;
const minVideoMs = 1000;
const maxVideoMs = 5 * 60 * 1000;

const _fxIcons = {
  VideoFx.blur: Icons.blur_on,
  VideoFx.pixel: Icons.grid_on,
  VideoFx.solid: Icons.square_rounded,
  VideoFx.emoji: Icons.emoji_emotions_outlined,
};

/// Tìm từng người trong video, che và bám theo khi họ di chuyển.
class VideoScreen extends StatefulWidget {
  const VideoScreen({super.key, required this.path});
  final String path;
  @override
  State<VideoScreen> createState() => VideoScreenState();
}

class VideoScreenState extends State<VideoScreen> with SingleTickerProviderStateMixin {
  late final player = VideoPlayerController.file(File(widget.path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
  final _engine = VideoEngine.instance;
  VideoInfo? _info;
  final tracks = <CoverTrack>[];
  final _thumbs = <CoverTrack, ui.Image>{};
  CoverTrack? _selected;

  String? _label = 'Opening…';
  double? _progress;
  bool _error = false, _saved = true;

  var fx = VideoFx.blur;
  int level = 7;
  Color color = Colors.black;
  String emoji = '😎';
  bool mute = false;

  /// Đoạn được giữ lại (ms).
  int from = 0, to = 0;
  bool _trimming = false;

  List<CoverTrack>? _found; // chữ đã đọc, đọc một lần dùng cho cả biển số lẫn mọi chữ
  TrackKind? _reading; // đang che biển số, hay mọi chữ
  bool _cancelled = false;

  // Trình phát chỉ báo vị trí khoảng 10 lần mỗi giây; tự nội suy để khung bám mượt theo hình.
  late final Ticker _ticker = createTicker((_) => _now.value = _position());
  final _now = ValueNotifier(0);
  final _since = Stopwatch()..start();
  int _base = 0;

  int get _duration => _info?.durationMs ?? 0;

  int _position() => !player.value.isPlaying
      ? _base
      : math.min(_duration, _base + math.min(300, _since.elapsedMilliseconds));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_label != null) _engine.cancel();
    _ticker.dispose();
    player.dispose();
    for (final i in _thumbs.values) {
      i.dispose();
    }
    super.dispose();
  }

  void _onPlayer() {
    final p = player.value.position.inMilliseconds;
    if (p != _base) {
      _base = p;
      _since.reset();
    }
    if (player.value.isPlaying && p >= to && to < _duration) player.pause();
    if (player.value.isPlaying && !_ticker.isActive) _ticker.start();
    if (!player.value.isPlaying && _ticker.isActive) _ticker.stop();
    if (!player.value.isPlaying) _now.value = p;
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final info = await _engine.info(widget.path);
      if (info.durationMs > maxVideoMs) {
        if (!mounted) return;
        toast(context, 'Please choose a video of up to 5 minutes.');
        return Navigator.pop(context);
      }
      await player.initialize();
      if (!mounted) return;
      player.addListener(_onPlayer);
      setState(() {
        _info = info;
        to = info.durationMs;
      });
      await _scan();
    } catch (e) {
      debugPrint('Video open: $e');
      if (mounted) {
        setState(() {
          _error = true;
          _label = null;
        });
      }
    }
  }

  Future<void> _scan() async {
    _start('Looking for faces…');
    final found = await _engine.findFaces(widget.path, _duration, _onProgress);
    if (!mounted) return;
    // Người xuất hiện lâu nhất đứng trước.
    found.sort((a, b) => (b.end - b.start).compareTo(a.end - a.start));
    tracks.addAll(found);
    setState(() => _label = null);
    if (found.isEmpty) toast(context, 'No faces found. Use Add Area to cover something by hand.');
    for (final t in found.take(20)) {
      final img = await _engine.frame(widget.path, math.min(_duration - 1, (t.start + t.end) ~/ 2), maxSide: 720);
      if (!mounted) return img.dispose();
      setState(() => _thumbs[t] = img);
    }
  }

  /// Bật/tắt che biển số ([TrackKind.plate]) hoặc mọi chữ ([TrackKind.text], gồm cả biển số).
  Future<void> coverText(TrackKind kind) async {
    final pro = context.read<PremiumService>();
    if (!pro.isPremium) {
      await openPaywall(context, reason: 'Hide license plates and text in videos with PRO.');
      if (!mounted || !pro.isPremium) return;
    }
    if (_reading == kind) return _showText(null);
    await player.pause();
    if (!mounted) return;
    if (_found == null) {
      _start('Reading text…');
      _cancelled = false;
      try {
        final all = await _engine.findText(widget.path, _duration, _onProgress);
        if (!_cancelled) _found = all;
      } catch (e) {
        debugPrint('Video text: $e');
        if (mounted) toast(context, 'The text in this video could not be read. Please try again.');
      }
      if (!mounted) return;
      setState(() => _label = null);
      if (_found == null) return;
    }
    if (!_found!.any((t) => kind == TrackKind.text || t.kind == kind)) {
      return toast(context, kind == TrackKind.plate
          ? 'No license plates found. Use Add Area to cover one by hand.'
          : 'No text found. Use Add Area to cover something by hand.');
    }
    _showText(kind);
  }

  void _showText(TrackKind? kind) => _edit(() {
        _reading = kind;
        tracks.removeWhere((t) => t.kind != TrackKind.face);
        for (final t in _found ?? const <CoverTrack>[]) {
          if (kind == TrackKind.text || t.kind == kind) tracks.add(t..hidden = true);
        }
      });

  void _trim(RangeValues v) {
    _pause();
    final a = v.start.round(), b = v.end.round();
    if (b - a < math.min(minVideoMs, _duration)) return;
    player.seekTo(Duration(milliseconds: a != from ? a : b));
    _edit(() {
      from = a;
      to = b;
    });
  }

  void _start(String label) => setState(() {
        _label = label;
        _progress = 0;
      });

  void _onProgress(double v) {
    if (mounted) setState(() => _progress = v.clamp(0, 1));
  }

  void _edit(VoidCallback change) => setState(() {
        change();
        _saved = false;
      });

  void _pause() {
    if (player.value.isPlaying) player.pause();
  }

  void addArea() {
    _pause();
    final a = player.value.aspectRatio;
    final h = a > 1 ? 0.3 : 0.3 * a;
    final t = CoverTrack(
        manual: true, oval: false,
        keys: [(_now.value, Rect.fromCenter(center: const Offset(0.5, 0.5), width: h / a, height: h))]);
    _edit(() {
      tracks.insert(0, t);
      _selected = t;
    });
    toast(context, 'Drag it into place. If the object moves, play a little, pause and drag again.');
  }

  Future<void> save() async {
    if (!tracks.any((t) => t.hidden && t.visibleIn(from, to))) return toast(context, 'Nothing is covered yet.');
    final premium = context.read<PremiumService>();
    // Nới nửa giây, vì video quay 15 giây thường dài hơn một chút.
    if (to - from > freeVideoMs + 500 && !premium.isPremium) {
      await openPaywall(context, reason: 'Videos longer than 15 seconds are part of PRO. You can also trim this one to 15 seconds.');
      if (!mounted || !premium.isPremium) return;
    }
    await player.pause();
    _start('Saving your video…');
    String? out;
    try {
      out = await _engine.export(widget.path, tracks,
          fx: fx, level: level, color: color, emoji: emoji, mute: mute,
          durationMs: _duration, from: from, to: to, onProgress: _onProgress);
    } catch (e) {
      debugPrint('Video export: $e');
      if (mounted) toast(context, 'This video could not be saved. Please try again.');
    }
    if (!mounted) return;
    setState(() => _label = null);
    if (out != null && await deliverVideo(context, out, note: 'Watch it once before sharing, to be sure nothing was missed.')) _saved = true;
  }

  Future<void> _close() async {
    if (!_saved) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your edits to this video have not been saved.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep Editing')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Discard')),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    Navigator.pop(context);
  }

  // ---- Giao diện ----

  @override
  Widget build(BuildContext context) {
    final ready = _info != null && player.value.isInitialized;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _close),
          title: const Text('Blur Video'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(onPressed: ready && _label == null ? save : null, child: const Text('Save')),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                if (ready) Center(child: AspectRatio(aspectRatio: player.value.aspectRatio, child: _stage())),
                if (_error)
                  const Center(child: Text('This video could not be opened.', style: TextStyle(color: AppColors.muted))),
                if (_label != null) _busyOverlay(),
              ]),
            ),
            if (ready)
              Container(
                width: double.infinity,
                color: AppColors.panel,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: IgnorePointer(ignoring: _label != null, child: _panel())),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _busyOverlay() => ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: 240,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$_label ${_progress == null ? '' : '${(_progress! * 100).round()}%'}'),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(value: _progress),
                  if (_progress != null) ...[
                    const SizedBox(height: 10),
                    const Text('Keep the app open.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    TextButton(onPressed: () {
                      _cancelled = true;
                      _engine.cancel();
                    }, child: const Text('Cancel')),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _stage() => LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          return ClipRect(
            child: Stack(fit: StackFit.expand, children: [
              VideoPlayer(player),
              GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _selected != null ? setState(() => _selected = null) : _toggle()),
              ValueListenableBuilder(
                valueListenable: _now,
                builder: (context, now, _) => Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                  for (final t in tracks)
                    if (t.at(now) case final r?) _cover(t, r, size),
                  if (_selected case final s?)
                    if (s.at(now) case final r?) _handle(s, r, size),
                ]),
              ),
            ]),
          );
        },
      );

  static Rect _toView(Rect r, Size s) =>
      Rect.fromLTRB(r.left * s.width, r.top * s.height, r.right * s.width, r.bottom * s.height);

  Widget _cover(CoverTrack t, Rect rel, Size size) {
    final r = _toView(rel, size);
    final radius = math.max(1.0, r.shortestSide / 2) * VideoEngine.strength(level);
    // Chữ làm mờ vẫn có thể đoán ra, nên biển số và chữ luôn tô đặc, giống lúc xuất.
    final fx = t.kind != TrackKind.face ? VideoFx.solid : this.fx;
    Widget body = switch (fx) {
      _ when !t.hidden => DecoratedBox(
          decoration: BoxDecoration(
              border: Border.all(color: Colors.white54, width: 1.5),
              borderRadius: BorderRadius.circular(t.oval ? r.longestSide : 0))),
      // Cùng công thức với shader khi xuất (CensorEffect.kt, VideoChannel.swift).
      VideoFx.blur => BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: radius * 0.67, sigmaY: radius * 0.67), child: const SizedBox.expand()),
      VideoFx.pixel => BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: radius * 0.45, sigmaY: radius * 0.45),
          child: CustomPaint(size: Size.infinite, painter: _Grid(math.max(4, radius * 0.6)))),
      VideoFx.solid => ColoredBox(color: color),
      VideoFx.emoji => FittedBox(fit: BoxFit.fill, child: Text(emoji)),
    };
    if (t.hidden && fx != VideoFx.emoji) body = t.oval ? ClipOval(child: body) : ClipRect(child: body);
    return Positioned.fromRect(
      rect: fx == VideoFx.emoji && t.hidden
          ? Rect.fromCenter(center: r.center, width: r.longestSide * 1.08, height: r.longestSide * 1.08)
          : r,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => t.manual ? setState(() => _selected = t) : _edit(() => t.hidden = !t.hidden),
        onPanStart: t.manual ? (_) => _grab(t) : null,
        onPanUpdate: t.manual ? (d) => _move(t, size, move: d.delta) : null,
        child: body,
      ),
    );
  }

  void _grab(CoverTrack t) {
    _pause();
    setState(() => _selected = t);
  }

  void _move(CoverTrack t, Size view, {Offset move = Offset.zero, Offset grow = Offset.zero}) {
    final r = t.at(_now.value)!;
    final w = (r.width + grow.dx / view.width).clamp(0.03, 1.5), h = (r.height + grow.dy / view.height).clamp(0.03, 1.5);
    final x = (r.left + move.dx / view.width).clamp(-w / 2, 1 - w / 2);
    final y = (r.top + move.dy / view.height).clamp(-h / 2, 1 - h / 2);
    _edit(() => t.put(_now.value, Rect.fromLTWH(x, y, w, h)));
  }

  Widget _handle(CoverTrack t, Rect rel, Size size) {
    final r = _toView(rel, size);
    return Positioned.fromRect(
      rect: r.inflate(18),
      child: Stack(children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
                margin: const EdgeInsets.all(18),
                decoration: BoxDecoration(border: Border.all(color: AppColors.accent, width: 2))),
          ),
        ),
        Align(
          alignment: Alignment.topLeft,
          child: GestureDetector(
            onTap: () => _edit(() {
              tracks.remove(t);
              _selected = null;
            }),
            child: const _Knob(Icons.close),
          ),
        ),
        Align(
          alignment: Alignment.bottomRight,
          child: GestureDetector(
            onPanStart: (_) => _grab(t),
            onPanUpdate: (d) => _move(t, size, grow: d.delta),
            child: const _Knob(Icons.open_in_full),
          ),
        ),
      ]),
    );
  }

  Future<void> _toggle() async {
    if (player.value.isPlaying) {
      player.pause();
    } else {
      if (_now.value >= to - 150 || _now.value < from) {
        // Chờ tua xong, nếu không vị trí cũ ở cuối đoạn sẽ làm video dừng ngay.
        await player.seekTo(Duration(milliseconds: from));
        if (!mounted) return;
      }
      player.play();
    }
  }

  Widget _panel() {
    final pro = context.watch<PremiumService>().isPremium;
    final faces = tracks.where((t) => !t.manual && t.kind == TrackKind.face).toList();
    final allHidden = faces.every((t) => t.hidden);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          IconButton(
              tooltip: player.value.isPlaying ? 'Pause' : 'Play',
              iconSize: 30,
              icon: Icon(player.value.isPlaying ? Icons.pause : Icons.play_arrow),
              onPressed: _toggle),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: _now,
              builder: (_, now, _) => Slider(
                value: now.clamp(0, _duration).toDouble(),
                max: math.max(1, _duration).toDouble(),
                onChangeStart: (_) => _pause(),
                onChanged: (v) => player.seekTo(Duration(milliseconds: v.round())),
              ),
            ),
          ),
          Text(_time(to - from), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          IconButton(
              tooltip: mute ? 'Sound will be removed' : 'Remove sound',
              icon: Icon(mute ? Icons.volume_off : Icons.volume_up, color: mute ? AppColors.accent : Colors.white70),
              onPressed: () {
                _edit(() => mute = !mute);
                player.setVolume(mute ? 0 : 1);
              }),
        ]),
        if (_trimming)
          Row(children: [
            const SizedBox(width: 14),
            const Icon(Icons.content_cut, size: 20, color: AppColors.accent),
            Expanded(
              child: RangeSlider(
                values: RangeValues(from.toDouble(), to.toDouble()),
                max: math.max(1, _duration).toDouble(),
                semanticFormatterCallback: (v) => _time(v.round()),
                onChanged: _trim,
              ),
            ),
            Text('${_time(from)} – ${_time(to)}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(width: 14),
          ]),
        SizedBox(
          height: 78,
          child: ScrollRow([
            _action(Icons.add_box_outlined, 'Add Area', addArea),
            _action(Icons.content_cut, 'Trim', () => setState(() => _trimming = !_trimming), selected: _trimming),
            _action(Icons.directions_car_outlined, 'Plates', () => coverText(TrackKind.plate),
                selected: _reading == TrackKind.plate, locked: !pro),
            _action(Icons.text_fields, 'All text', () => coverText(TrackKind.text),
                selected: _reading == TrackKind.text, locked: !pro),
            if (faces.length > 1)
              _action(allHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  allHidden ? 'Show All' : 'Hide All', () => _edit(() {
                        for (final t in faces) {
                          t.hidden = !allHidden;
                        }
                      })),
            for (final t in faces.take(20)) _person(t),
          ]),
        ),
        if (faces.isNotEmpty || _reading != null)
          Text(_reading == null ? 'Tap a person to show or hide them.' : 'Text is always covered with solid color, so it cannot be read back.', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 8),
        ScrollRow([
          for (final k in VideoFx.values)
            PickTile(
                icon: _fxIcons[k]!, label: k.label, selected: fx == k, locked: k.isPro && !pro,
                onTap: () => k.isPro && !pro
                    ? openPaywall(context, reason: 'Cover faces in videos with emoji in PRO.')
                    : _edit(() => fx = k)),
        ]),
        const SizedBox(height: 4),
        SizedBox(
          height: 48,
          child: switch (fx) {
            VideoFx.solid => ColorRow(value: color, onChanged: (c) => _edit(() => color = c)),
            VideoFx.emoji => ScrollRow([
                for (final e in EditorController.faceEmojis)
                  InkWell(
                      onTap: () => _edit(() => emoji = e),
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Opacity(opacity: e == emoji ? 1 : 0.5, child: Text(e, style: const TextStyle(fontSize: 30))))),
              ]),
            _ => LabeledSlider(
                label: 'Strength', value: level.toDouble(), min: 1, max: 10, divisions: 9,
                onChanged: (v) => _edit(() => level = v.round())),
          },
        ),
      ]),
    );
  }

  static String _time(int ms) => '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';

  Widget _action(IconData icon, String label, VoidCallback onTap, {bool selected = false, bool locked = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: PickTile(icon: icon, label: label, onTap: onTap, selected: selected, locked: locked),
      );

  Widget _person(CoverTrack t) => Semantics(
        button: true,
        label: t.hidden ? 'Person, hidden' : 'Person, visible',
        child: GestureDetector(
          onTap: () {
            _pause();
            player.seekTo(Duration(milliseconds: math.min(_duration, (t.start + t.end) ~/ 2)));
            _edit(() => t.hidden = !t.hidden);
          },
          child: Container(
            width: 60,
            height: 60,
            margin: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
                color: AppColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: t.hidden ? AppColors.accent : Colors.white24, width: 2.5)),
            child: ClipOval(
              child: Stack(fit: StackFit.expand, children: [
                if (_thumbs[t] case final i?)
                  CustomPaint(painter: _Face(i, t.at((t.start + t.end) ~/ 2)!))
                else
                  const Icon(Icons.face),
                if (t.hidden) const ColoredBox(color: Colors.black38, child: Icon(Icons.visibility_off, size: 20)),
              ]),
            ),
          ),
        ),
      );
}

class _Knob extends StatelessWidget {
  const _Knob(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        color: Colors.transparent,
        child: CircleAvatar(
            radius: 13, backgroundColor: Colors.white, child: Icon(icon, size: 16, color: const Color(0xFF7A1F47))),
      );
}

class _Grid extends CustomPainter {
  _Grid(this.cell);
  final double cell;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.black26
      ..strokeWidth = 1;
    for (var x = cell; x < size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = cell; y < size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => old.cell != cell;
}

class _Face extends CustomPainter {
  _Face(this.image, this.rel);
  final ui.Image image;
  final Rect rel;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(rel.left * image.width, rel.top * image.height, rel.width * image.width, rel.height * image.height);
    canvas.drawImageRect(image, Rect.fromCenter(center: r.center, width: r.longestSide, height: r.longestSide),
        Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_Face old) => old.image != image;
}
