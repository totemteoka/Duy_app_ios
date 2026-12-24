import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../beauty/beauty_engine.dart';
import '../beauty/beauty_state.dart';
import '../camera/booth.dart';
import '../camera/camera_feed.dart';
import '../engine/photo.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/art.dart';
import '../widgets/art_picture.dart';
import '../widgets/effect_panel.dart';
import '../widgets/tiles.dart';
import 'beauty_screen.dart';
import 'clip_screen.dart';

/// Mở màn sửa với ảnh vừa chụp, kèm phong cách và bộ lọc đang ngắm.
typedef AfterShot = Widget Function(Photo photo, FaceEdit edit, PhotoLook grade);

enum _Panel { none, looks, filters, booth }

enum ShotShape {
  portrait('3:4', 3 / 4), square('1:1', 1), tall('9:16', 9 / 16);

  const ShotShape(this.label, this.ratio);
  final String label;
  final double ratio;
}

/// Camera làm đẹp: ngắm thế nào chụp ra thế ấy, chụp xong vào thẳng màn sửa.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, this.next, this.look, this.filter, this.plain = false, this.video = false});

  /// null = mở màn làm đẹp.
  final AfterShot? next;
  final BeautyLook? look;
  final PhotoFilter? filter;

  /// Chỉ chụp ảnh gốc, dùng khi ảnh đi tiếp sang việc khác (thay nền, che mặt...).
  final bool plain;

  /// Mở sẵn chế độ quay video.
  final bool video;
  @override
  State<CameraScreen> createState() => CameraScreenState();
}

class CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  BeautyEngine? _engine;
  CameraInfo info = const CameraInfo();
  final _view = ValueNotifier<ui.Image?>(null);
  final _smoother = FaceSmoother();

  late var edit = widget.plain ? const FaceEdit() : FaceEdit(look: widget.look ?? (widget.filter == null ? beautyLooks.first : null));
  late var grade = PhotoLook(filter: widget.filter);
  late _Panel _panel = widget.look != null ? _Panel.looks : widget.filter != null ? _Panel.filters : _Panel.none;
  BoothFrame? booth;
  var shape = ShotShape.portrait;
  String _flash = 'off';
  int _timer = 0;
  bool _grid = false;

  late bool _video = widget.video;
  final _length = Stopwatch();
  Timer? _tick;
  String? _tape; // file đang quay

  bool _front = true, _running = false, _shooting = false, _white = false;
  int _session = 0, _count = 0, _shot = 0;
  double _zoom = 1, _zoomStart = 1;
  Offset? _focus;
  String? _problem;
  final _pics = <String, ui.Image>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BeautyEngine.load().then((e) {
      _engine = e;
      if (!widget.plain) _pictures(e);
    }, onError: (Object e) => debugPrint('Camera engine: $e'));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Màn khác đang che lên thì tắt camera, quay lại thì bật.
    final on = ModalRoute.of(context)?.isCurrent ?? true;
    if (on && !_running) {
      _start();
    } else if (!on && _running) {
      _stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Vừa cấp quyền trong Cài đặt rồi quay lại.
    if (state == AppLifecycleState.resumed && _problem != null) _start();
    // Rời app thì camera bị tắt: giữ lại phần đã quay.
    if (state == AppLifecycleState.hidden && _tape != null) _endVideo();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    if (_tape case final tape?) {
      CameraFeed.instance.stopRecording().whenComplete(() => File(tape).delete().ignore()).ignore();
    }
    _stop();
    _view.value?.dispose();
    _view.dispose();
    for (final i in _pics.values) {
      i.dispose();
    }
    super.dispose();
  }

  // ---- Khung hình ----

  void _stop() {
    _running = false;
    _session++;
    CameraFeed.instance.close().catchError((Object _) {});
  }

  Future<void> _start() async {
    _running = true;
    final id = ++_session;
    try {
      final got = await CameraFeed.instance.open(front: _front, video: _video);
      if (id != _session) return;
      setState(() {
        info = got;
        _front = got.front;
        _zoom = 1;
        _problem = null;
      });
      _smoother.reset();
      await _loop(id);
    } on CameraFailure catch (e) {
      debugPrint('Camera: $e');
      if (id != _session || !mounted) return;
      setState(() => _problem = switch (e.code) {
            'denied' => 'Allow camera access to take photos here.',
            'none' => 'No camera was found on this device.',
            _ => 'The camera could not be started. It may be in use by another app.',
          });
      _running = false;
    }
  }

  bool get _needsFaces => !edit.isEmpty || grade.value(PhotoTool.spotlight) > 0;

  Future<void> _loop(int id) async {
    var misses = 0;
    Future<CameraFrame?>? waiting = CameraFeed.instance.next(faces: _needsFaces);
    while (mounted && id == _session) {
      CameraFrame? f;
      try {
        f = await waiting;
      } catch (e) {
        debugPrint('Camera frame: $e');
      }
      // Xin trước khung sau, để máy dò mặt trong lúc khung này đang được vẽ.
      waiting = mounted && id == _session ? CameraFeed.instance.next(faces: _needsFaces) : null;
      if (f == null) {
        if (++misses > 40) break;
        await Future<void>.delayed(const Duration(milliseconds: 60));
        continue;
      }
      misses = 0;
      if (!mounted || id != _session) {
        f.image.dispose();
        break;
      }
      final faces = _smoother(f.faces), old = _view.value;
      final e = _engine, plain = e == null || (edit.isEmpty && grade.isEmpty);
      _view.value = plain ? f.image : e.render(f.image, faces, _state(faces.length), null);
      if (!plain) f.image.dispose();
      // Đợi vẽ xong mới xin khung sau, để việc của GPU không bị dồn lại.
      SchedulerBinding.instance.scheduleFrame();
      await SchedulerBinding.instance.endOfFrame;
      old?.dispose();
    }
    waiting?.then((f) => f?.image.dispose()).ignore();
  }

  BeautyState _state(int faces) => BeautyState(faces: {for (var i = 0; i < faces; i++) i: edit}, photo: grade);

  /// Hình trên ô chọn bộ lọc, làm một lần.
  Future<void> _pictures(BeautyEngine engine) async {
    const size = Size(160, 172);
    final art = drawImage(size, (c) => filterArt(c, size)), input = engine.prepare(art, const [], null);
    for (final f in photoFilters) {
      if (!mounted) break;
      _pics[f.name] = drawImage(size, (c) => input.paint(c, size, PhotoLook(filter: f)));
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
    input.dispose();
    art.dispose();
    if (mounted) setState(() {});
  }

  // ---- Chụp ----

  Future<bool> _countdown(int from) async {
    for (var i = from; i > 0; i--) {
      setState(() => _count = i);
      HapticFeedback.selectionClick();
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted || !_shooting) return false;
    }
    if (from > 0) setState(() => _count = 0);
    return true;
  }

  Future<Photo> _take() async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/export');
    await dir.create(recursive: true);
    final path = '${dir.path}/shot_${DateTime.now().microsecondsSinceEpoch}.jpg';
    // Camera trước thường không có đèn: cả màn hình sáng trắng thay cho đèn.
    final glow = !info.flash && _flash == 'on';
    setState(() => _white = true);
    if (glow) await Future<void>.delayed(const Duration(milliseconds: 350));
    HapticFeedback.mediumImpact();
    try {
      final shot = CameraFeed.instance.shoot(path, flash: info.flash ? _flash : 'off');
      if (!glow) {
        Future<void>.delayed(const Duration(milliseconds: 90), () {
          if (mounted) setState(() => _white = false);
        });
      }
      await shot;
    } finally {
      if (mounted) setState(() => _white = false);
    }
    final photo = await Photo.open(path);
    File(path).delete().ignore();
    return photo;
  }

  // ---- Quay video ----

  static const maxLength = Duration(milliseconds: maxClipMs);

  Future<void> _startVideo() async {
    setState(() {
      _shooting = true;
      _panel = _Panel.none;
    });
    try {
      if (!await _countdown(_timer)) return;
      final dir = Directory('${(await getTemporaryDirectory()).path}/export');
      await dir.create(recursive: true);
      final path = '${dir.path}/take_${DateTime.now().microsecondsSinceEpoch}.mp4';
      final sound = await CameraFeed.instance.record(path);
      if (!mounted) return File(path).delete().ignore();
      _tape = path;
      _length
        ..reset()
        ..start();
      HapticFeedback.mediumImpact();
      _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (_length.elapsed >= maxLength) {
          _endVideo();
        } else if (mounted) {
          setState(() {});
        }
      });
      if (!sound) toast(context, 'Recording without sound. Allow the microphone in Settings to add it.');
    } catch (e) {
      debugPrint('Record: $e');
      if (mounted) toast(context, 'The video could not be recorded. Please try again.');
    } finally {
      if (mounted) _rest();
    }
  }

  Future<void> _endVideo() async {
    final tape = _tape;
    if (tape == null) return;
    _tape = null;
    _tick?.cancel();
    _length.stop();
    if (mounted) setState(() => _shooting = true);
    try {
      final mirror = await CameraFeed.instance.stopRecording();
      if (!mounted) return;
      if (mirror == null) return toast(context, 'That was too short. Record for at least a second.');
      _show(ClipScreen(path: tape, mirror: mirror, edit: edit, grade: grade, recorded: true));
    } catch (e) {
      debugPrint('Record end: $e');
      if (mounted) toast(context, 'The video could not be recorded. Please try again.');
    } finally {
      if (mounted) _rest();
    }
  }

  Future<void> shoot() async {
    if (_tape != null) {
      // Dừng quá sớm thì file chưa có hình nào.
      return _length.elapsedMilliseconds < 700 ? null : _endVideo();
    }
    if (_video && !_shooting) return _view.value == null ? null : _startVideo();
    if (_shooting) {
      // Chạm lần nữa khi đang đếm ngược thì thôi không chụp.
      if (_count > 0) _rest();
      return;
    }
    if (_view.value == null) return;
    setState(() {
      _shooting = true;
      _panel = _Panel.none;
    });
    try {
      if (booth != null) return await _shootBooth(booth!);
      if (!await _countdown(_timer)) return;
      final raw = await _take(), photo = _cropped(raw, shape.ratio);
      if (!mounted) return photo.dispose();
      _show((widget.next ?? _beauty)(photo, edit, grade));
    } catch (e) {
      debugPrint('Shoot: $e');
      if (mounted) toast(context, 'The photo could not be taken. Please try again.');
    } finally {
      if (mounted) _rest();
    }
  }

  void _rest() => setState(() {
        _shooting = false;
        _count = _shot = 0;
      });

  static Widget _beauty(Photo p, FaceEdit e, PhotoLook g) => BeautyScreen(photo: p, edit: e, grade: g);

  void _show(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  static Photo _cropped(Photo p, double ratio) {
    final s = p.size;
    if ((s.aspectRatio - ratio).abs() < .01) return p;
    final size = s.aspectRatio > ratio ? Size((s.height * ratio).roundToDouble(), s.height) : Size(s.width, (s.width / ratio).roundToDouble());
    final src = Rect.fromCenter(center: s.center(Offset.zero), width: size.width, height: size.height);
    final out = Photo(drawImage(size, (c) => c.drawImageRect(p.image, src, Offset.zero & size, Paint())));
    p.dispose();
    return out;
  }

  Future<void> _shootBooth(BoothFrame frame) async {
    final pics = <ui.Image>[];
    try {
      for (var i = 0; i < BoothFrame.shots; i++) {
        setState(() => _shot = i + 1);
        if (!await _countdown(math.max(3, _timer))) return;
        final photo = await _take();
        final small = Photo(scaleImage(photo.image, 1400));
        photo.dispose();
        try {
          final faces = _needsFaces ? await BeautyEngine.findFaces(small) : const <Never>[];
          pics.add(_engine!.render(small.image, faces, _state(faces.length), null));
        } finally {
          small.dispose();
        }
        if (!mounted) return;
      }
      final d = DateTime.now();
      String two(int n) => '$n'.padLeft(2, '0');
      final out = Photo(frame.compose(pics, caption: '${d.year}.${two(d.month)}.${two(d.day)}'));
      if (!mounted) return out.dispose();
      _show(BeautyScreen(photo: out, tab: BeautyTab.filters, carried: true, proUsed: true));
    } finally {
      for (final p in pics) {
        p.dispose();
      }
    }
  }

  // ---- Giao diện ----

  void _flip() {
    _front = !_front;
    _stop();
    _start();
  }

  void _setZoom(double z) {
    final next = math.max(1.0, math.min(z, math.min(8.0, info.zoom)));
    if (next == _zoom) return;
    setState(() => _zoom = next);
    CameraFeed.instance.zoom(next).ignore();
  }

  void _tapFocus(Offset at, Size box) {
    // Khung ngắm có thể đã cắt bớt khung hình gốc.
    final img = _view.value;
    if (img == null) return;
    final k = math.max(box.width / img.width, box.height / img.height);
    final x = (at.dx - box.width / 2) / (img.width * k) + .5, y = (at.dy - box.height / 2) / (img.height * k) + .5;
    CameraFeed.instance.focus(Offset(x, y)).ignore();
    setState(() => _focus = at);
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _focus == at) setState(() => _focus = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            _top(),
            Expanded(
              child: Stack(children: [
                Center(child: _finder()),
                if (_panel != _Panel.none && _problem == null) Align(alignment: Alignment.bottomCenter, child: _options(pro)),
              ]),
            ),
            _bottom(),
          ]),
        ),
      ),
    );
  }

  Widget _top() {
    Widget button(IconData icon, String tip, VoidCallback? onTap, {bool on = false, String? text}) => IconButton(
          tooltip: tip,
          onPressed: _shooting || _tape != null ? null : onTap,
          icon: text != null
              ? Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: on ? AppColors.accent : Colors.white))
              : Icon(icon, color: on ? AppColors.accent : Colors.white),
        );
    return SizedBox(
      height: 54,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.maybePop(context)),
        if (!_video) button(switch (_flash) { 'on' => Icons.flash_on, 'auto' => Icons.flash_auto, _ => Icons.flash_off }, 'Flash', () {
          final all = info.flash ? const ['off', 'auto', 'on'] : const ['off', 'on'];
          setState(() => _flash = all[(all.indexOf(_flash) + 1) % all.length]);
        }, on: _flash != 'off'),
        button(Icons.timer_outlined, 'Timer', () => setState(() => _timer = switch (_timer) { 0 => 3, 3 => 10, _ => 0 }),
            on: _timer > 0, text: _timer == 0 ? null : '${_timer}s'),
        if (!_video) button(Icons.crop, 'Photo shape', booth != null ? null : () => setState(() => shape = ShotShape.values[(shape.index + 1) % ShotShape.values.length]),
            text: booth == null ? shape.label : ' '),
        button(Icons.grid_3x3, 'Grid lines', () => setState(() => _grid = !_grid), on: _grid),
      ]),
    );
  }

  Widget _finder() {
    if (_problem != null) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.no_photography_outlined, size: 54, color: AppColors.muted),
          const SizedBox(height: 16),
          Text(_problem!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 20),
          Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
            FilledButton(onPressed: _start, child: const Text('Try again')),
            if (_problem!.startsWith('Allow'))
              OutlinedButton(onPressed: () => CameraFeed.instance.openSettings().ignore(), child: const Text('Open Settings')),
          ]),
        ]),
      );
    }
    final ratio = _video ? ShotShape.tall.ratio : booth == null ? shape.ratio : booth!.columns == 1 ? 1 / .78 : 3 / 4;
    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (_, box) => GestureDetector(
            onScaleStart: (_) => _zoomStart = _zoom,
            onScaleUpdate: (d) => d.pointerCount > 1 ? _setZoom(_zoomStart * d.scale) : null,
            onTapUp: (d) => _panel == _Panel.none ? _tapFocus(d.localPosition, box.biggest) : setState(() => _panel = _Panel.none),
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Color(0xFF151019)),
              RepaintBoundary(child: CustomPaint(painter: _FramePainter(_view))),
              if (_grid) const CustomPaint(painter: ArtPainter(_thirds)),
              if (_focus != null)
                Positioned(
                  left: _focus!.dx - 34,
                  top: _focus!.dy - 34,
                  child: Container(width: 68, height: 68, decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.5), borderRadius: BorderRadius.circular(12))),
                ),
              if (_zoom > 1.01) Align(alignment: const Alignment(0, -.94), child: Pill(Icons.search, '${_zoom.toStringAsFixed(1)}×')),
              if (_tape != null)
                Align(
                  alignment: const Alignment(0, -.94),
                  child: Pill(Icons.fiber_manual_record, '0:${math.min(59, _length.elapsed.inSeconds).toString().padLeft(2, '0')}', color: const Color(0xFFFF3B4E)),
                ),
              if (_shot > 0) Align(alignment: const Alignment(0, -.94), child: Pill(Icons.photo_library_outlined, '$_shot of ${BoothFrame.shots}')),
              if (_count > 0)
                Center(
                  child: Text('$_count', style: const TextStyle(fontSize: 120, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(blurRadius: 24, color: Colors.black54)])),
                ),
              if (_white) const ColoredBox(color: Colors.white),
            ]),
          ),
        ),
      ),
    );
  }

  static void _thirds(Canvas c, Size s) {
    final p = Paint()..color = Colors.white38..strokeWidth = 1;
    for (final k in const [1 / 3, 2 / 3]) {
      c.drawLine(Offset(s.width * k, 0), Offset(s.width * k, s.height), p);
      c.drawLine(Offset(0, s.height * k), Offset(s.width, s.height * k), p);
    }
  }

  Widget _options(bool pro) {
    final (value, set) = switch (_panel) {
      _Panel.looks => (edit.look == null ? null : edit.amount, (double v) => edit = edit.withAmount(v)),
      _ => (grade.filter == null ? null : grade.amount, (double v) => grade = grade.withAmount(v)),
    };
    const none = Icon(Icons.block, color: AppColors.muted);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87, Colors.black])),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_panel != _Panel.booth && value != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: LabeledSlider(label: 'Strength', value: value, onChanged: (v) => setState(() => set(v))),
          ),
        SizedBox(
          height: 108,
          child: ScrollRow(switch (_panel) {
            _Panel.looks => [
                ChoiceTile(label: 'Original', selected: edit.look == null, onTap: () => setState(() => edit = const FaceEdit()), child: none),
                for (final l in beautyLooks)
                  ChoiceTile(label: l.name, selected: edit.look == l, locked: !l.free && !pro, onTap: () => setState(() => edit = FaceEdit(look: l)),
                      child: ArtPicture('look ${l.name}', (c, s) => lookArt(l, c, s))),
              ],
            _Panel.filters => [
                ChoiceTile(label: 'Original', selected: grade.filter == null, onTap: () => setState(() => grade = const PhotoLook()), child: none),
                for (final f in photoFilters)
                  ChoiceTile(label: f.name, selected: grade.filter == f, locked: !f.free && !pro, onTap: () => setState(() => grade = PhotoLook(filter: f)),
                      child: _pics[f.name] == null ? const SizedBox() : RawImage(image: _pics[f.name], fit: BoxFit.cover)),
              ],
            _ => [
                ChoiceTile(label: 'One photo', selected: booth == null, onTap: () => setState(() => booth = null),
                    child: const Icon(Icons.crop_portrait, color: AppColors.muted)),
                for (final b in BoothFrame.values)
                  ChoiceTile(label: b.label, selected: booth == b, locked: !pro, onTap: () => setState(() => booth = b),
                      child: ArtPicture('booth ${b.name}', (c, s) => boothArt(b, c, s))),
              ],
          }),
        ),
      ]),
    );
  }

  Widget _bottom() {
    Widget side(IconData icon, String label, VoidCallback? onTap, {bool on = false}) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _shooting || _tape != null ? null : onTap,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 27, color: onTap == null ? Colors.white24 : on ? AppColors.accent : Colors.white),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 12, color: onTap == null ? Colors.white24 : on ? AppColors.accent : Colors.white)),
            ]),
          ),
        );
    void open(_Panel p) => setState(() => _panel = _panel == p ? _Panel.none : p);
    final modes = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final (video, label) in const [(false, 'Photo'), (true, 'Video')])
        TextButton(
          onPressed: _shooting || _tape != null || _video == video ? null : () {
            setState(() {
              _video = video;
              if (video) booth = null;
              if (_panel == _Panel.booth) _panel = _Panel.none;
            });
            if (Platform.isIOS) {
              _stop();
              _start();
            }
          },
          child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _video == video ? AppColors.accent : Colors.white60)),
        ),
    ]);
    final row = Padding(
      padding: EdgeInsets.fromLTRB(8, widget.plain ? 12 : 0, 8, 16),
      child: Row(children: [
        if (widget.plain) const Spacer(flex: 2) else ...[
          side(Icons.auto_awesome, 'Looks', () => open(_Panel.looks), on: _panel == _Panel.looks),
          side(Icons.photo_filter, 'Filters', () => open(_Panel.filters), on: _panel == _Panel.filters),
        ],
        Semantics(
          button: true,
          label: _tape != null ? 'Stop recording' : _video ? 'Record video' : 'Take photo',
          child: GestureDetector(
            onTap: shoot,
            child: Container(
              width: 78,
              height: 78,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: _shooting || _video ? null : AppColors.brand,
                    color: _shooting ? Colors.white38 : _video ? const Color(0xFFFF3B4E) : null),
                child: Icon(_tape != null ? Icons.stop_rounded : _count > 0 ? Icons.close : booth != null ? Icons.burst_mode : null, color: Colors.white),
              ),
            ),
          ),
        ),
        if (widget.plain || _video) const Spacer()
        else side(Icons.view_agenda_outlined, 'Booth', () => open(_Panel.booth), on: _panel == _Panel.booth || booth != null),
        side(Icons.cameraswitch_outlined, 'Flip', info.both ? _flip : null),
      ]),
    );
    return widget.plain ? row : Column(mainAxisSize: MainAxisSize.min, children: [modes, row]);
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.view) : super(repaint: view);
  final ValueNotifier<ui.Image?> view;

  @override
  void paint(Canvas canvas, Size size) {
    final i = view.value;
    if (i == null) return;
    final k = math.max(size.width / i.width, size.height / i.height);
    final src = Rect.fromCenter(center: Offset(i.width / 2, i.height / 2), width: size.width / k, height: size.height / k);
    canvas.drawImageRect(i, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.view != view;
}
