import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../beauty/beauty_engine.dart' show drawImage, scaleImage;
import '../engine/photo.dart';
import '../models/edit_state.dart';
import '../scene/backdrops.dart';
import '../scene/people.dart';
import '../scene/scene.dart';
import '../services/premium_service.dart';
import '../services/vision.dart';
import '../theme.dart';
import '../widgets/effect_panel.dart';
import '../widgets/tiles.dart';
import 'beauty_screen.dart';
import 'export_sheet.dart';
import 'paywall_screen.dart';

enum SceneTab {
  background('Background', Icons.wallpaper),
  remove('Remove', Icons.person_remove_outlined),
  add('Add person', Icons.person_add_alt_1_outlined),
  edges('Edges', Icons.gesture);

  const SceneTab(this.label, this.icon);
  final String label;
  final IconData icon;
  bool get brush => this == remove || this == edges;
}

/// Thay nền, xóa người thừa, ghép thêm người. Tất cả chạy trên máy.
class SceneScreen extends StatefulWidget {
  const SceneScreen({super.key, required this.photo, this.tab = SceneTab.background, this.carried = false, this.proUsed = false});
  final Photo photo;
  final SceneTab tab;

  /// Ảnh đã được sửa ở màn khác, nên lưu được ngay; [proUsed] nếu ở đó có dùng phần PRO.
  final bool carried, proUsed;
  @override
  State<SceneScreen> createState() => SceneScreenState();
}

class SceneScreenState extends State<SceneScreen> {
  final _picker = ImagePicker();
  SceneEngine? _engine;
  SceneState? state;
  final _undo = <SceneState>[], _redo = <SceneState>[];
  final _owned = <Object>{};
  final _thumbs = <String, ui.Image>{};
  bool _live = false, _before = false, _addBrush = false;
  late bool _saved = !widget.carried;
  String? _busy = 'Finding people…';
  late SceneTab tab = widget.tab;
  final picked = <int>{};
  final strokes = <Stroke>[];
  double _brush = .045;
  int? _extra;
  var _nextId = 1;

  // Phóng to khung nhìn ở các mục dùng cọ.
  double _zoom = 1, _zoom0 = 1;
  Offset _pan = Offset.zero, _grab = Offset.zero;
  Pose? _pose0;
  Size _stage = Size.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final o in _owned) {
      if (o is SceneBase) o.dispose();
      if (o is ui.Image) o.dispose();
      if (o is Cut) o.image.dispose();
    }
    for (final i in _thumbs.values) {
      i.dispose();
    }
    widget.photo.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _engine = await SceneEngine.load();
      final base = await _engine!.open(sceneSource(widget.photo.image));
      if (!mounted) return base.dispose();
      _owned.add(base);
      state = SceneState(base);
      if (!base.hasPeople) {
        if (tab == SceneTab.background) tab = SceneTab.remove;
        toast(context, 'No clear person found. You can still wipe out things you do not want.');
      }
      setState(() => _busy = null);
      await _pictures();
    } on VisionUnsupported {
      _fail();
    } catch (e) {
      debugPrint('Scene: $e');
      _fail();
    }
  }

  void _fail() {
    if (!mounted) return;
    toast(context, 'This tool is not available on this device.');
    Navigator.pop(context);
  }

  Future<void> _pictures() async {
    const size = Size(152, 164);
    for (final b in backdrops) {
      final img = drawImage(size, (c) => b.paint(c, size));
      if (!mounted) return img.dispose();
      setState(() => _thumbs[b.name] = img);
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  }

  // ---- Lịch sử ----

  void change(SceneState next, {bool live = false}) {
    final step = !_live;
    if (step) {
      _undo.add(state!);
      _redo.clear();
    }
    _live = live;
    _saved = false;
    setState(() => state = next);
    if (step) _trim(); // sau khi đã nhận ảnh mới, nếu không nó bị dọn mất
  }

  /// Mỗi lần xóa người sinh ra một tấm ảnh mới, nên chỉ giữ vài tấm gần nhất.
  void _trim() {
    Set<SceneBase> bases() => {for (final s in [..._undo, ..._redo, state!]) s.base};
    while (_undo.length > 60 || (bases().length > 5 && _undo.isNotEmpty)) {
      _undo.removeAt(0);
    }
    final keep = bases();
    for (final o in _owned.whereType<SceneBase>().toList()) {
      if (keep.contains(o)) continue;
      _owned.remove(o);
      o.dispose();
    }
  }

  void _step(List<SceneState> from, List<SceneState> to) {
    if (from.isEmpty) return;
    to.add(state!);
    _live = false;
    setState(() {
      state = from.removeLast();
      picked.clear();
      strokes.clear();
      if (state!.extras.every((e) => e.id != _extra)) _extra = state!.extras.lastOrNull?.id;
    });
  }

  Future<T?> _work<T>(String label, Future<T> Function() job, String failed) async {
    setState(() => _busy = label);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    try {
      return await job();
    } catch (e) {
      debugPrint('Scene: $e');
      if (mounted) toast(context, failed);
      return null;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  // ---- Việc chính ----

  Future<void> _setBack(SceneState next) async {
    final tone = next.replaced && next.back != BackKind.clear ? await _engine!.measureBack(next) : null;
    if (mounted) change(next.copyWith(back: next.back, tone: tone));
  }

  Future<Photo?> _pick() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, requestFullMetadata: false);
    return file == null ? null : await Photo.open(file.path);
  }

  Future<void> _ownBack() async {
    final photo = await _work('Opening photo…', _pick, 'This photo could not be opened.');
    if (photo == null) return;
    final img = scaleImage(photo.image, 3072);
    photo.dispose();
    if (!mounted) return img.dispose();
    _owned.add(img);
    await _setBack(state!.copyWith(back: BackKind.photo, photo: img));
  }

  Future<void> erase({Set<int>? ids}) async {
    final s = state!, who = ids ?? {...picked};
    if (who.isEmpty && strokes.isEmpty) return;
    final base = await _work('Filling in the background…', () => _engine!.erase(s.base, who, [...strokes]), 'Could not remove that. Please try again.');
    if (base == null) return;
    if (!mounted) return base.dispose();
    _owned.add(base);
    picked.clear();
    strokes.clear();
    change(s.copyWith(base: base, erased: true));
  }

  Future<void> _retouch() async {
    final s = state!, list = [...strokes];
    final base = await _work('Updating the outline…', () => _engine!.retouch(s.base, list), 'Could not update the outline.');
    if (base == null) return;
    if (!mounted) return base.dispose();
    _owned.add(base);
    strokes.clear();
    change(s.copyWith(base: base));
  }

  Future<void> addPerson() async {
    final other = await _work('Cutting out the person…', () async {
      final photo = await _pick();
      if (photo == null) return null;
      try {
        return await _engine!.open(scaleImage(photo.image, 2560));
      } finally {
        photo.dispose();
      }
    }, 'This photo could not be opened.');
    if (other == null) return;
    try {
      if (!mounted) return;
      if (!other.hasPeople) return toast(context, 'No clear person in that photo. Try another one.');
      Set<int>? ids;
      if (other.map.people.length > 1) {
        ids = await _choosePeople(other);
        if (ids == null || !mounted) return;
      }
      final cut = await _engine!.cutOut(other, ids);
      if (!mounted) return cut.image.dispose();
      _owned.add(cut);
      final s = state!, e = Extra(_nextId++, cut, placeExtra(cut, s.base, s.extras.length));
      _extra = e.id;
      change(s.copyWith(extras: [...s.extras, e]));
    } finally {
      other.dispose();
    }
  }

  Future<Set<int>?> _choosePeople(SceneBase b) async {
    final faces = <(int, ui.Image)>[];
    for (final p in b.map.people.take(8)) {
      final f = p.face ?? p.box, r = Rect.fromLTRB(f.left * b.image.width, f.top * b.image.height, f.right * b.image.width, f.bottom * b.image.height);
      final src = Rect.fromCenter(center: r.center, width: r.longestSide * 1.5, height: r.longestSide * 1.5);
      faces.add((p.id, drawImage(const Size(160, 160), (c) => c.drawImageRect(b.image, src, const Rect.fromLTWH(0, 0, 160, 160), Paint()..filterQuality = FilterQuality.medium))));
    }
    final ids = await showModalBottomSheet<Set<int>>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Who do you want to add?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          SizedBox(
            height: 116,
            child: ScrollRow([
              for (final (id, img) in faces)
                ChoiceTile(label: 'This person', selected: false, onTap: () => Navigator.pop(c, {id}), child: RawImage(image: img, fit: BoxFit.cover)),
              ChoiceTile(label: 'Everyone', selected: false, onTap: () => Navigator.pop(c, {for (final p in b.map.people) p.id}),
                  child: const Icon(Icons.groups_outlined, color: AppColors.accent)),
            ]),
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
    for (final (_, i) in faces) {
      i.dispose();
    }
    return ids;
  }

  bool get _proUsed => widget.proUsed || state!.usesPro;
  bool get _canSave => state != null && _busy == null && (widget.carried || !state!.isEmpty);

  Future<void> save() async {
    final premium = context.read<PremiumService>();
    if (_proUsed && !premium.isPremium) {
      await openPaywall(context, reason: 'Your new photo is ready. Save it with PRO.');
      if (!mounted || !premium.isPremium) return;
    }
    final out = await _work('Finishing your photo…', () async => Photo(_engine!.render(state!)), 'This photo could not be saved. Please try again.');
    if (out == null) return;
    try {
      if (!mounted) return;
      if (await showExportSheet(context, out, const EditState(), transparent: state!.back == BackKind.clear)) _saved = true;
    } finally {
      out.dispose();
    }
  }

  void _toBeauty() {
    final out = Photo(_engine!.render(state!)), carried = widget.carried || !state!.isEmpty, pro = _proUsed;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => BeautyScreen(photo: out, carried: carried, proUsed: pro)));
  }

  Future<void> _close() async {
    if (!_saved && (widget.carried || !(state?.isEmpty ?? true))) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your new photo has not been saved.'),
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

  // ---- Chạm ----

  Extra? get extra => state?.extras.where((e) => e.id == _extra).firstOrNull;

  /// Từ điểm chạm sang tọa độ trên ảnh (px của khung xem).
  Offset _local(Offset p) => (p - _stage.center(Offset.zero) - _pan) / _zoom + _stage.center(Offset.zero);

  void _start(ScaleStartDetails d) {
    _grab = d.localFocalPoint;
    _zoom0 = _zoom;
    final s = state!;
    _pose0 = tab == SceneTab.add ? extra?.pose : tab == SceneTab.background && s.replaced ? s.subject : null;
    if (tab.brush && d.pointerCount == 1) {
      final at = _local(d.localFocalPoint);
      setState(() => strokes.add(Stroke([at / _stage.width], _brush / _zoom, add: _addBrush)));
    }
  }

  void _move(ScaleUpdateDetails d) {
    final s = state!;
    if (tab.brush) {
      if (d.pointerCount > 1) {
        // Hai ngón: phóng to để quét chính xác. Bỏ chấm cọ do ngón đầu để lại.
        setState(() {
          if (strokes.isNotEmpty && strokes.last.points.length < 4) strokes.removeLast();
          _zoom = (_zoom0 * d.scale).clamp(1.0, 6.0);
          final room = Offset(_stage.width, _stage.height) * ((_zoom - 1) / 2);
          final p = _pan + d.focalPointDelta;
          _pan = Offset(p.dx.clamp(-room.dx, room.dx), p.dy.clamp(-room.dy, room.dy));
        });
      } else if (strokes.isNotEmpty) {
        setState(() => strokes.last.points.add(_local(d.localFocalPoint) / _stage.width));
      }
      return;
    }
    final p = _pose0;
    if (p == null) return;
    final delta = d.localFocalPoint - _grab;
    final next = p.copyWith(
        center: Offset((p.center.dx + delta.dx / _stage.width).clamp(-.3, 1.3), (p.center.dy + delta.dy / _stage.height).clamp(-.3, 1.5)),
        scale: (p.scale * d.scale).clamp(.08, 4.0), angle: p.angle + d.rotation);
    if (tab == SceneTab.add) {
      change(s.withExtra(extra!.copyWith(pose: next)), live: true);
    } else {
      change(s.copyWith(subject: next), live: true);
    }
  }

  void _tap(TapUpDetails d) {
    final at = _local(d.localPosition), n = Offset(at.dx / _stage.width, at.dy / _stage.height);
    if (tab == SceneTab.add) {
      for (final e in state!.extras.reversed) {
        final h = _stage.height * e.pose.scale;
        final q = at - Offset(e.pose.center.dx * _stage.width, e.pose.center.dy * _stage.height);
        if (q.dx.abs() < h * e.cut.aspect / 2 && q.dy.abs() < h / 2) return setState(() => _extra = e.id);
      }
    } else if (tab == SceneTab.remove) {
      final m = state!.base.map;
      final x = (n.dx * m.w).floor().clamp(0, m.w - 1), y = (n.dy * m.h).floor().clamp(0, m.h - 1);
      final id = m.labels[y * m.w + x];
      setState(() {
        strokes.removeWhere((s) => s.points.length < 2); // chấm do cú chạm này để lại
        if (id != 0 && !picked.remove(id)) picked.add(id);
      });
    }
  }

  // ---- Giao diện ----

  void _go(SceneTab t) => setState(() {
        tab = t;
        picked.clear();
        strokes.clear();
        _zoom = 1;
        _pan = Offset.zero;
        if (t == SceneTab.add && extra == null) _extra = state!.extras.lastOrNull?.id;
      });

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _close),
            title: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo), onPressed: _undo.isEmpty || _busy != null ? null : () => _step(_undo, _redo)),
              IconButton(tooltip: 'Redo', icon: const Icon(Icons.redo), onPressed: _redo.isEmpty || _busy != null ? null : () => _step(_redo, _undo)),
              // Nền trong suốt không mang sang màn làm đẹp được.
              IconButton(
                  tooltip: 'Beautify',
                  icon: const Icon(Icons.auto_awesome),
                  onPressed: _busy != null || state == null || state!.back == BackKind.clear ? null : _toBeauty),
            ]),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(onPressed: _canSave ? save : null, child: const Text('Save')),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(children: [
              Expanded(child: _view()),
              Container(
                width: double.infinity,
                color: AppColors.panel,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: IgnorePointer(ignoring: _busy != null || state == null, child: _panel()),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _view() {
    final s = state;
    return Stack(fit: StackFit.expand, children: [
      if (s == null)
        Center(child: RawImage(image: widget.photo.image, fit: BoxFit.contain))
      else
        ClipRect(
          child: Center(
            child: AspectRatio(
              aspectRatio: s.base.size.aspectRatio,
              child: LayoutBuilder(builder: (_, box) {
                _stage = box.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: _busy != null ? null : _start,
                  onScaleUpdate: _busy != null ? null : _move,
                  onScaleEnd: (_) => _live = false,
                  onTapUp: _busy != null ? null : _tap,
                  child: Transform(
                    transform: Matrix4.identity()
                      ..translateByDouble(_pan.dx + _stage.width / 2, _pan.dy + _stage.height / 2, 0, 1)
                      ..scaleByDouble(_zoom, _zoom, 1, 1)
                      ..translateByDouble(-_stage.width / 2, -_stage.height / 2, 0, 1),
                    child: _before
                        ? RawImage(image: widget.photo.image, fit: BoxFit.fill)
                        : CustomPaint(
                            isComplex: true,
                            painter: _ScenePainter(_engine!, s, tab: tab, picked: {...picked}, strokes: strokes, marks: strokes.fold(0, (n, k) => n + k.points.length + 1), selected: extra)),
                  ),
                );
              }),
            ),
          ),
        ),
      if (s != null && !s.isEmpty)
        Positioned(
          right: 12,
          bottom: 12,
          child: Listener(
            onPointerDown: (_) => setState(() => _before = true),
            onPointerUp: (_) => setState(() => _before = false),
            onPointerCancel: (_) => setState(() => _before = false),
            child: const Pill(Icons.compare, 'Hold to compare'),
          ),
        ),
      if (_busy != null)
        ColoredBox(
          color: Colors.black45,
          child: Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 14),
                  Text(_busy!),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _panel() {
    final pro = context.watch<PremiumService>().isPremium, s = state;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      SizedBox(
        height: 196,
        child: s == null
            ? null
            : switch (tab) {
                SceneTab.background => _background(s, pro),
                SceneTab.remove => _remove(s, pro),
                SceneTab.add => _add(s, pro),
                SceneTab.edges => _edges(s),
              },
      ),
      const Divider(height: 1),
      SizedBox(
        height: 60,
        child: Row(children: [
          for (final t in SceneTab.values)
            Expanded(
              child: InkWell(
                onTap: () => _go(t),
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
  }

  static Widget _note(String t) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      );

  Widget _slide(String label, double v, SceneState Function(double v) next, {bool signed = false}) => LabeledSlider(
        label: label,
        value: v,
        min: signed ? -1 : 0,
        onChanged: (x) => change(next(signed && x.abs() < .04 ? 0 : x), live: true),
        onChangeEnd: () => _live = false,
      );

  static const _colors = [
    Color(0xFFFFFFFF), Color(0xFFF2EDE7), Color(0xFFBFC3CA), Color(0xFF1B1B1F), Color(0xFFD9312B), Color(0xFF2C6BD6), //
    Color(0xFFFFC1CF), Color(0xFFFFD84D), Color(0xFF9AD8B8), Color(0xFFBFA7F2),
  ];

  Widget _background(SceneState s, bool pro) {
    if (!s.base.hasPeople) return Center(child: _note('No clear person in this photo, so the background cannot be changed. Use Edges to paint over what you want to keep.'));
    return Column(children: [
      SizedBox(
        height: 112,
        child: ScrollRow([
          ChoiceTile(label: 'Original', selected: s.back == BackKind.original, onTap: () => _setBack(s.copyWith(back: BackKind.original)),
              child: const Icon(Icons.block, color: AppColors.muted)),
          ChoiceTile(label: 'Blur', selected: s.back == BackKind.blur, onTap: () => _setBack(s.copyWith(back: BackKind.blur)),
              child: const Icon(Icons.blur_on, size: 34, color: Colors.white)),
          ChoiceTile(label: 'My photo', selected: s.back == BackKind.photo, locked: !pro, onTap: _ownBack,
              child: const Icon(Icons.add_photo_alternate_outlined, color: AppColors.accent)),
          ChoiceTile(label: 'None', selected: s.back == BackKind.clear, locked: !pro, onTap: () => _setBack(s.copyWith(back: BackKind.clear)),
              child: const Icon(Icons.grid_on, color: Colors.white54)),
          for (final b in backdrops)
            ChoiceTile(label: b.name, selected: s.back == BackKind.scene && s.scene == b, locked: !b.free && !pro,
                onTap: () => _setBack(s.copyWith(back: BackKind.scene, scene: b)),
                child: _thumbs[b.name] == null ? const SizedBox() : RawImage(image: _thumbs[b.name], fit: BoxFit.cover)),
        ]),
      ),
      if (s.back == BackKind.blur)
        _slide('Blur', s.blur, (v) => s.copyWith(blur: v))
      else if (s.replaced && s.back != BackKind.clear)
        _slide('Match light', s.match, (v) => s.copyWith(match: v))
      else
        const SizedBox(height: 40),
      SizedBox(
        height: 44,
        child: ScrollRow([
          for (final c in _colors)
            GestureDetector(
              onTap: () => _setBack(s.copyWith(back: BackKind.color, color: c)),
              child: Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: s.back == BackKind.color && s.color == c ? AppColors.accent : Colors.white30, width: s.back == BackKind.color && s.color == c ? 3 : 1),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }

  Widget _brushSize() => LabeledSlider(label: 'Brush size', value: _brush, min: .012, max: .12, onChanged: (v) => setState(() => _brush = v));

  Widget _remove(SceneState s, bool pro) {
    final people = s.base.map.people, ready = picked.isNotEmpty || strokes.isNotEmpty;
    return Column(children: [
      _note(people.length > 1
          ? 'Tap a person, or wipe over anything you want gone. Pinch to zoom.'
          : 'Wipe over anything you want gone. Pinch to zoom.'),
      _brushSize(),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          if (people.length > 1 && !ready)
            Expanded(
              child: OutlinedButton.icon(
                  onPressed: () => erase(ids: {for (final p in people.skip(1)) p.id}),
                  icon: const Icon(Icons.group_remove_outlined),
                  label: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Flexible(child: Text('Keep only the main person')),
                    if (!pro) ...[const SizedBox(width: 6), const ProBadge()],
                  ])),
            )
          else ...[
            Expanded(
              child: OutlinedButton(
                  onPressed: ready
                      ? () => setState(() {
                            picked.clear();
                            strokes.clear();
                          })
                      : null,
                  child: const Text('Clear')),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                  onPressed: ready ? erase : null,
                  icon: const Icon(Icons.auto_fix_high),
                  label: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Remove'),
                    if (!pro) ...[const SizedBox(width: 6), const ProBadge()],
                  ])),
            ),
          ],
        ]),
      ),
    ]);
  }

  Widget _add(SceneState s, bool pro) {
    final e = extra;
    void set(Extra next) => change(s.withExtra(next));
    return Column(children: [
      SizedBox(
        height: 74,
        child: ScrollRow([
          PickTile(icon: Icons.person_add_alt_1, label: 'Add', locked: !pro, onTap: addPerson),
          if (e != null) ...[
            PickTile(icon: Icons.flip, label: 'Flip', onTap: () => set(e.copyWith(pose: e.pose.copyWith(flip: !e.pose.flip)))),
            PickTile(icon: e.behind ? Icons.flip_to_back : Icons.flip_to_front, label: e.behind ? 'Behind' : 'In front', selected: e.behind,
                onTap: () => set(e.copyWith(behind: !e.behind))),
            PickTile(icon: Icons.straighten, label: 'Straighten', onTap: () => set(e.copyWith(pose: e.pose.copyWith(angle: 0)))),
            PickTile(icon: Icons.delete_outline, label: 'Delete', onTap: () {
              change(s.copyWith(extras: [for (final x in s.extras) if (x.id != e.id) x]));
              setState(() => _extra = state!.extras.lastOrNull?.id);
            }),
          ],
        ]),
      ),
      if (e == null)
        Expanded(child: Center(child: _note('Pick a photo and the person in it is cut out for you. Then drag, pinch and turn them into place.')))
      else ...[
        _slide('Brightness', e.pose.light, (v) => s.withExtra(e.copyWith(pose: e.pose.copyWith(light: v))), signed: true),
        _slide('Warmth', e.pose.warm, (v) => s.withExtra(e.copyWith(pose: e.pose.copyWith(warm: v))), signed: true),
        _slide('Shadow', e.shadow, (v) => s.withExtra(e.copyWith(shadow: v))),
      ],
    ]);
  }

  Widget _edges(SceneState s) => Column(children: [
        SizedBox(
          height: 66,
          child: ScrollRow([
            PickTile(icon: Icons.remove_circle_outline, label: 'Cut away', selected: !_addBrush, onTap: () => setState(() => _addBrush = false)),
            PickTile(icon: Icons.add_circle_outline, label: 'Bring back', selected: _addBrush, onTap: () => setState(() => _addBrush = true)),
            PickTile(icon: Icons.check, label: 'Apply', onTap: strokes.isEmpty ? null : _retouch),
          ]),
        ),
        _brushSize(),
        _slide('Edge', s.edge, (v) => s.copyWith(edge: v), signed: true),
        _note('Fix the outline of the person, then press Apply.'),
      ]);
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.engine, this.state, {required this.tab, required this.picked, required this.strokes, required this.marks, this.selected});
  final SceneEngine engine;
  final SceneState state;
  final SceneTab tab;
  final Set<int> picked;
  final List<Stroke> strokes;
  final int marks;
  final Extra? selected;

  @override
  void paint(Canvas c, Size size) {
    c.clipRect(Offset.zero & size);
    // Mục Edges: tô hồng phần đang được coi là người trên ảnh gốc.
    final s = tab == SceneTab.edges ? SceneState(state.base) : state;
    engine.paint(c, size, s, checker: true);
    if (tab == SceneTab.edges) {
      final cut = engine.subjectCut(state.base, state.edge);
      c.drawImageRect(cut, Rect.fromLTWH(0, 0, cut.width.toDouble(), cut.height.toDouble()), Offset.zero & size,
          Paint()..colorFilter = const ColorFilter.mode(Color(0x66FF4F7E), BlendMode.srcIn)..filterQuality = FilterQuality.medium);
    }
    if (tab == SceneTab.remove) {
      for (final p in state.base.map.people) {
        final on = picked.contains(p.id);
        final r = RRect.fromRectAndRadius(Rect.fromLTRB(p.box.left * size.width, p.box.top * size.height, p.box.right * size.width, p.box.bottom * size.height).deflate(2), const Radius.circular(16));
        if (on) c.drawRRect(r, Paint()..color = const Color(0x66FF4F7E));
        if (on || state.base.map.people.length > 1) {
          c.drawRRect(r, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = on ? 2.5 : 1.2
            ..color = on ? AppColors.accent : Colors.white70);
        }
      }
    }
    for (final k in strokes) {
      final path = Path()..moveTo(k.points.first.dx * size.width, k.points.first.dy * size.width);
      for (final q in k.points) {
        path.lineTo(q.dx * size.width + .01, q.dy * size.width);
      }
      c.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = k.radius * size.width * 2
        ..color = k.add ? const Color(0x8840E0A0) : const Color(0x88FF4F7E));
    }
    final e = selected;
    if (tab == SceneTab.add && e != null) {
      final h = size.height * e.pose.scale;
      c.save();
      c.translate(e.pose.center.dx * size.width, e.pose.center.dy * size.height);
      c.rotate(e.pose.angle);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: h * e.cut.aspect, height: h), const Radius.circular(10)),
          Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = AppColors.accent);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_ScenePainter o) =>
      o.state != state || o.tab != tab || o.marks != marks || o.selected != selected || o.picked.length != picked.length || !o.picked.containsAll(picked);
}
