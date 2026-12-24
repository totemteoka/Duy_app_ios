import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../beauty/beauty_engine.dart';
import '../beauty/beauty_state.dart';
import '../beauty/face_mesh.dart';
import '../engine/photo.dart';
import '../models/edit_state.dart';
import '../services/premium_service.dart';
import '../services/vision.dart';
import '../theme.dart';
import '../widgets/beauty_panel.dart';
import '../widgets/tiles.dart';
import 'export_sheet.dart';
import 'motion_screen.dart';
import 'paywall_screen.dart';
import 'scene_screen.dart';

export '../widgets/beauty_panel.dart' show BeautyTab;

/// Làm đẹp người trong ảnh và chỉnh nước ảnh. Dùng thử được hết, lưu phần PRO mới cần gói.
class BeautyScreen extends StatefulWidget {
  const BeautyScreen({super.key, required this.photo, this.tab = BeautyTab.looks, this.look, this.tool, this.filter, this.edit, this.grade, this.carried = false, this.proUsed = false});

  /// Mở lên là áp sẵn phong cách, bộ lọc hoặc chọn sẵn công cụ này.
  final BeautyLook? look;
  final BeautyTool? tool;
  final PhotoFilter? filter;

  /// Đúng những gì đang ngắm trên camera lúc bấm chụp.
  final FaceEdit? edit;
  final PhotoLook? grade;

  /// Ảnh đã được sửa ở màn khác, nên lưu được ngay; [proUsed] nếu ở đó có dùng phần PRO.
  final bool carried, proUsed;
  final Photo photo;
  final BeautyTab tab;
  @override
  State<BeautyScreen> createState() => BeautyScreenState();
}

class BeautyScreenState extends State<BeautyScreen> {
  static const _previewSide = 1440.0, _prefs = 'beauty_looks';

  BeautyEngine? _engine;
  late final ui.Image _source = scaleImage(widget.photo.image, _previewSide);
  List<BeautyFace> faces = const [];
  ui.Image? _people, _skinned, _shaped;
  GradeInput? _input;

  var state = const BeautyState();
  final _undo = <BeautyState>[], _redo = <BeautyState>[];
  bool _dragging = false, _before = false;
  late bool _saved = !widget.carried;
  String? _busy = 'Finding faces…';

  late final pick = PanelPick(widget.tab);
  BeautyTab get tab => pick.tab;

  /// Mặt đang chỉnh; null = mọi người trong ảnh.
  int? selected;
  final _mine = <BeautyLook>[];
  final _lookPics = <String, ui.Image>{}, _filterPics = <String, ui.Image>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input?.dispose();
    for (final i in [_people, _skinned, _shaped, _source, ..._lookPics.values, ..._filterPics.values]) {
      i?.dispose();
    }
    widget.photo.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _engine = await BeautyEngine.load();
      faces = await BeautyEngine.findFaces(widget.photo);
      final people = await Vision.instance.backgroundMask(widget.photo);
      if (!mounted) return people?.dispose();
      _people = people;
    } on VisionUnsupported {
      debugPrint('Beauty: no face mesh on this device');
    } catch (e) {
      debugPrint('Beauty: $e');
    }
    if (!mounted) return;
    if (_engine == null) {
      toast(context, 'Beauty tools are not available on this device.');
      return Navigator.pop(context);
    }
    if (faces.length == 1) selected = 0;
    if (faces.isEmpty) {
      if (tab.needsFace) pick.tab = BeautyTab.filters;
      toast(context, 'No clear face found. You can still use filters and light.');
    }
    setState(() => _busy = null);
    _rebuild(const BeautyState(), first: true);
    final tool = widget.tool;
    if (tool != null && faces.isNotEmpty) {
      setState(() => pick.choose(tool));
    }
    if (widget.look != null && faces.isNotEmpty) editFace((e) => e.withLook(widget.look));
    if (widget.filter != null) change(state.withPhoto(state.photo.withFilter(widget.filter)));
    if (widget.edit?.isEmpty == false && faces.isNotEmpty) editFace((_) => widget.edit!);
    if (widget.grade?.isEmpty == false) change(state.withPhoto(widget.grade!));
    final saved = (await SharedPreferences.getInstance()).getStringList(_prefs) ?? const [];
    if (!mounted) return;
    setState(() => _mine.addAll(saved.map(BeautyLook.decode).nonNulls));
    await _pictures();
  }

  /// Ô xem trước: chính khuôn mặt trong ảnh với từng phong cách, từng bộ lọc.
  Future<void> _pictures() async {
    if (faces.isNotEmpty) {
      for (final look in [...beautyLooks, ..._mine]) {
        _lookPicture(look);
        await Future<void>.delayed(const Duration(milliseconds: 16)); // nhường cho thao tác của người dùng
        if (!mounted) return;
      }
    }
    await filterPictures(_engine!, _source, faces, _people,
        alive: () => mounted, put: (name, img) => setState(() => _filterPics[name] = img));
  }

  void _lookPicture(BeautyLook look) => setState(() {
        _lookPics.remove(look.name)?.dispose();
        _lookPics[look.name] = lookPicture(_engine!, _source, faces.first, look);
      });

  // ---- Sửa ----

  static bool _sameFaces(BeautyState a, BeautyState b, int n, bool Function(BeautyTool) which) {
    for (var i = 0; i < n; i++) {
      final x = a.face(i), y = b.face(i);
      if (identical(x, y)) continue;
      for (final t in BeautyTool.values.where(which)) {
        if (x.value(t) != y.value(t) || (t.colors.isNotEmpty && x.color(t) != y.color(t))) return false;
      }
    }
    return true;
  }

  static bool _isSkin(BeautyTool t) =>
      t.group == BeautyGroup.skin || t == BeautyTool.teeth || t == BeautyTool.eyeBright;

  /// Chỉ làm lại những bước có thay đổi.
  void _rebuild(BeautyState next, {bool first = false}) {
    final engine = _engine!;
    final skin = first || !_sameFaces(state, next, faces.length, _isSkin);
    final shape = skin || !_sameFaces(state, next, faces.length, (t) => !_isSkin(t));
    state = next;
    if (skin) {
      final old = _skinned;
      _skinned = engine.skin(_source, faces, next, _people);
      old?.dispose();
    }
    if (shape) {
      final old = _shaped, oldInput = _input;
      _shaped = engine.shape(_skinned!, faces, next);
      _input = engine.prepare(_shaped!, faces, _people);
      oldInput?.dispose();
      old?.dispose();
    }
    if (mounted) setState(() {});
  }

  void change(BeautyState next, {bool live = false}) {
    if (!_dragging) {
      _undo.add(state);
      if (_undo.length > 60) _undo.removeAt(0);
      _redo.clear();
    }
    _dragging = live;
    _saved = false;
    _rebuild(next);
  }

  void _step(List<BeautyState> from, List<BeautyState> to) {
    if (from.isEmpty) return;
    to.add(state);
    _dragging = false;
    _rebuild(from.removeLast());
  }

  FaceEdit get edit => state.face(selected ?? 0);

  void editFace(FaceEdit Function(FaceEdit e) f, {bool live = false}) {
    var next = state;
    for (final i in selected == null ? [for (var i = 0; i < faces.length; i++) i] : [selected!]) {
      next = next.withFace(i, f(next.face(i)));
    }
    change(next, live: live);
  }

  Future<void> save() async {
    final premium = context.read<PremiumService>();
    if ((widget.proUsed || state.usesPro) && !premium.isPremium) {
      await openPaywall(context, reason: 'Your new look is ready. Save it with PRO.');
      if (!mounted || !premium.isPremium) return;
    }
    setState(() => _busy = 'Finishing your photo…');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    Photo? out;
    try {
      out = Photo(_engine!.render(widget.photo.image, faces, state, _people));
      if (!mounted) return;
      setState(() => _busy = null);
      if (await showExportSheet(context, out, const EditState())) _saved = true;
    } catch (e) {
      debugPrint('Beauty save: $e');
      if (mounted) {
        setState(() => _busy = null);
        toast(context, 'This photo could not be saved. Please try again.');
      }
    } finally {
      out?.dispose();
    }
  }

  Future<void> _saveLook() async {
    final premium = context.read<PremiumService>();
    final set = edit.flatten();
    if (set.isEmpty) return toast(context, 'Change something first, then save it as your style.');
    if (!premium.isPremium) {
      await openPaywall(context, reason: 'Save your own styles and reuse them with PRO.');
      if (!mounted || !premium.isPremium) return;
    }
    final name = await showDialog<String>(context: context, builder: (_) => const _NameDialog());
    if (name == null || !mounted) return;
    final taken = {for (final l in [...beautyLooks, ..._mine]) l.name};
    var unique = name;
    for (var i = 2; taken.contains(unique); i++) {
      unique = '$name $i';
    }
    final look = BeautyLook(unique, BeautyLook.mineSwatch(set), set, mine: true);
    setState(() => _mine.insert(0, look));
    await _store();
    if (!mounted) return;
    toast(context, 'Saved. Find it at the start of Looks.');
    _lookPicture(look);
  }

  Future<void> _store() async =>
      (await SharedPreferences.getInstance()).setStringList(_prefs, [for (final l in _mine) l.encode()]);

  Future<void> _forget(BeautyLook l) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete "${l.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _mine.remove(l);
      _lookPics.remove(l.name)?.dispose();
    });
    await _store();
  }

  /// Mang ảnh đã làm đẹp sang màn khác: thay nền, xóa người, hoặc ảnh động.
  Future<void> _toScene({bool motion = false}) async {
    setState(() => _busy = 'One moment…');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    if (!mounted) return;
    final out = Photo(_engine!.render(widget.photo.image, faces, state, _people));
    final carried = widget.carried || !state.isEmpty, pro = widget.proUsed || state.usesPro;
    if (motion) {
      // Mở chồng lên: xem ảnh động xong quay lại vẫn còn nguyên chỗ đang sửa.
      setState(() => _busy = null);
      Navigator.push(context, MaterialPageRoute(builder: (_) => MotionScreen(photo: out, proUsed: pro)));
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => SceneScreen(photo: out, carried: carried, proUsed: pro)));
  }

  Future<void> _close() async {
    if (!_saved && (widget.carried || !state.isEmpty)) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your new look has not been saved.'),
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
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _close),
            title: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo), onPressed: _undo.isEmpty ? null : () => _step(_undo, _redo)),
              IconButton(tooltip: 'Redo', icon: const Icon(Icons.redo), onPressed: _redo.isEmpty ? null : () => _step(_redo, _undo)),
              IconButton(tooltip: 'Background & people', icon: const Icon(Icons.wallpaper), onPressed: _busy == null ? _toScene : null),
              IconButton(tooltip: 'Live photo', icon: const Icon(Icons.animation), onPressed: _busy == null ? () => _toScene(motion: true) : null),
            ]),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                    onPressed: _busy == null && (widget.carried || !state.isEmpty) ? save : null, child: const Text('Save')),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(children: [
              Expanded(child: _stage()),
              Container(
                width: double.infinity,
                color: AppColors.panel,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: IgnorePointer(ignoring: _busy != null, child: _panel()),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _stage() => Stack(fit: StackFit.expand, children: [
        InteractiveViewer(
          maxScale: 6,
          child: Center(
            child: AspectRatio(
              aspectRatio: _source.width / _source.height,
              child: LayoutBuilder(
                builder: (_, box) => Stack(fit: StackFit.expand, children: [
                  if (_input == null || _before)
                    RawImage(image: _source, fit: BoxFit.fill, filterQuality: FilterQuality.medium)
                  else
                    CustomPaint(painter: _Result(_input!, state.photo)),
                  if (faces.length > 1 && tab.needsFace && !_before)
                    for (final (i, f) in faces.indexed) _faceMark(i, f, box.biggest),
                ]),
              ),
            ),
          ),
        ),
        if (_input != null && !state.isEmpty)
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

  Widget _faceMark(int i, BeautyFace f, Size box) {
    final g = f.at(box);
    final on = selected == null || selected == i;
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: g.center, width: g.unit * 1.25, height: g.unit * 1.6),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => selected = selected == i ? null : i),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(g.unit * .3),
            border: Border.all(color: on ? AppColors.accent : Colors.white38, width: on ? 1.5 : 1),
          ),
        ),
      ),
    );
  }

  Widget _panel() => BeautyPanel(
        pick: pick,
        onPick: () => setState(() {}),
        ready: _input != null,
        note: faces.length < 2
            ? null
            : selected == null ? 'Editing everyone. Tap a face to edit one person.' : 'Editing one person. Tap again for everyone.',
        edit: edit,
        photo: state.photo,
        onFace: (f, live) => editFace(f, live: live),
        onPhoto: (p, live) => change(state.withPhoto(p), live: live),
        onEnd: () => _dragging = false,
        noFace: faces.isEmpty ? 'No clear face in this photo.' : null,
        hasPeople: _people != null,
        spotlight: faces.isNotEmpty,
        mine: _mine,
        lookPics: _lookPics,
        filterPics: _filterPics,
        onSaveLook: _saveLook,
        onForget: _forget,
      );
}

class _Result extends CustomPainter {
  _Result(this.input, this.look);
  final GradeInput input;
  final PhotoLook look;
  @override
  void paint(Canvas canvas, Size size) => input.paint(canvas, size, look);
  @override
  bool shouldRepaint(_Result old) => old.input != input || old.look != look;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _text = TextEditingController(text: 'My style');
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final t = _text.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Name your style'),
        content: TextField(controller: _text, autofocus: true, maxLength: 16, onSubmitted: (_) => _done()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _done, child: const Text('Save')),
        ],
      );
}
