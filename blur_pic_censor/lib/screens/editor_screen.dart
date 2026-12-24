import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../engine/editor_controller.dart';
import '../engine/photo.dart';
import '../models/edit_state.dart';
import '../services/premium_service.dart';
import '../services/vision.dart';
import '../theme.dart';
import '../widgets/editor_canvas.dart';
import '../widgets/effect_panel.dart';
import 'crop_screen.dart';
import 'export_sheet.dart';
import 'paywall_screen.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen(
      {super.key, required this.photo, this.initial = const EditState(), this.tool = Tool.auto,
      this.autoDetect, this.cover = const [], this.returnState = false});
  final Photo photo;
  final EditState initial;
  final Tool tool;

  /// Tìm và che loại này ngay khi mở.
  final Target? autoDetect;

  /// Các vùng đã tìm sẵn, che ngay khi mở.
  final List<Detection> cover;

  /// Mở từ màn nhiều ảnh: nút chính là "Done" và trả [EditState] về thay vì lưu file.
  final bool returnState;

  @override
  State<EditorScreen> createState() => EditorScreenState();
}

class EditorScreenState extends State<EditorScreen> {
  late final controller = EditorController(widget.photo, initial: widget.initial, tool: widget.tool);
  EditState? _saved; // bản đã lưu gần nhất, để khỏi hỏi lại khi thoát
  bool _comparing = false;
  String? _working;

  EditorController get _c => controller;

  @override
  void initState() {
    super.initState();
    _saved = widget.initial;
    if (widget.cover.isNotEmpty) controller.coverAll(widget.cover);
    if (widget.autoDetect case final t?) WidgetsBinding.instance.addPostFrameCallback((_) => _detect(t));
  }

  @override
  void dispose() {
    _c.dispose();
    widget.photo.dispose();
    super.dispose();
  }

  Future<bool> _requirePro(String reason) async {
    final p = context.read<PremiumService>();
    if (!p.isPremium) await openPaywall(context, reason: reason);
    return mounted && p.isPremium;
  }

  Future<T?> _busy<T>(String label, Future<T> Function() work) async {
    if (_working != null) return null;
    setState(() => _working = label);
    try {
      return await work();
    } on VisionUnsupported {
      if (mounted) toast(context, 'This feature is not available on this device.');
    } catch (e) {
      debugPrint('$label failed: $e');
      if (mounted) toast(context, 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _working = null);
    }
    return null;
  }

  Future<void> _detect(Target t) async {
    if (t.isPro && !await _requirePro('Find and hide text, numbers and codes automatically with PRO.')) return;
    final found = await _busy('Looking for ${t.many}…', () => Vision.instance.detect(widget.photo, {t}));
    if (found == null || !mounted) return;
    final n = _c.addDetections(found);
    toast(
        context,
        found.isEmpty
            ? 'No ${t.many} found. Use Brush or Shape to cover areas by hand.'
            : n == 0
                ? 'All ${t.many} found are already covered.'
                : '$n ${n == 1 ? t.one : t.many} covered. Tap one to change it, and check nothing was missed.');
  }

  Future<void> _setFocus(FocusKind? k) async {
    if (k == FocusKind.subject && widget.photo.backgroundMask == null) {
      if (!await _requirePro('Blur the background behind people automatically with PRO.')) return;
      final mask = await _busy('Finding the subject…', () async {
        final m = await Vision.instance.backgroundMask(widget.photo);
        if (m == null && mounted) toast(context, 'No clear subject found. Try Circle instead.');
        return m;
      });
      if (mask == null) return;
      if (!mounted) return mask.dispose();
      widget.photo.backgroundMask = mask;
    }
    _c.setFocus(k);
  }

  Future<void> _crop() async {
    final r = await Navigator.push<EditState>(
        context, MaterialPageRoute(builder: (_) => CropScreen(photo: widget.photo, state: _c.state)));
    if (r != null) _c.apply(r);
  }

  Future<void> _finish() async {
    if (widget.returnState) return Navigator.pop(context, _c.state);
    final state = _c.state;
    final saved = await showExportSheet(context, widget.photo, state);
    if (saved) _saved = state;
  }

  Future<void> _close() async {
    if (!identical(_c.state, _saved)) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your edits to this photo have not been saved.'),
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

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final canvas = Stack(fit: StackFit.expand, children: [
              EditorCanvas(controller: _c, showOriginal: _comparing),
              if (_working != null) _busyOverlay(),
            ]);
            return Scaffold(
              appBar: _bar(),
              body: SafeArea(
                child: Column(children: [
                  Expanded(child: canvas),
                  Container(
                    width: double.infinity,
                    color: AppColors.panel,
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          // Chiều cao cố định để ảnh không nhảy khi đổi công cụ.
                          SizedBox(
                              height: math.min(256, MediaQuery.sizeOf(context).height * 0.3),
                              child: SingleChildScrollView(child: Center(child: _panel()))),
                          _tabs(),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      );

  AppBar _bar() => AppBar(
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _close),
        titleSpacing: 0,
        title: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo), onPressed: _c.canUndo ? _c.undo : null),
          IconButton(tooltip: 'Redo', icon: const Icon(Icons.redo), onPressed: _c.canRedo ? _c.redo : null),
          Listener(
            onPointerDown: (_) => setState(() => _comparing = true),
            onPointerUp: (_) => setState(() => _comparing = false),
            onPointerCancel: (_) => setState(() => _comparing = false),
            child: IconButton(
                tooltip: 'Hold to see the original',
                icon: Icon(Icons.compare, color: _comparing ? AppColors.accent : null),
                onPressed: () {}),
          ),
          IconButton(tooltip: 'Crop & rotate', icon: const Icon(Icons.crop_rotate), onPressed: _crop),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
                onPressed: _working == null ? _finish : null, child: Text(widget.returnState ? 'Done' : 'Save')),
          ),
        ],
      );

  Widget _busyOverlay() => ColoredBox(
        color: Colors.black45,
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                const SizedBox(width: 14),
                Text(_working!),
              ]),
            ),
          ),
        ),
      );

  static const _tools = {
    Tool.auto: (Icons.auto_fix_high, 'Auto'),
    Tool.brush: (Icons.brush, 'Brush'),
    Tool.shape: (Icons.interests, 'Shape'),
    Tool.background: (Icons.filter_center_focus, 'Focus'),
    Tool.sticker: (Icons.emoji_emotions_outlined, 'Stickers'),
    Tool.watermark: (Icons.branding_watermark_outlined, 'Mark'),
  };

  Widget _tabs() => Row(children: [
        for (final e in _tools.entries)
          Expanded(
            child: InkWell(
              onTap: () => _c.tool = e.key,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(e.value.$1, color: _c.tool == e.key ? AppColors.accent : Colors.white70),
                  const SizedBox(height: 3),
                  Text(e.value.$2,
                      style: TextStyle(fontSize: 11, color: _c.tool == e.key ? AppColors.accent : AppColors.muted)),
                ]),
              ),
            ),
          ),
      ]);

  Widget _fx() => EffectPanel(
      value: _c.activeFx, onChanged: (v, live) => _c.setFx(v, live: live), onChangeEnd: _c.endLive);

  Widget _soft() => LabeledSlider(
      label: 'Soft edge', value: _currentSoftness, onChanged: _c.setSoftness, onChangeEnd: _c.endLive);

  double get _currentSoftness {
    final s = _c.selected;
    return s is ShapeItem ? s.softness : _c.softness;
  }

  Widget _hint(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
      child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.muted)));

  Widget _panel() {
    final pro = context.watch<PremiumService>().isPremium;
    final selected = _c.selected;
    final shapes = _c.state.items.whereType<ShapeItem>().length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: switch (_c.tool) {
        Tool.auto => [
            ScrollRow([
              for (final (t, icon) in const [
                (Target.faces, Icons.face),
                (Target.numbers, Icons.pin_outlined),
                (Target.plates, Icons.directions_car_outlined),
                (Target.text, Icons.text_fields),
                (Target.codes, Icons.qr_code_2),
              ])
                PickTile(icon: icon, label: t.label, locked: t.isPro && !pro, onTap: () => _detect(t)),
            ]),
            const SizedBox(height: 8),
            if (_c.faceCount > 0) ...[_faceCovers(), const SizedBox(height: 8)],
            if (_c.selectedFaceEmoji case final s?)
              ScrollRow([
                for (final e in EditorController.faceEmojis)
                  InkWell(
                      onTap: () => _c.apply(_c.state.replace(s.copyWith(text: e))),
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(e, style: const TextStyle(fontSize: 32)))),
              ])
            else
              _fx(),
            if (shapes > 1)
              TextButton.icon(
                  onPressed: _c.fxToAllShapes,
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text('Use this effect on all $shapes areas'))
            else if (!_c.activeFx.kind.destroysContent)
              _hint('For card numbers and passwords, Solid is the safest choice.'),
          ],
        Tool.brush => [
            ScrollRow([
              for (final (m, icon, label) in const [
                (BrushMode.paint, Icons.brush, 'Brush'),
                (BrushMode.lasso, Icons.gesture, 'Lasso'),
                (BrushMode.erase, Icons.auto_fix_normal, 'Eraser'),
              ])
                PickTile(
                    icon: icon,
                    label: label,
                    selected: _c.brushMode == m,
                    onTap: () => _c.touch(() => _c.brushMode = m)),
            ]),
            const SizedBox(height: 4),
            if (_c.brushMode != BrushMode.lasso)
              LabeledSlider(
                  label: 'Size', value: _c.brushSize, min: 6, max: 120,
                  onChanged: (v) => _c.touch(() => _c.brushSize = v)),
            if (_c.brushMode != BrushMode.erase) _fx(),
            _soft(),
            _hint('Pinch with two fingers to zoom in for small details.'),
          ],
        Tool.shape => [
            ScrollRow([
              for (final (k, icon, label) in const [
                (ShapeKind.oval, Icons.circle_outlined, 'Oval'),
                (ShapeKind.rect, Icons.crop_square, 'Box'),
                (ShapeKind.heart, Icons.favorite_border, 'Heart'),
              ])
                PickTile(
                    icon: icon,
                    label: label,
                    selected: (selected is ShapeItem ? selected.kind : _c.shapeKind) == k,
                    onTap: () => _c.setShapeKind(k)),
            ]),
            const SizedBox(height: 8),
            _fx(),
            _soft(),
            _hint(selected == null ? 'Drag on the photo to add a shape.' : 'Drag to move. Use the corners to rotate and resize.'),
          ],
        Tool.background => _focusPanel(pro),
        Tool.sticker => _stickerPanel(pro),
        Tool.watermark => _markPanel(pro),
      }),
    );
  }

  List<Widget> _focusPanel(bool pro) {
    final f = _c.state.focus;
    return [
      ScrollRow([
        PickTile(icon: Icons.block, label: 'None', selected: f == null, onTap: () => _setFocus(null)),
        PickTile(
            icon: Icons.person_outline, label: 'Auto', locked: !pro,
            selected: f?.kind == FocusKind.subject, onTap: () => _setFocus(FocusKind.subject)),
        PickTile(
            icon: Icons.radio_button_checked, label: 'Circle',
            selected: f?.kind == FocusKind.circle, onTap: () => _setFocus(FocusKind.circle)),
        PickTile(
            icon: Icons.vertical_distribute, label: 'Band',
            selected: f?.kind == FocusKind.band, onTap: () => _setFocus(FocusKind.band)),
        PickTile(
            icon: Icons.fullscreen, label: 'Whole photo',
            selected: f?.kind == FocusKind.full, onTap: () => _setFocus(FocusKind.full)),
      ]),
      const SizedBox(height: 8),
      if (f == null)
        _hint('Blur the background and keep one part of the photo sharp.')
      else ...[
        _fx(),
        if (f.kind == FocusKind.circle || f.kind == FocusKind.band)
          LabeledSlider(
            label: 'Size',
            value: f.radius / _c.state.content(widget.photo.size).longestSide,
            min: 0.03,
            max: 0.6,
            onChanged: (v) => _c.applyLive(_c.state
                .withFocus(f.copyWith(radius: v * _c.state.content(widget.photo.size).longestSide))),
            onChangeEnd: _c.endLive,
          )
        else if (f.kind == FocusKind.full)
          _hint('Use the Eraser in Brush to bring parts back.'),
      ],
    ];
  }

  Widget _faceCovers() => Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
        for (final (k, label) in const [
          (FaceCover.area, 'Effect'), (FaceCover.emoji, 'Emoji'), (FaceCover.eyes, 'Eye bar'),
        ])
          ChoiceChip(label: Text(label), selected: _c.faceCover == k, onSelected: (_) => _c.setFaceCover(k)),
        if (_c.faceCount > 1)
          ActionChip(avatar: const Icon(Icons.person, size: 18), label: const Text('Show main person'), onPressed: _c.showMainFace),
      ]);

  // ---- Dấu mờ ----

  static const _marks = ['COPY', 'DO NOT COPY', 'Rental application only', 'Bank verification only', 'Job application only', 'Travel booking only'];
  static const _freeMarks = 2;
  bool _dated = false;

  static String get _today {
    final d = DateTime.now();
    return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
  }

  String _bare(String t) => t.endsWith(' · $_today') ? t.substring(0, t.length - _today.length - 3) : t;

  void _mark(String text) {
    final t = _dated ? '$text · $_today' : text;
    _c.setMark(_c.state.mark?.copyWith(text: t) ?? Watermark(t));
  }

  Future<void> _ownMark(bool pro) async {
    if (!pro && !await _requirePro('Write your own watermark with PRO.')) return;
    if (!mounted) return;
    final text = await showDialog<String>(context: context, builder: (_) => const _TextDialog(hint: 'e.g. Only for Green Homes'));
    if (text != null && text.trim().isNotEmpty) _mark(text.trim());
  }

  List<Widget> _markPanel(bool pro) {
    final m = _c.state.mark;
    return [
      ScrollRow([
        ChoiceChip(label: const Text('None'), selected: m == null, onSelected: (_) => _c.setMark(null)),
        for (final (i, t) in _marks.indexed)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: ChoiceChip(
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(t),
                if (!pro && i >= _freeMarks) ...[const SizedBox(width: 6), const ProBadge()],
              ]),
              selected: m != null && _bare(m.text) == t,
              onSelected: (_) async {
                if (!pro && i >= _freeMarks && !await _requirePro('Say exactly what a copy is for with PRO.')) return;
                _mark(t);
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: ActionChip(
              avatar: const Icon(Icons.edit, size: 16), label: const Text('Your text'), onPressed: () => _ownMark(pro)),
        ),
      ]),
      if (m == null)
        _hint('Cover a copy of an ID or document with repeated text, so it cannot be used for anything else.')
      else ...[
        LabeledSlider(
            label: 'Size', value: m.size, min: 0.025, max: 0.12,
            onChanged: (v) => _c.setMark(m.copyWith(size: v), live: true), onChangeEnd: _c.endLive),
        LabeledSlider(
            label: 'Opacity', value: m.opacity, min: 0.1, max: 0.9,
            onChanged: (v) => _c.setMark(m.copyWith(opacity: v), live: true), onChangeEnd: _c.endLive),
        Row(children: [
          const SizedBox(width: 12),
          FilterChip(
            label: const Text('Date'),
            selected: m.text.endsWith(_today),
            onSelected: (v) {
              _dated = v;
              _mark(_bare(m.text));
            },
          ),
          Expanded(child: ColorRow(value: m.color, onChanged: (c) => _c.setMark(m.copyWith(color: c)))),
        ]),
      ],
    ];
  }

  // ---- Nhãn dán ----

  static const _emojis = [
    '😎', '😂', '🥰', '😜', '🤖', '👻', '🐶', '🐱', '🐼', '🦊', '🐸', '🐵', '🐻', '🐰', '🐯', '🦁', //
    '🥳', '🤩', '😇', '🤠', '🥸', '🤡', '👽', '💀', '🎃', '🎅', '🙈', '🤫', '🤐', '🕶️', '🎭', '🌸', //
    '🌻', '⭐️', '❤️', '🔥', '⚡️', '💯', '👑', '🚫',
  ];
  static const _stamps = [
    'CENSORED', 'PRIVATE', 'TOP SECRET', 'CONFIDENTIAL', 'SOLD', 'SAMPLE', 'DRAFT', 'VOID', 'NO PHOTOS', 'CLASSIFIED', //
    'SPOILER', 'FOR SALE',
  ];
  static const _freeEmojis = 8;
  Color _stickerColor = const Color(0xFFE53950);

  Future<void> _sticker(String text, StickerStyle style, {required bool locked}) async {
    if (locked && !await _requirePro('All stickers, stamps and custom text are part of PRO.')) return;
    _c.addSticker(text, style, _stickerColor);
  }

  Future<void> _customText(bool pro) async {
    if (!pro && !await _requirePro('Add your own text and watermark with PRO.')) return;
    if (!mounted) return;
    final text = await showDialog<String>(context: context, builder: (_) => const _TextDialog());
    if (text != null && text.trim().isNotEmpty) _c.addSticker(text.trim(), StickerStyle.label, _stickerColor);
  }

  List<Widget> _stickerPanel(bool pro) {
    final s = _c.selected;
    return [
      ScrollRow([
        for (final (i, e) in _emojis.indexed)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _sticker(e, StickerStyle.emoji, locked: !pro && i >= _freeEmojis),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
              child: Opacity(
                  opacity: !pro && i >= _freeEmojis ? 0.45 : 1,
                  child: Text(e, style: const TextStyle(fontSize: 32))),
            ),
          ),
      ]),
      const SizedBox(height: 6),
      ScrollRow([
        ActionChip(
            avatar: const Icon(Icons.add, size: 18), label: const Text('Your text'), onPressed: () => _customText(pro)),
        for (final (i, t) in _stamps.indexed)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: ActionChip(
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                if (!pro && i > 0) ...[const SizedBox(width: 6), const ProBadge()],
              ]),
              onPressed: () => _sticker(t, StickerStyle.stamp, locked: !pro && i > 0),
            ),
          ),
      ]),
      const SizedBox(height: 6),
      ColorRow(
        value: s is StickerItem ? s.color : _stickerColor,
        onChanged: (c) {
          setState(() => _stickerColor = c);
          if (s is StickerItem) _c.apply(_c.state.replace(s.copyWith(color: c)));
        },
      ),
    ];
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({this.hint = 'e.g. @yourname'});
  final String hint;
  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Your text'),
        content: TextField(
            controller: _text,
            autofocus: true,
            maxLength: 40,
            decoration: InputDecoration(hintText: widget.hint),
            onSubmitted: (v) => Navigator.pop(context, v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, _text.text), child: const Text('Add')),
        ],
      );
}
