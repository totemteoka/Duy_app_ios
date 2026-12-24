import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../beauty/beauty_engine.dart';
import '../beauty/beauty_state.dart';
import '../engine/editor_controller.dart';
import '../engine/photo.dart';
import '../motion/motion_look.dart';
import '../services/premium_service.dart';
import '../services/vision.dart';
import '../theme.dart';
import '../widgets/art.dart';
import 'batch_screen.dart';
import 'beauty_screen.dart';
import 'camera_screen.dart';
import 'check_screen.dart';
import 'clip_screen.dart';
import 'editor_screen.dart';
import 'motion_screen.dart';
import 'paywall_screen.dart';
import 'scene_screen.dart';
import 'settings_screen.dart';
import 'video_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _picker = ImagePicker();
  bool _busy = false;

  Future<void> _guard(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } on PlatformException catch (e) {
      debugPrint('Picker error: $e');
      if (!mounted) return;
      toast(
          context,
          e.code.contains('denied') || e.code.contains('restricted')
              ? 'Allow camera access in Settings to take a photo.'
              : 'Could not open the photo.');
    } catch (e) {
      debugPrint('Open error: $e');
      if (mounted) toast(context, 'This photo could not be opened.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Chụp mới hoặc lấy ảnh có sẵn, rồi vào thẳng màn sửa.
  Future<void> _use(Widget Function(Photo p) screen, {ImageSource? from, Widget Function()? camera}) async {
    final source = from ?? await _askSource();
    if (source == null || !mounted) return;
    if (source == ImageSource.camera) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => camera?.call() ?? CameraScreen(plain: true, next: (p, _, _) => screen(p))));
      return;
    }
    await _guard(() async {
      final file = await _picker.pickImage(source: source, requestFullMetadata: false);
      if (file == null) return;
      final photo = await Photo.open(file.path);
      if (!mounted) return photo.dispose();
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen(photo)));
    });
  }

  Future<ImageSource?> _askSource() => showModalBottomSheet<ImageSource>(
        context: context,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(children: [
              for (final (source, icon, label) in const [
                (ImageSource.camera, Icons.photo_camera, 'Take a photo'),
                (ImageSource.gallery, Icons.photo_library, 'Choose a photo'),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.pop(c, source),
                      child: Ink(
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18)),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(icon, size: 34, color: AppColors.accent),
                          const SizedBox(height: 8),
                          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

  void _open({Tool tool = Tool.auto, Target? find}) => _use((p) => EditorScreen(photo: p, tool: tool, autoDetect: find));
  void _beauty({BeautyTab tab = BeautyTab.looks, BeautyLook? look, BeautyTool? tool, PhotoFilter? filter, ImageSource? from}) =>
      _use((p) => BeautyScreen(photo: p, tab: tab, look: look, tool: tool, filter: filter), from: from, camera: () => CameraScreen(
          look: look, filter: filter, next: tool == null && tab != BeautyTab.adjust
              ? null
              : (p, e, g) => BeautyScreen(photo: p, tab: tab, tool: tool, edit: e, grade: g)));
  void _scene(SceneTab tab) => _use((p) => SceneScreen(photo: p, tab: tab));

  void _motion(String mood) => _use((p) => MotionScreen(photo: p, mood: moods.firstWhere((m) => m.name == mood)));

  final _filterPics = <String, ui.Image>{};

  @override
  void initState() {
    super.initState();
    _filterPictures();
  }

  @override
  void dispose() {
    for (final i in _filterPics.values) {
      i.dispose();
    }
    super.dispose();
  }

  /// Ô bộ lọc dùng chính bộ lọc thật chạy trên tranh minh họa.
  Future<void> _filterPictures() async {
    try {
      final engine = await BeautyEngine.load();
      if (!mounted) return;
      const size = Size(220, 260);
      final art = drawImage(size, (c) => filterArt(c, size)), input = engine.prepare(art, const [], null);
      for (final f in photoFilters) {
        _filterPics[f.name] = drawImage(size, (c) => input.paint(c, size, PhotoLook(filter: f)));
      }
      input.dispose();
      art.dispose();
      setState(() {});
    } catch (e) {
      debugPrint('Filter pictures: $e');
    }
  }

  Future<void> _check() => _guard(() async {
        // iOS chỉ đưa vị trí và ngày chụp của ảnh khi xin đủ thông tin.
        final file = await _picker.pickImage(source: ImageSource.gallery, requestFullMetadata: true);
        if (file == null) return;
        final photo = await Photo.open(file.path);
        if (!mounted) return photo.dispose();
        Navigator.push(context, MaterialPageRoute(builder: (_) => CheckScreen(photo: photo, path: file.path)));
      });

  Future<void> _video(Widget Function(String path) screen) => _guard(() async {
        final file = await _picker.pickVideo(source: ImageSource.gallery);
        if (file == null || !mounted) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen(file.path)));
      });

  void _record(String look) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => CameraScreen(video: true, look: beautyLooks.firstWhere((l) => l.name == look))));

  Future<void> _batch() async {
    if (!context.read<PremiumService>().isPremium) {
      await openPaywall(context, reason: 'Censor up to $maxBatch photos at once with PRO.');
      if (!mounted || !context.read<PremiumService>().isPremium) return;
    }
    await _guard(() async {
      final files = await _picker.pickMultiImage(limit: maxBatch, requestFullMetadata: false);
      if (files.isEmpty || !mounted) return;
      final paths = [for (final f in files.take(maxBatch)) f.path];
      Navigator.push(context, MaterialPageRoute(builder: (_) => BatchScreen(paths: paths)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium;
    final retouch = [
      _Tool(Icons.auto_awesome, 'Looks', () => _beauty()),
      _Tool(Icons.blur_circular, 'Smooth skin', () => _beauty(tool: BeautyTool.smooth)),
      _Tool(Icons.healing, 'Blemishes', () => _beauty(tool: BeautyTool.spots), locked: !pro),
      _Tool(Icons.wb_sunny_outlined, 'Brighten', () => _beauty(tool: BeautyTool.bright)),
      _Tool(Icons.face_retouching_natural, 'Slim face', () => _beauty(tool: BeautyTool.slim), locked: !pro),
      _Tool(Icons.change_history, 'V-line', () => _beauty(tool: BeautyTool.jaw), locked: !pro),
      _Tool(Icons.remove_red_eye_outlined, 'Big eyes', () => _beauty(tool: BeautyTool.eyeSize), locked: !pro),
      _Tool(Icons.lens_blur, 'Lenses', () => _beauty(tool: BeautyTool.lens), locked: !pro),
      _Tool(Icons.favorite_border, 'Lipstick', () => _beauty(tool: BeautyTool.lipstick)),
      _Tool(Icons.sentiment_satisfied_alt, 'White teeth', () => _beauty(tool: BeautyTool.teeth)),
      _Tool(Icons.brush_outlined, 'Makeup', () => _beauty(tool: BeautyTool.blush), locked: !pro),
      _Tool(Icons.tune, 'Light & color', () => _beauty(tab: BeautyTab.adjust)),
    ];
    final privacy = [
      _Tool(Icons.visibility_off_outlined, 'Censor', () => _open()),
      _Tool(Icons.shield_outlined, 'Privacy Check', _check),
      _Tool(Icons.videocam_outlined, 'Blur a video', () => _video((p) => VideoScreen(path: p))),
      _Tool(Icons.face, 'Hide faces', () => _open(find: Target.faces)),
      _Tool(Icons.badge_outlined, 'Protect an ID', () => _open(tool: Tool.watermark)),
      _Tool(Icons.directions_car_outlined, 'License plates', () => _open(find: Target.plates), locked: !pro),
      _Tool(Icons.gesture, 'Blur by finger', () => _open(tool: Tool.brush)),
      _Tool(Icons.photo_library_outlined, 'Many photos', _batch, locked: !pro),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blur Pic Censor'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          // iPad: đặt giữa màn hình thay vì dồn hết lên trên.
          alignment: MediaQuery.sizeOf(context).width >= 600 ? const Alignment(0, -0.3) : Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              _hero(),
              const SizedBox(height: 14),
              const _Heading('One-tap looks'),
              _strip(150, [
                for (final l in beautyLooks)
                  _ArtCard(112, l.name, () => _beauty(look: l), painter: ArtPainter((c, s) => lookArt(l, c, s)), locked: !l.free && !pro),
              ]),
              const _Heading('Beauty videos'),
              _strip(150, [
                _ArtCard(164, 'Retouch a video', () => _video((p) => ClipScreen(path: p)), painter: ArtPainter((c, s) => clipArt('Fresh', false, c, s))),
                _ArtCard(164, 'Record with a look', () => _record('Fresh'), painter: ArtPainter((c, s) => clipArt('Natural', true, c, s))),
                for (final l in const ['Seoul', 'Glam'])
                  _ArtCard(112, '$l video', () => _video((p) => ClipScreen(path: p, look: beautyLooks.firstWhere((x) => x.name == l))),
                      painter: ArtPainter((c, s) => clipArt(l, false, c, s)), locked: !pro),
              ]),
              const _Heading('Live photos'),
              _strip(150, [
                for (final (mood, fx, tilt) in const [
                  ('Sweet smile', MotionFx.none, .10), ('Alive', MotionFx.none, .05), ('Glitter', MotionFx.sparkles, .05), ('In love', MotionFx.hearts, .10), //
                  ('Breeze', MotionFx.petals, .07), ('City night', MotionFx.bokeh, .05), ('Winter', MotionFx.snow, .05),
                ])
                  _ArtCard(124, mood, () => _motion(mood), painter: ArtPainter((c, s) => motionArt(fx, tilt, c, s)),
                      locked: !pro && !moods.firstWhere((m) => m.name == mood).free),
              ]),
              const _Heading('Background & people'),
              _strip(150, [
                _ArtCard(164, 'Change background', () => _scene(SceneTab.background), painter: const ArtPainter(swapArt)),
                _ArtCard(164, 'Remove people', () => _scene(SceneTab.remove), painter: const ArtPainter(removeArt), locked: !pro),
                _ArtCard(164, 'Add a person', () => _scene(SceneTab.add), painter: const ArtPainter(addArt), locked: !pro),
                _ArtCard(164, 'Portrait blur', () => _beauty(tab: BeautyTab.adjust), painter: const ArtPainter(studioArt)),
              ]),
              const _Heading('Filters'),
              _strip(124, [
                for (final f in photoFilters)
                  _ArtCard(98, f.name, () => _beauty(tab: BeautyTab.filters, filter: f), image: _filterPics[f.name], locked: !f.free && !pro),
              ]),
              const _Heading('Retouch'),
              ..._grid(retouch),
              const _Heading('Privacy'),
              ..._grid(privacy),
              const SizedBox(height: 14),
              if (!pro) _proCard(),
              const SizedBox(height: 18),
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.lock_outline, size: 16, color: AppColors.muted),
                SizedBox(width: 8),
                Flexible(
                  child: Text('Everything happens on your device. Nothing is ever uploaded.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  /// Hàng cuộn ngang, tràn ra sát mép màn hình.
  Widget _strip(double height, List<Widget> cards) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: cards.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) => cards[i],
        ),
      );

  static List<Widget> _grid(List<Widget> tiles) => [
        for (var i = 0; i < tiles.length; i += 4) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var j = i; j < i + 4; j++) ...[
              if (j > i) const SizedBox(width: 10),
              Expanded(child: j < tiles.length ? tiles[j] : const SizedBox()),
            ],
          ]),
        ],
      ];

  Widget _hero() => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.brand),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 190,
              child: Stack(fit: StackFit.expand, children: [
                const RepaintBoundary(child: CustomPaint(painter: ArtPainter(heroArt))),
                for (final (side, label) in const [(Alignment.topLeft, 'Before'), (Alignment.topRight, 'After')])
                  Align(
                    alignment: side,
                    child: Container(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)),
                      child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Row(children: [
                Expanded(child: _big(Icons.photo_camera, 'Take a Photo', () => _beauty(from: ImageSource.camera), solid: true)),
                const SizedBox(width: 12),
                Expanded(child: _big(Icons.photo_library, 'Choose a Photo', () => _beauty(from: ImageSource.gallery))),
              ]),
            ),
          ]),
        ),
      );

  Widget _big(IconData icon, String label, VoidCallback onTap, {bool solid = false}) => FilledButton(
        style: FilledButton.styleFrom(
            backgroundColor: solid ? Colors.white : Colors.white24, foregroundColor: solid ? const Color(0xFF7A1F47) : Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        onPressed: _busy ? null : onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 30),
          const SizedBox(height: 5),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _proCard() => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: const Icon(Icons.workspace_premium_outlined, color: AppColors.accent, size: 30),
          title: const Text('Blur Pic PRO', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('All looks, backgrounds, people tools and filters'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openPaywall(context),
        ),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 0, 12),
        child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      );
}

/// Thẻ có hình minh họa, tên nằm trên hình.
class _ArtCard extends StatelessWidget {
  const _ArtCard(this.width, this.label, this.onTap, {this.painter, this.image, this.locked = false});
  final double width;
  final String label;
  final VoidCallback onTap;
  final CustomPainter? painter;
  final ui.Image? image;
  final bool locked;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: width,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18)),
            child: Stack(fit: StackFit.expand, children: [
              if (painter != null) RepaintBoundary(child: CustomPaint(painter: painter)),
              if (image != null) RawImage(image: image, fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment(0, .2), end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]),
                ),
              ),
              Positioned(
                left: 10,
                right: 8,
                bottom: 9,
                child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, height: 1.15, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              if (locked) const Positioned(right: 8, top: 8, child: ProBadge()),
            ]),
          ),
        ),
      );
}

class _Tool extends StatelessWidget {
  const _Tool(this.icon, this.title, this.onTap, {this.locked = false});
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(children: [
          SizedBox(
            height: 62,
            width: double.infinity,
            child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
              DecoratedBox(
                decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18)),
                child: Icon(icon, color: AppColors.accent, size: 28),
              ),
              if (locked) const Positioned(right: 4, top: 4, child: ProBadge()),
            ]),
          ),
          const SizedBox(height: 6),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5)),
          const SizedBox(height: 4),
        ]),
      );
}
