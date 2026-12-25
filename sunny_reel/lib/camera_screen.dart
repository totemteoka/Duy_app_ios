import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'album.dart';
import 'camcorder.dart';
import 'challenge_card.dart';
import 'dress_screen.dart';
import 'film.dart';
import 'look.dart';
import 'outfit.dart';
import 'painting.dart';
import 'pro/paywall_screen.dart';
import 'pro/premium_service.dart';
import 'reel_screen.dart';
import 'reel_store.dart';
import 'style.dart';
import 'week_store.dart';

/// Màn chính: tay cầm máy quay. Chỉ phần nằm trong màn hình lật được chụp lại.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.reel});
  final ReelStore reel;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  static const _maxClip = Duration(seconds: 30);
  CameraController? _cam;
  List<CameraDescription> _all = [];
  int _which = 0, _look = 0;
  bool _video = false, _paint = false, _stamp = true, _busy = false, _flash = false, _open = true;
  int _developing = 0;
  double _zoom = 1, _maxZoom = 1, _minZoom = 1, _zoomFrom = 1;
  DateTime? _since;
  Timer? _tick;
  String? _error;
  Future<void> _turn = Future.value();

  /// Chỉ bản debug: demo.jpg và demo.mp4 thay cho camera khi máy ảo không có camera dùng được.
  File? _demo;

  final _album = Album();

  /// Dòng báo trên màn hình lật sau mỗi lần bấm phím.
  String _said = '';
  int _jumps = 0;
  void _say(String text) => setState(() {
        _said = text;
        _jumps++;
      });

  /// Đang quay thì các phím khác khóa lại, nhưng vẫn báo lý do.
  bool _locked() {
    if (_since == null) return false;
    _say('Stop recording first');
    return true;
  }

  void _skip(int by) {
    if (!_album.isOpen) return _turnFilm(by);
    _album.step(by);
    _say(_album.counter);
  }

  bool _picking = false;

  /// 0 là để nguyên màu.
  int _albumLook = 0;

  Look get _film => !_album.isOpen && _paint ? Look.painted : !_album.isOpen ? Look.all[_look] : _albumLook == 0 ? Look.plain : Look.all[_albumLook - 1];
  String? get _stampText => _stamp && !_paint ? stampText(DateTime.now()) : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _album.addListener(() {
      if (mounted) setState(() {});
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_since case final s? when DateTime.now().difference(s) >= _maxClip) _shoot();
      if (mounted) setState(() {});
    });
    _begin();
  }

  Future<void> _begin() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _look = (p.getInt('look') ?? 0).clamp(0, Look.all.length - 1);
      _stamp = p.getBool('stamp') ?? true;
      _video = p.getBool('video') ?? false;
      _paint = p.getBool('paint') ?? false;
    });
    _start();
  }

  Future<void> _remember() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('look', _look);
    await p.setBool('stamp', _stamp);
    await p.setBool('video', _video);
    await p.setBool('paint', _paint);
  }

  /// Mở và đóng camera nối đuôi nhau, vì hai lần mở chồng lên nhau là lỗi.
  Future<void> _start() => _turn = _turn.then((_) async {
        if (!_open || _cam != null) return;
        CameraController? c;
        try {
          if (_all.isEmpty) {
            _all = await availableCameras();
            if (_all.isEmpty) throw CameraException('none', 'This device has no camera.');
            _which = max(0, _all.indexWhere((c) => c.lensDirection == CameraLensDirection.back));
          }
          c = CameraController(_all[_which], ResolutionPreset.veryHigh, enableAudio: true);
          await c.initialize();
          _minZoom = await c.getMinZoomLevel();
          _maxZoom = min(8, await c.getMaxZoomLevel());
          _zoom = max(1, _minZoom);
          if (!mounted) return await c.dispose();
          setState(() {
            _cam = c;
            _error = null;
          });
        } catch (e) {
          debugPrint('Camera: $e');
          await c?.dispose().catchError((Object _) {});
          if (kDebugMode && Platform.isAndroid) {
            final demo = File('${(await getExternalStorageDirectory())?.path}/demo.jpg');
            if (await demo.exists()) {
              if (mounted) setState(() => _demo = demo);
              return;
            }
          }
          if (mounted) {
            setState(() => _error = e is CameraException && e.code.toLowerCase().contains('denied')
                ? 'Allow the camera and microphone for Sunny Reel in Settings, then come back.'
                : 'The camera could not start. Close other camera apps and try again.');
          }
        }
      });

  Future<void> _stop() => _turn = _turn.then((_) async {
        final c = _cam;
        if (c == null) return;
        if (mounted) {
          setState(() {
            _cam = null;
            _since = null;
          });
        }
        await c.dispose();
      });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _open = false;
      _album.player?.pause();
      // Đang quay mà rời app thì lưu phần đã quay.
      (_since == null ? Future<void>.value() : _shoot()).whenComplete(_stop);
    } else if (state == AppLifecycleState.resumed && !_picking && !_album.isOpen && ModalRoute.of(context)!.isCurrent) {
      _open = true;
      _start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _cam?.dispose();
    _album.dispose();
    super.dispose();
  }

  Future<void> _flip() async {
    if (_locked() || _busy) return;
    if (_all.length < 2) return _say('No second camera');
    final now = _all[_which].lensDirection;
    _which = _all.indexWhere((c) => c.lensDirection != now);
    if (_which < 0) _which = 0;
    _say(_all[_which].lensDirection == CameraLensDirection.front ? 'Front camera' : 'Back camera');
    await _stop();
    await _start();
  }

  void _turnFilm(int by) {
    if (_locked()) return;
    if (_album.isOpen) {
      _albumLook = (_albumLook + by) % (Look.all.length + 1);
    } else if (_paint) {
      // Tranh có bảng màu riêng; đổi phim thì quay về chụp ảnh.
      _paint = false;
      _remember();
    } else {
      _look = (_look + by) % Look.all.length;
      _remember();
    }
    _say(_film.name);
  }

  Future<void> _setZoom(double z) async {
    final c = _cam;
    if (c == null) return;
    _zoom = z.clamp(_minZoom, _maxZoom);
    await c.setZoomLevel(_zoom).catchError((Object e) => debugPrint('Zoom: $e'));
    if (mounted) setState(() {});
  }

  Future<void> _openAlbum() async {
    if (_picking || _since != null) return;
    _picking = true;
    _open = false;
    await _stop();
    try {
      if (await _album.pick()) _albumLook = 0;
    } catch (e) {
      debugPrint('Album: $e');
      if (mounted) toast(context, 'The album could not be opened.');
    }
    _picking = false;
    if (mounted && !_album.isOpen) await _backToCamera();
  }

  void _playPause() {
    if (!_album.isVideo) return _say('Photo');
    _album.toggle();
    _say(_album.player?.value.isPlaying ?? false ? 'Play' : 'Pause');
  }

  Future<void> _backToCamera() async {
    if (_album.isOpen) await _album.close(keep: _developing > 0);
    _open = true;
    await _start();
  }

  /// Phủ màu phim cho tấm đang chiếu rồi cất vào cuộn băng. Bản gốc trong album giữ nguyên.
  Future<void> _copyFromAlbum() async {
    if (_busy) return;
    final from = _album.path, film = _film, video = _album.isVideo;
    setState(() => _flash = _busy = true);
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (mounted) setState(() => _flash = false);
    });
    final ok = await _develop(from, video ? 'mp4' : 'jpg', DateTime.now(),
        (to) => video ? Film.video(from, to, film, null, fit: true) : Film.photo(from, to, film, null, fit: true), keepRaw: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) toast(context, 'Added to your reel.');
  }

  Future<void> _shoot() async {
    if (_album.isOpen) return _copyFromAlbum();
    final c = _cam;
    if ((c == null && _demo == null) || _busy) return;
    final film = _film, paint = _paint, week = context.read<WeekStore>(), pro = context.read<PremiumService>().isPremium;
    if (paint && !week.usePainting(pro: pro)) {
      await openPaywall(context, reason: outOfPaint);
      return;
    }
    setState(() => _busy = true);
    try {
      if (!_video) {
        final stamp = _stampText;
        setState(() => _flash = true);
        final raw = await (c?.takePicture() ?? _demoShot('jpg'));
        if (mounted) setState(() => _flash = false);
        _develop(raw.path, 'jpg', DateTime.now(), (to) => Film.photo(raw.path, to, film, stamp, paint: paint), kind: paint ? ShotKind.painting : ShotKind.photo)
            .then((s) => s == null && paint ? week.givePaintingBack(pro: pro) : null);
      } else if (_since == null) {
        // Đang quay thì giữ nguyên chiều màn hình, kẻo giữa phim bị đổi hướng.
        await Film.holdTurn(true, c?.value.deviceOrientation);
        await c?.startVideoRecording();
        _since = DateTime.now();
      } else {
        final at = _since!;
        _since = null;
        final raw = await (c?.stopVideoRecording() ?? _demoShot('mp4'));
        await Film.holdTurn(false);
        final stamp = _stamp ? stampText(at) : null;
        _develop(raw.path, 'mp4', at, (to) => Film.video(raw.path, to, film, stamp), kind: ShotKind.clip);
      }
    } catch (e) {
      debugPrint('Shoot: $e');
      if (paint) week.givePaintingBack(pro: pro);
      _since = null;
      await Film.holdTurn(false);
      if (mounted) toast(context, 'That one did not come out. Please try again.');
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _flash = false;
      });
    }
  }

  Future<XFile> _demoShot(String ext) async {
    final from = File('${_demo!.parent.path}/demo.$ext');
    return XFile((await from.copy('${widget.reel.dir.path}/demo_raw.$ext')).path);
  }

  /// Tráng phim ở phía sau, người dùng chụp tiếp được ngay.
  /// Có [kind] thì cảnh này được tính vào thử thách tuần.
  Future<Shot?> _develop(String raw, String ext, DateTime at, Future<void> Function(String) make, {bool keepRaw = false, ShotKind? kind}) async {
    setState(() => _developing++);
    try {
      final shot = await widget.reel.add(ext, make, at: at);
      if (kind != null && mounted) unawaited(countShot(context, shot, kind));
      return shot;
    } catch (e) {
      debugPrint('Develop: $e');
      if (mounted) toast(context, 'This shot could not be saved. Check the free space on your phone.');
      return null;
    } finally {
      if (!keepRaw) File(raw).delete().ignore();
      if (mounted) setState(() => _developing--);
    }
  }

  Future<void> _openReel() async {
    if (_album.isOpen) return _playPause();
    if (_locked()) return;
    // Để phím kịp lún và nảy lên trước khi chuyển màn.
    await Future<void>.delayed(const Duration(milliseconds: 170));
    if (mounted) await _visit(ReelScreen(reel: widget.reel));
  }

  /// Sang màn khác thì tắt camera, quay lại thì mở.
  Future<void> _visit(Widget screen) async {
    _open = false;
    unawaited(_stop());
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
    _open = true;
    await _start();
  }

  /// Vẽ tấm đang chiếu từ album thành tranh.
  Future<void> _paintAlbum() async {
    if (_busy) return;
    setState(() => _busy = true);
    _say('Painting…');
    final shot = await paintIt(context, widget.reel, _album.path, whole: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (shot != null) await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShotScreen(shot: shot, reel: widget.reel)));
  }

  Widget? _preview(CameraController? c) {
    if (c == null) return _demo == null ? null : Image.file(_demo!, fit: BoxFit.cover);
    // Cùng cách chọn chiều với CameraPreview, để lúc xoay máy hình không bị bóp.
    return ValueListenableBuilder(
        valueListenable: c,
        builder: (_, v, _) {
          final s = v.previewSize!, long = max(s.width, s.height), short = min(s.width, s.height);
          final o = v.isRecordingVideo ? v.recordingOrientation! : v.previewPauseOrientation ?? v.lockedCaptureOrientation ?? v.deviceOrientation;
          final tall = o == DeviceOrientation.portraitUp || o == DeviceOrientation.portraitDown;
          return FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: tall ? short : long, height: tall ? long : short, child: CameraPreview(c)));
        });
  }

  @override
  Widget build(BuildContext context) {
    final c = _cam;
    final left = _since == null ? null : DateTime.now().difference(_since!);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF6E8F62),
        body: LayoutBuilder(builder: (_, box) {
          final tall = box.maxHeight > box.maxWidth, pose = tall ? Pose.upright : Pose.wide, size = pose.size;
          // Cầm dọc thì chừa hai hàng nhãn ở trên. Máy tính bảng: cánh tay phải vẫn phải chạm mép.
          final top = tall ? MediaQuery.paddingOf(context).top + 100 : 0;
          final k = min(box.maxWidth / size.width, (box.maxHeight - top) / size.height);
          final spare = box.maxWidth - size.width * k;
          return Stack(fit: StackFit.expand, children: [
            _World(preview: _album.isOpen ? _album.picture(BoxFit.cover) : _preview(c)),
            // Bám mép dưới để cánh tay luôn đi ra khỏi màn hình.
            Positioned(
              left: tall ? max(spare / 2, spare - 90 * k) : spare / 2,
              bottom: 0,
              width: size.width * k,
              height: size.height * k,
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: 0, minHeight: 0, maxWidth: double.infinity, maxHeight: double.infinity,
                child: Transform.scale(
                  scale: k,
                  alignment: Alignment.topLeft,
                  // Đổi dáng cầm thì hạ máy cũ, đưa máy mới lên.
                  child: Handheld(
                    key: ValueKey(tall),
                    up: true,
                    child: Camcorder(
                      pose: pose,
                      outfit: context.read<Outfit>(),
                      tape: _film.name,
                      recording: _since != null,
                      onBack: () => _skip(-1),
                      onNext: () => _skip(1),
                      onTape: () => _turnFilm(1),
                      onPlay: _openReel,
                      onFlip: () {
                        if (!_album.isOpen) return unawaited(_flip());
                        _backToCamera();
                        _say('Camera');
                      },
                      onRec: _shoot,
                      onZoom: (d) => _setZoom(_zoom * (1 + d * 2)),
                      screen: GestureDetector(
                        onTap: _album.isOpen ? _playPause : null,
                        onScaleStart: (_) => _zoomFrom = _zoom,
                        onScaleUpdate: (d) => _setZoom(_zoomFrom * d.scale),
                        child: _lcd(c, left),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: tall ? const EdgeInsets.fromLTRB(4, 2, 4, 0) : const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: Align(
                  alignment: tall ? Alignment.topCenter : Alignment.topLeft,
                  child: tall
                      ? Wrap(alignment: WrapAlignment.center, children: _tags(tall))
                      : Row(children: _tags(tall)),
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }

  /// Các nhãn giấy phía trên. Dáng ngang dồn hai nhãn cuối sang phải, dáng dọc xếp thành hai hàng.
  List<Widget> _tags(bool tall) {
    final rolling = _since != null;
    if (_album.isOpen) {
      return [
        PaperTag(tilt: -.02, color: Tint.sun, onTap: _backToCamera, child: const Text('Camera')),
        PaperTag(tilt: .015, onTap: _busy ? null : _openAlbum, child: const Text('Pick others')),
        if (!_album.isVideo) PaperTag(tilt: -.012, onTap: _busy ? null : _paintAlbum, child: const Text('Paint it')),
      ];
    }
    final album = PaperTag(tilt: -.012, onTap: _openAlbum, child: const Text('Album'));
    return [
      PaperTag(
          tilt: -.02,
          color: _video || _paint ? Tint.paper : Tint.sun,
          onTap: rolling ? null : () => _mode(false),
          child: const Text('Photo')),
      PaperTag(tilt: .015, color: _video ? Tint.sun : Tint.paper, onTap: rolling ? null : () => _mode(true), child: const Text('Movie')),
      PaperTag(
          tilt: -.01,
          color: _paint ? Tint.sun : Tint.paper,
          onTap: rolling ? null : () => _mode(false, paint: true),
          child: const Text('Painting')),
      if (tall) album,
      PaperTag(
          label: 'Date stamp',
          onTap: rolling
              ? null
              : () {
                  setState(() => _stamp = !_stamp);
                  _remember();
                },
          child: Text(_stamp ? 'Date on' : 'Date off')),
      if (!tall) ...[album, const Spacer()],
      Consumer<WeekStore>(
          builder: (context, w, _) => PaperTag(
              label: 'Weekly challenge',
              tilt: .012,
              onTap: rolling ? null : () => showChallenge(context),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/images/sticker_${w.challenge.sticker}.webp', width: 24, height: 24),
                const SizedBox(width: 6),
                Text('${w.progress}/${w.challenge.goal}'),
              ]))),
      PaperTag(tilt: -.015, onTap: rolling ? null : () => _visit(const DressScreen()), child: const Text('Dress up')),
    ];
  }

  void _mode(bool video, {bool paint = false}) {
    setState(() {
      _video = video;
      _paint = paint;
    });
    _remember();
  }

  Widget _lcd(CameraController? c, Duration? left) {
    const hud = TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 6)]);
    final album = _album.isOpen;
    final live = album ? _album.picture(BoxFit.contain) : _preview(c);
    return ClipRect(
      child: Stack(fit: StackFit.expand, children: [
        if (live == null)
          ColoredBox(
            color: const Color(0xFF14323A),
            child: Center(
                child: Padding(
              padding: const EdgeInsets.all(50),
              child: Text(album ? '' : _error ?? '', textAlign: TextAlign.center, style: hud),
            )),
          )
        else ...[
          ColorFiltered(colorFilter: ColorFilter.matrix(_film.matrix), child: album ? ColoredBox(color: Colors.black, child: live) : live),
          CustomPaint(painter: FilmOverlay(_film, album ? null : _since != null && _stamp ? stampText(_since!) : _stampText)),
          Positioned(
              left: 30, top: 26,
              child: Text(album ? 'PLAY  ${_album.counter}' : left == null ? (_video ? 'STBY' : _paint ? 'PAINTING' : 'PHOTO') : '●  0:${'${left.inSeconds}'.padLeft(2, '0')}',
                  style: left == null ? hud : hud.copyWith(color: const Color(0xFFFF5A44)))),
          Positioned(
              right: 30, top: 18,
              child: Text([if (!album && _zoom > 1.05) '${_zoom.toStringAsFixed(1)}x', if (_developing > 0) 'Developing…'].join('   '), style: hud)),
        ],
        if (_jumps > 0) IgnorePointer(child: TapeJump(_said, key: ValueKey(_jumps))),
        // Ánh kính lướt trên màn hình, không có trong ảnh chụp ra.
        const IgnorePointer(
          child: DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                      colors: [Color(0x30FFFFFF), Color(0x08FFFFFF), Color(0x00FFFFFF)], stops: [0, .32, .33]))),
        ),
        IgnorePointer(
            child: AnimatedOpacity(
                opacity: _flash ? 1 : 0, duration: Duration(milliseconds: _flash ? 40 : 260), child: const ColoredBox(color: Colors.white))),
      ]),
    );
  }
}

/// Cảnh thật phía sau máy quay: mờ như ngoài vùng nét và ngả nắng.
class _World extends StatelessWidget {
  const _World({required this.preview});
  final Widget? preview;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [Color(0xFF4FA3D8), Color(0xFFFFE3AE), Color(0xFF7DA653), Color(0xFF3F6E3C)], stops: [0, .42, .5, 1]))),
        if (preview case final p?)
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9, tileMode: TileMode.clamp),
            child: ColorFiltered(
                colorFilter: const ColorFilter.matrix([1.12, .08, 0, 0, 12, .02, 1.08, 0, 0, 6, 0, 0, .86, 0, 0, 0, 0, 0, 1, 0]), child: p),
          ),
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topRight, end: Alignment.bottomLeft,
                    colors: [Color(0x55FFD27A), Color(0x00FFD27A), Color(0x552B1D3A)]))),
      ]);
}
