import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../beauty/beauty_engine.dart';
import '../beauty/beauty_state.dart';
import '../beauty/face_mesh.dart';
import '../engine/photo.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../video/clip_beauty.dart';
import '../video/video_engine.dart';
import '../widgets/beauty_panel.dart';
import '../widgets/tiles.dart';
import 'export_sheet.dart';
import 'paywall_screen.dart';
import 'video_screen.dart' show freeVideoMs, minVideoMs, maxVideoMs;

/// Mỗi khung hình đều phải làm đẹp, nên chỉ nhận đoạn tới một phút.
const maxClipMs = 60 * 1000;

/// Cạnh ngắn của video khi lưu nhanh và khi lưu nét nhất.
const fastSide = 720.0, fullSide = 1080.0;

/// "About 2 min left" khi đã làm được [p] phần việc trong [spent]; rỗng khi còn quá sớm để đoán.
String timeLeft(double p, Duration spent) {
  if (p < .04 || spent.inSeconds < 3) return '';
  final s = spent.inMilliseconds * (1 - p) / p / 1000;
  return s < 50 ? 'About ${math.max(5, (s / 5).ceil() * 5)} sec left' : 'About ${math.max(1, (s / 60).round())} min left';
}

/// Làm đẹp người trong video: phong cách và bộ lọc bám theo mặt suốt đoạn phim.
class ClipScreen extends StatefulWidget {
  const ClipScreen({super.key, required this.path, this.look, this.edit, this.grade, this.mirror = false, this.recorded = false});
  final String path;
  final BeautyLook? look;

  /// Đúng những gì đang ngắm trên camera lúc quay.
  final FaceEdit? edit;
  final PhotoLook? grade;

  /// [mirror]: file quay bằng camera trước, cần lật lại. [recorded]: vừa quay trong app, chưa có ở đâu khác.
  final bool mirror, recorded;
  @override
  State<ClipScreen> createState() => ClipScreenState();
}

class ClipScreenState extends State<ClipScreen> with WidgetsBindingObserver {
  /// Chỉ dùng để phát tiếng; hình lấy từ [ClipBeauty] vì phải làm đẹp trước.
  late final _sound = VideoPlayerController.file(File(widget.path), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
  BeautyEngine? _engine;
  ClipBeauty? clip;
  final _view = ValueNotifier<ui.Image?>(null), _at = ValueNotifier<int>(0);

  ui.Image? _still; // khung gốc tại chỗ đang dừng
  List<BeautyFace> _faces = const [];
  int? _wanted;
  bool _reading = false;

  Future<void>? _run; // đang phát thử
  bool _stopping = false;
  final _watch = Stopwatch();
  int _start = 0, _shift = 0;

  late var edit = widget.edit ?? FaceEdit(look: widget.look ?? beautyLooks.first);
  late var grade = widget.grade ?? const PhotoLook();
  final pick = PanelPick(BeautyTab.looks);
  final _lookPics = <String, ui.Image>{}, _filterPics = <String, ui.Image>{};

  int from = 0, to = 0;
  bool _trimming = false, mute = false, _before = false, _error = false;
  late bool _saved = !widget.recorded;
  double? _progress;
  final _saving = Stopwatch();

  int get _duration => clip?.info.durationMs ?? 0;
  bool get playing => _run != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    VideoEngine.instance.cancel().ignore();
    _sound.dispose();
    for (final i in [_view.value, _still, ..._lookPics.values, ..._filterPics.values]) {
      i?.dispose();
    }
    _view.dispose();
    _at.dispose();
    if (widget.recorded) File(widget.path).delete().ignore();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && playing) pause();
  }

  Future<void> _load() async {
    try {
      final info = await VideoEngine.instance.info(widget.path);
      if (!mounted) return;
      if (info.durationMs > maxVideoMs) {
        toast(context, 'Please choose a video of up to 5 minutes.');
        return Navigator.pop(context);
      }
      _engine = await BeautyEngine.load();
      await _sound.initialize();
      if (!mounted) return;
      _sound.addListener(_sync);
      setState(() {
        clip = ClipBeauty(_engine!, widget.path, info, mirror: widget.mirror);
        to = math.min(info.durationMs, maxClipMs);
        _trimming = info.durationMs > maxClipMs + 1000;
      });
      if (_trimming) toast(context, 'Choose up to one minute of this video.');
      await _seek(0);
      await _pictures();
    } catch (e) {
      debugPrint('Clip open: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  // ---- Hình ----

  /// Hiện khung tại [t]. Kéo nhanh thì chỉ đọc vị trí mới nhất.
  Future<void> _seek(int t) async {
    _at.value = t;
    _wanted = t;
    if (_reading) return;
    _reading = true;
    try {
      while (_wanted != null && mounted && !playing) {
        final at = _wanted!;
        _wanted = null;
        final (img, faces) = await _read(at);
        if (!mounted || playing) {
          img.dispose();
          break;
        }
        _still?.dispose();
        _still = img;
        _faces = faces;
        _paint();
      }
    } catch (e) {
      debugPrint('Clip frame: $e');
    } finally {
      _reading = false;
    }
  }

  Future<(ui.Image, List<BeautyFace>)> _read(int t) async {
    var img = await VideoEngine.instance.frame(widget.path, math.min(t, _duration - 50).clamp(0, _duration), maxSide: 1280);
    if (widget.mirror) {
      final size = Size(img.width.toDouble(), img.height.toDouble()), old = img;
      img = drawImage(size, (c) {
        c.translate(size.width, 0);
        c.scale(-1, 1);
        c.drawImage(old, Offset.zero, Paint());
      });
      old.dispose();
    }
    // Bản sao: Photo giải phóng ảnh của nó, còn ảnh này giữ lại để vẽ.
    final photo = Photo(img.clone());
    try {
      return (img, await BeautyEngine.findFaces(photo));
    } catch (_) {
      return (img, const <BeautyFace>[]);
    } finally {
      photo.dispose();
    }
  }

  void _show(ui.Image i) {
    final old = _view.value;
    _view.value = i;
    // Khung cũ có thể còn nằm trong lần vẽ đang dở.
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    WidgetsBinding.instance.scheduleFrame();
  }

  void _paint() {
    final s = _still;
    if (s == null || playing) return;
    _show(_before ? s.clone() : _engine!.render(s, _faces, BeautyState(faces: {for (var i = 0; i < _faces.length; i++) i: edit}, photo: grade), null));
  }

  /// Ô chọn dùng khuôn mặt đầu tiên thấy trong video.
  Future<void> _pictures() async {
    var img = _still?.clone();
    var faces = _faces;
    for (final k in const [.25, .5, .75]) {
      if (faces.isNotEmpty || !mounted || playing) break;
      final (i, f) = await _read((_duration * k).round());
      if (f.isEmpty) {
        i.dispose();
      } else {
        img?.dispose();
        (img, faces) = (i, f);
      }
    }
    if (img == null) return;
    if (faces.isNotEmpty) {
      for (final l in beautyLooks) {
        if (!mounted) break;
        setState(() => _lookPics[l.name] = lookPicture(_engine!, img!, faces.first, l));
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
    }
    if (mounted) await filterPictures(_engine!, img, faces, null, alive: () => mounted, put: (n, i) => setState(() => _filterPics[n] = i));
    img.dispose();
  }

  // ---- Phát thử ----

  /// Tiếng chạy trước hoặc sau hình quá một chút thì chỉnh đồng hồ theo tiếng.
  void _sync() {
    if (!playing || !_sound.value.isPlaying) return;
    final p = _sound.value.position.inMilliseconds - _start;
    if (p <= 0) return;
    final off = p - _watch.elapsedMilliseconds - _shift;
    if (off.abs() > 120) _shift += off;
  }

  Future<void> play() async {
    if (playing || clip == null) return;
    final run = _run = _playing();
    setState(() {});
    await run;
  }

  Future<void> _playing() async {
    final at = _at.value >= to - 150 || _at.value < from ? from : _at.value;
    _start = at;
    _shift = 0;
    _watch
      ..stop()
      ..reset();
    await _sound.seekTo(Duration(milliseconds: at));
    if (!mounted) return;
    final run = _stopping ? Future.value(false) : clip!.play(from: at, to: to,
        clock: () => _watch.elapsedMilliseconds + _shift,
        look: () => _before ? (const FaceEdit(), const PhotoLook()) : (edit, grade),
        show: (img, t) {
          if (!mounted || !playing) return img.dispose();
          if (!_watch.isRunning) {
            _watch.start();
            _sound.play();
          }
          _show(img);
          _at.value = math.min(to, at + t);
        });
    var ended = false;
    try {
      ended = await run;
    } catch (e) {
      debugPrint('Clip play: $e');
      if (mounted) toast(context, 'This video could not be played.');
    }
    if (!mounted) return;
    _sound.pause();
    setState(() => _run = null);
    _seek(ended ? from : _at.value);
  }

  Future<void> pause() async {
    final run = _run;
    if (run == null) return;
    _stopping = true;
    try {
      _sound.pause();
      await VideoEngine.instance.cancel();
      await run;
    } finally {
      _stopping = false;
    }
  }

  void _change(VoidCallback f) {
    setState(() {
      f();
      _saved = false;
    });
    _paint();
  }

  void _trim(RangeValues v) {
    pause();
    var a = v.start.round(), b = v.end.round();
    if (b - a < math.min(minVideoMs, _duration)) return;
    final first = a != from;
    // Kéo một đầu quá xa thì đầu kia đi theo.
    if (b - a > maxClipMs) first ? b = a + maxClipMs : a = b - maxClipMs;
    _change(() {
      from = a;
      to = b;
    });
    _seek(first ? a : b);
  }

  // ---- Lưu ----

  Future<void> save() async {
    final premium = context.read<PremiumService>();
    final pro = edit.usesPro || grade.usesPro;
    if ((pro || to - from > freeVideoMs + 500) && !premium.isPremium) {
      await pause();
      if (!mounted) return;
      await openPaywall(context, reason: pro
          ? 'Your new look is ready. Save it with PRO.'
          : 'Videos longer than 15 seconds are part of PRO. You can also trim this one to 15 seconds.');
      if (!mounted || !premium.isPremium) return;
    }
    await pause();
    if (!mounted) return;
    // Video nhỏ sẵn thì hai cách lưu như nhau, khỏi hỏi.
    final side = clip!.info.size.shortestSide <= fastSide ? fullSide : await _askSize();
    if (side == null || !mounted) return;
    _saving
      ..reset()
      ..start();
    setState(() => _progress = 0);
    String? out;
    try {
      out = await clip!.export(edit, grade, from: from, to: to, mute: mute, short: side,
          onProgress: (p) => mounted ? setState(() => _progress = p) : null);
    } catch (e) {
      debugPrint('Clip save: $e');
      if (mounted) toast(context, 'This video could not be saved. Please try again.');
    }
    if (!mounted) return;
    setState(() => _progress = null);
    if (out != null && await deliverVideo(context, out, note: 'Ready for your story, chat or album.')) _saved = true;
  }

  Future<double?> _askSize() => showModalBottomSheet<double>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Save video', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final (side, icon, title, note) in const [
              (fastSide, Icons.bolt, 'Fast · 720p', 'Ready sooner. Great for stories and chat.'),
              (fullSide, Icons.hd_outlined, 'Full HD · 1080p', 'Sharpest picture. Takes longer.'),
            ])
              ListTile(
                leading: Icon(icon, color: AppColors.accent),
                title: Text(title),
                subtitle: Text(note, style: const TextStyle(color: AppColors.muted)),
                onTap: () => Navigator.pop(c, side),
              ),
            const SizedBox(height: 8),
          ]),
        ),
      );

  Future<void> _close() async {
    await pause();
    if (!mounted) return;
    if (!_saved) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(widget.recorded ? 'Discard this video?' : 'Discard changes?'),
          content: Text(widget.recorded ? 'It has not been saved to Photos.' : 'Your edits to this video have not been saved.'),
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
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (done, _) => done || _progress != null ? null : _close(),
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _progress == null ? _close : null),
            title: const Text('Beauty video'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(onPressed: clip != null && _progress == null ? save : null, child: const Text('Save')),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(children: [
              Expanded(child: _stage()),
              if (clip != null)
                Container(
                  width: double.infinity,
                  color: AppColors.panel,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: IgnorePointer(ignoring: _progress != null, child: Column(mainAxisSize: MainAxisSize.min, children: [_transport(), _panel()])),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

  Widget _stage() {
    if (_error) return const Center(child: Text('This video could not be opened.', style: TextStyle(color: AppColors.muted)));
    final c = clip;
    if (c == null) return const Center(child: CircularProgressIndicator());
    void hold(bool on) {
      setState(() => _before = on);
      _paint();
    }

    return Stack(fit: StackFit.expand, children: [
      Center(
        child: AspectRatio(
          aspectRatio: c.info.size.aspectRatio,
          child: GestureDetector(
            onTap: playing ? pause : play,
            child: Stack(fit: StackFit.expand, alignment: Alignment.center, children: [
              ValueListenableBuilder(
                valueListenable: _view,
                builder: (_, img, _) => img == null ? const Center(child: CircularProgressIndicator()) : RawImage(image: img, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
              ),
              if (!playing)
                // Ở góc, để không che mất khuôn mặt.
                const Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircleAvatar(radius: 24, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, size: 32, color: Colors.white)),
                  ),
                ),
            ]),
          ),
        ),
      ),
      Positioned(
        right: 12,
        bottom: 12,
        child: Listener(
          onPointerDown: (_) => hold(true),
          onPointerUp: (_) => hold(false),
          onPointerCancel: (_) => hold(false),
          child: const Pill(Icons.compare, 'Hold to compare'),
        ),
      ),
      if (_progress case final p?)
        ColoredBox(
          color: Colors.black54,
          child: Center(
            // Video ngang trên máy thấp: khung xem không đủ chỗ thì thu nhỏ bảng.
            child: FittedBox(fit: BoxFit.scaleDown, child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: 240,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Making your video… ${(p * 100).round()}%'),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(value: p),
                    const SizedBox(height: 10),
                    Text(timeLeft(p, _saving.elapsed), style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 4),
                    const Text('Every frame is retouched. Keep the app open.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    TextButton(onPressed: () => VideoEngine.instance.cancel(), child: const Text('Cancel')),
                  ]),
                ),
              ),
            )),
          ),
        ),
    ]);
  }

  static String _time(int ms) => '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';

  Widget _transport() => Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          IconButton(
              tooltip: playing ? 'Pause' : 'Play', iconSize: 30, icon: Icon(playing ? Icons.pause : Icons.play_arrow), onPressed: playing ? pause : play),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: _at,
              builder: (_, now, _) => Slider(
                value: now.clamp(from, to).toDouble(),
                min: from.toDouble(),
                max: math.max(from + 1, to).toDouble(),
                onChangeStart: (_) => pause(),
                onChanged: (v) => _seek(v.round()),
              ),
            ),
          ),
          Text(_time(to - from), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          IconButton(
              tooltip: 'Trim', icon: Icon(Icons.content_cut, size: 21, color: _trimming ? AppColors.accent : Colors.white70), onPressed: () => setState(() => _trimming = !_trimming)),
          IconButton(
              tooltip: mute ? 'Sound will be removed' : 'Remove sound',
              icon: Icon(mute ? Icons.volume_off : Icons.volume_up, color: mute ? AppColors.accent : Colors.white70),
              onPressed: () {
                _change(() => mute = !mute);
                _sound.setVolume(mute ? 0 : 1);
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
      ]);

  Widget _panel() => BeautyPanel(
        pick: pick,
        onPick: () => setState(() {}),
        edit: edit,
        photo: grade,
        onFace: (f, _) => _change(() => edit = f(edit)),
        onPhoto: (p, _) => _change(() => grade = p),
        onEnd: () {},
        lookPics: _lookPics,
        filterPics: _filterPics,
      );
}
