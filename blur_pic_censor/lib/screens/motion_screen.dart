import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../engine/photo.dart';
import '../motion/clip_writer.dart';
import '../motion/motion_look.dart';
import '../motion/motion_scene.dart';
import '../motion/particles.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/art.dart';
import '../widgets/art_picture.dart';
import '../widgets/effect_panel.dart';
import '../widgets/tiles.dart';
import 'export_sheet.dart' show sharePhotos;
import 'paywall_screen.dart';

enum MotionTab {
  moods('Moods', Icons.auto_awesome),
  moves('Moves', Icons.gesture),
  effects('Effects', Icons.favorite_border);

  const MotionTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Cho người trong ảnh chớp mắt, cười, nghiêng đầu... rồi lưu thành video ngắn lặp liền mạch.
class MotionScreen extends StatefulWidget {
  const MotionScreen({super.key, required this.photo, this.mood, this.tab = MotionTab.moods, this.proUsed = false});
  final Photo photo;
  final Mood? mood;
  final MotionTab tab;

  /// Ảnh đã dùng phần PRO ở màn trước.
  final bool proUsed;
  @override
  State<MotionScreen> createState() => MotionScreenState();
}

class MotionScreenState extends State<MotionScreen> with SingleTickerProviderStateMixin {
  MotionScene? scene;
  late MotionLook look = (widget.mood ?? moods.first).look;
  late MotionTab tab = widget.tab;
  var _tool = MotionTool.blink;
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6 / MotionScene.seconds % 1);
  final _pics = <String, ui.Image>{};
  bool _saved = false, _touched = false, _hold = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    scene?.dispose();
    for (final i in _pics.values) {
      i.dispose();
    }
    widget.photo.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await MotionScene.open(widget.photo.image);
      if (!mounted) return s.dispose();
      setState(() {
        scene = s;
        if (!s.hasFaces) {
          _tool = MotionTool.camera;
          if (widget.mood == null || !widget.mood!.anyPhoto) look = moods.last.look;
        }
      });
      if (!s.hasFaces) toast(context, 'No clear face found. You can still move the camera and add effects.');
      _ticker.start();
      await _pictures(s);
    } catch (e) {
      debugPrint('Motion: $e');
      if (!mounted) return;
      toast(context, 'This photo could not be animated on this device.');
      Navigator.pop(context);
    }
  }

  List<Mood> get _moods => [for (final m in moods) if (scene!.hasFaces || m.anyPhoto) m];

  /// Mỗi ô là chính tấm ảnh ở khoảnh khắc rõ nhất của kiểu đó.
  Future<void> _pictures(MotionScene s) async {
    const size = Size(152, 164);
    final g = s.mainFace, all = Offset.zero & s.size;
    final box = g == null ? all : Rect.fromCenter(center: g.center, width: g.unit * 2.1, height: g.unit * 2.1 * size.height / size.width);
    final k = math.max(size.width / box.width, size.height / box.height);
    for (final m in _moods) {
      final img = drawImage152(size, (c) {
        c.translate(size.width / 2, size.height / 2);
        c.scale(k);
        c.translate(-box.center.dx, -box.center.dy);
        s.paint(c, s.size, m.look.withFx(MotionFx.none), m.look.value(MotionTool.wink) > 0 ? .5 : .4);
      }, over: (c) => paintFx(c, size, m.look.fx, 1, .3, front: true));
      if (!mounted) return img.dispose();
      setState(() => _pics[m.name] = img);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  static ui.Image drawImage152(Size size, void Function(Canvas c) draw, {required void Function(Canvas c) over}) {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    c.clipRect(Offset.zero & size);
    c.save();
    draw(c);
    c.restore();
    over(c);
    final pic = rec.endRecording();
    try {
      return pic.toImageSync(size.width.round(), size.height.round());
    } finally {
      pic.dispose();
    }
  }

  void change(MotionLook next) => setState(() {
        look = next;
        _touched = true;
        _saved = false;
      });

  Future<void> save() async {
    if (look.isEmpty) return toast(context, 'Choose a mood or a move first.');
    final premium = context.read<PremiumService>();
    if ((look.usesPro || widget.proUsed) && !premium.isPremium) {
      await openPaywall(context, reason: 'Your live photo is ready. Save it with PRO.');
      if (!mounted || !premium.isPremium) return;
    }
    _ticker.stop();
    final done = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, isDismissible: false, enableDrag: false,
        builder: (_) => _ClipSheet(scene: scene!, look: look));
    if (!mounted) return;
    if (done == true) _saved = true;
    _ticker.start();
  }

  Future<void> _close() async {
    if (_touched && !_saved) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Leave this live photo?'),
          content: const Text('It has not been saved yet.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep Editing')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Leave')),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium, s = scene;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (done, _) => done ? null : _close(),
      child: Scaffold(
        backgroundColor: AppColors.panel,
        appBar: AppBar(
          leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _close),
          title: const Text('Live photo'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(onPressed: s == null ? null : save, child: const Text('Save')),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ColoredBox(
                color: AppColors.bg,
                child: SizedBox.expand(
                  child: s == null
                      ? Stack(alignment: Alignment.center, children: [
                          Opacity(opacity: .45, child: RawImage(image: widget.photo.image, fit: BoxFit.contain, width: double.infinity, height: double.infinity)),
                          const Column(mainAxisSize: MainAxisSize.min, children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 14),
                            Text('Bringing your photo to life…'),
                          ]),
                        ])
                      : Stack(alignment: Alignment.center, children: [
                          AspectRatio(
                            aspectRatio: s.size.aspectRatio,
                            child: RepaintBoundary(child: CustomPaint(painter: _MotionPainter(s, _hold ? const MotionLook({}) : look, _time))),
                          ),
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: GestureDetector(
                              onTapDown: (_) => setState(() => _hold = true),
                              onTapUp: (_) => setState(() => _hold = false),
                              onTapCancel: () => setState(() => _hold = false),
                              child: const Pill(Icons.pause, 'Hold for photo'),
                            ),
                          ),
                        ]),
                ),
              ),
            ),
            if (s != null) _panel(s, pro) else const SizedBox(height: 232),
          ]),
        ),
      ),
    );
  }

  Widget _panel(MotionScene s, bool pro) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 10),
        SizedBox(
          height: 160,
          child: switch (tab) {
            MotionTab.moods => Column(children: [
                SizedBox(
                  height: 112,
                  child: ScrollRow([
                    for (final m in _moods)
                      ChoiceTile(
                        label: m.name,
                        selected: look == m.look,
                        locked: !m.free && !pro,
                        onTap: () => change(m.look),
                        child: _pics[m.name] == null ? const SizedBox() : RawImage(image: _pics[m.name], fit: BoxFit.cover),
                      ),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Pick a mood, then fine-tune it in Moves and Effects.', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                ),
              ]),
            MotionTab.moves => Column(children: [
                SizedBox(
                  height: 84,
                  child: ScrollRow([
                    for (final t in MotionTool.values)
                      if (s.hasFaces || !t.needsFace)
                        DialTile(label: t.label, value: look.value(t), selected: _tool == t, locked: !t.free && !pro, onTap: () {
                          _tool = t;
                          // Chạm vào là thấy cử động ngay.
                          look.value(t) == 0 ? change(look.put(t, .7)) : setState(() {});
                        }),
                  ]),
                ),
                _slider(_tool.label, look.value(_tool), (v) => change(look.put(_tool, v))),
              ]),
            MotionTab.effects => Column(children: [
                SizedBox(
                  height: 112,
                  child: ScrollRow([
                    for (final f in MotionFx.values)
                      ChoiceTile(
                        label: f.label,
                        selected: look.fx == f,
                        locked: !f.free && !pro,
                        onTap: () => change(look.withFx(f)),
                        child: f == MotionFx.none
                            ? const Icon(Icons.block, color: AppColors.muted)
                            : ArtPicture('fx ${f.name}', (c, z) => fxArt(f, c, z)),
                      ),
                  ]),
                ),
                if (look.fx != MotionFx.none) _slider('Amount', look.fxAmount, (v) => change(look.withFx(look.fx, v))),
              ]),
          },
        ),
        const Divider(height: 1),
        SizedBox(
          height: 60,
          child: Row(children: [
            for (final t in MotionTab.values)
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => tab = t),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(t.icon, size: 22, color: tab == t ? AppColors.accent : Colors.white70),
                    const SizedBox(height: 3),
                    Text(t.label, style: TextStyle(fontSize: 11.5, color: tab == t ? AppColors.accent : AppColors.muted)),
                  ]),
                ),
              ),
          ]),
        ),
      ]);

  Widget _slider(String label, double value, ValueChanged<double> set) => Row(children: [
        Expanded(child: LabeledSlider(label: label, value: value * 100, max: 100, onChanged: (v) => set(v / 100))),
        SizedBox(width: 44, child: Text('${(value * 100).round()}', style: const TextStyle(fontSize: 13, color: AppColors.muted))),
      ]);
}

class _MotionPainter extends CustomPainter {
  _MotionPainter(this.scene, this.look, this.time) : super(repaint: time);
  final MotionScene scene;
  final MotionLook look;
  final ValueNotifier<double> time;
  @override
  void paint(Canvas canvas, Size size) => scene.paint(canvas, size, look, time.value);
  @override
  bool shouldRepaint(_MotionPainter old) => old.scene != scene || old.look != look;
}

/// Chọn độ dài, dựng video, rồi lưu hoặc chia sẻ.
class _ClipSheet extends StatefulWidget {
  const _ClipSheet({required this.scene, required this.look});
  final MotionScene scene;
  final MotionLook look;
  @override
  State<_ClipSheet> createState() => _ClipSheetState();
}

class _ClipSheetState extends State<_ClipSheet> {
  int _loops = 2;
  double? _progress;
  bool _stop = false, _done = false;

  /// Video đã dựng cho từng độ dài, để lưu xong bấm chia sẻ không phải chờ lần nữa.
  final _made = <int, String>{};

  Future<String?> _make() async {
    if (_made[_loops] != null) return _made[_loops];
    setState(() {
      _progress = 0;
      _stop = false;
    });
    final path = await ClipWriter.instance.export(widget.scene, widget.look,
        loops: _loops, cancelled: () => _stop || !mounted, onProgress: (p) => mounted ? setState(() => _progress = p) : null);
    if (path != null) _made[_loops] = path;
    return path;
  }

  Future<void> _run(BuildContext anchor, {required bool share}) async {
    try {
      final path = await _make();
      if (path == null || !mounted) return;
      if (share) {
        if (anchor.mounted) await sharePhotos(anchor, [path]);
        _done = true;
        return;
      }
      String? error;
      try {
        if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
          error = 'Allow access to Photos in Settings to save your video.';
        } else {
          await Gal.putVideo(path);
        }
      } on GalException catch (e) {
        error = e.type.message;
      }
      if (!mounted) return;
      toast(context, error ?? 'Saved to Photos.');
      if (error == null) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Clip: $e');
      if (mounted) toast(context, 'This live photo could not be saved. Please try again.');
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null, s = widget.scene.size;
    return PopScope(
      canPop: !busy,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: Text('Save live photo', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: busy ? null : () => Navigator.pop(context, _done)),
            ]),
            const SizedBox(height: 8),
            Text('A video that loops smoothly, ${s.width.round()}×${s.height.round()}. Ready for your story, chat or wallpaper.',
                style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              for (final n in const [1, 2, 4])
                ChoiceChip(
                    label: Text('${(n * MotionScene.seconds).round()} seconds'),
                    selected: _loops == n,
                    onSelected: busy ? null : (_) => setState(() => _loops = n)),
            ]),
            const SizedBox(height: 18),
            if (busy) ...[
              LinearProgressIndicator(value: _progress, minHeight: 6, borderRadius: BorderRadius.circular(3)),
              const SizedBox(height: 12),
              Text('Making your video… ${(_progress! * 100).round()}%', textAlign: TextAlign.center),
              TextButton(onPressed: () => _stop = true, child: const Text('Cancel')),
            ] else ...[
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                    onPressed: () => _run(context, share: false),
                    icon: const Icon(Icons.download),
                    label: const Text('Save to Photos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: Builder(
                    builder: (a) => OutlinedButton.icon(
                        onPressed: () => _run(a, share: true), icon: const Icon(Icons.ios_share), label: const Text('Share'))),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
