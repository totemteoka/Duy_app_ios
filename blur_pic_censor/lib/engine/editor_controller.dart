import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/edit_state.dart';
import '../services/vision.dart';
import 'photo.dart';
import 'renderer.dart';

enum Tool { auto, brush, shape, background, sticker, watermark }

/// Cách che các khuôn mặt tự tìm được.
enum FaceCover { area, emoji, eyes }

enum BrushMode { paint, lasso, erase }

enum _Grab { none, stroke, newShape, move, resize, rotate, focus }

/// Trạng thái màn sửa ảnh: lịch sử Undo, công cụ đang chọn và xử lý ngón tay.
class EditorController extends ChangeNotifier {
  EditorController(this.photo, {EditState initial = const EditState(), this._tool = Tool.auto})
      : _state = initial {
    photo.effects.inUse = () => _state.effects;
    photo.effects.ensure({fx});
  }

  final Photo photo;
  EditState _state;
  EditState get state => _state;

  final _undo = <EditState>[];
  final _redo = <EditState>[];
  static const _maxUndo = 100;
  EditState? _before; // trạng thái trước một thao tác kéo đang diễn ra

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Tool _tool;
  Tool get tool => _tool;
  set tool(Tool t) {
    _tool = t;
    _selected = null;
    notifyListeners();
  }

  BrushMode brushMode = BrushMode.paint;
  ShapeKind shapeKind = ShapeKind.oval;

  /// Bề rộng cọ, tính theo điểm trên màn hình nên phóng to ảnh thì tô được chi tiết nhỏ hơn.
  double brushSize = 36;
  // Để thấp: viền càng mềm thì chữ ở mép nét càng dễ đọc lại.
  double softness = 0.15;
  EffectSpec fx = const EffectSpec(EffectKind.blur);

  int? _selected;
  EditItem? get selected => _state.items.where((i) => i.id == _selected).firstOrNull;

  /// Nét đang vẽ dở, và vị trí ngón tay để hiện kính lúp.
  EditItem? draft;
  Offset? finger;

  void touch(VoidCallback change) {
    change();
    notifyListeners();
  }

  // ---- Lịch sử ----

  void apply(EditState s) {
    if (identical(s, _state)) return;
    _push(_state);
    _state = s;
    notifyListeners();
  }

  /// Đổi liên tục khi kéo; cả lần kéo chỉ tính là một bước Undo, chốt bằng [endLive].
  void applyLive(EditState s) {
    _before ??= _state;
    _state = s;
    notifyListeners();
  }

  void endLive() {
    final b = _before;
    _before = null;
    if (b != null && !identical(b, _state)) _push(b);
    notifyListeners();
  }

  void _push(EditState s) {
    _undo.add(s);
    if (_undo.length > _maxUndo) _undo.removeAt(0);
    _redo.clear();
  }

  void undo() => _travel(_undo, _redo);
  void redo() => _travel(_redo, _undo);
  void _travel(List<EditState> from, List<EditState> to) {
    if (from.isEmpty) return;
    to.add(_state);
    _state = from.removeLast();
    _selected = null;
    notifyListeners();
  }

  // ---- Hiệu ứng ----

  /// Hiệu ứng mà bảng điều khiển đang sửa: của vật đang chọn, của nền, hoặc của công cụ.
  EffectSpec get activeFx {
    final s = selected;
    if (s is ShapeItem) return s.fx;
    if (_tool == Tool.background && _state.focus != null) return _state.focus!.fx;
    return fx;
  }

  void setFx(EffectSpec v, {bool live = false}) {
    fx = v;
    final s = selected;
    EditState? next;
    if (s is ShapeItem) {
      next = _state.replace(s.copyWith(fx: v));
    } else if (_tool == Tool.background && _state.focus != null) {
      next = _state.withFocus(_state.focus!.copyWith(fx: v));
    }
    if (next == null) {
      photo.effects.ensure({v});
      notifyListeners();
    } else {
      live ? applyLive(next) : apply(next);
    }
  }

  /// Dùng hiệu ứng hiện tại cho mọi hình che (tiện khi vừa tự tìm nhiều mặt).
  void fxToAllShapes() {
    final v = activeFx;
    apply(_state.withItems([for (final i in _state.items) i is ShapeItem ? i.copyWith(fx: v) : i]));
  }

  void setSoftness(double v) {
    softness = v;
    final s = selected;
    if (s is ShapeItem) {
      applyLive(_state.replace(s.copyWith(softness: v)));
    } else {
      notifyListeners();
    }
  }

  void setShapeKind(ShapeKind k) {
    shapeKind = k;
    final s = selected;
    if (s is ShapeItem) {
      apply(_state.replace(s.copyWith(kind: k)));
    } else {
      notifyListeners();
    }
  }

  // ---- Thêm / bớt ----

  /// Thêm hình che cho các vùng tìm được, bỏ qua chỗ đã che rồi. Trả về số vùng mới.
  int addDetections(List<Detection> found) {
    final fresh = [
      for (final d in found)
        if (d.target != Target.faces || !_coveredFaces.any((f) => _sameFace(f, d))) d,
    ];
    final faces = faceCover == FaceCover.area ? const <Detection>[] : fresh.where((d) => d.target == Target.faces).toList();
    final add = newShapes(fresh.where((d) => !faces.contains(d)).toList(), _state, photo.size, fx, onAdd: (d, s) {
      if (d.target == Target.faces) _faceOf[s.id] = d;
    });
    if (add.isNotEmpty) {
      // Thanh độ mạnh theo mức vừa dùng, để "áp cho tất cả" không vô tình làm yếu đi.
      fx = fx.copyWith(level: add.map((s) => s.fx.level).reduce(math.max));
    }
    final all = [...add, for (final d in faces) _cover(d)];
    if (all.isNotEmpty) apply(_state.withItems([..._state.items, ...all]));
    return all.length;
  }

  // ---- Mặt ----

  FaceCover faceCover = FaceCover.area;

  /// Vật che nào đang che khuôn mặt nào. Giữ cả vật đã xóa để Undo xong vẫn đổi kiểu được.
  final _faceOf = <int, Detection>{};

  Iterable<Detection> get _coveredFaces =>
      _state.items.where((i) => _faceOf.containsKey(i.id)).map((i) => _faceOf[i.id]!);
  int get faceCount => _coveredFaces.length;

  static Offset _mid(Detection d) => (d.corners[0] + d.corners[2]) / 2;
  static double _area(Detection d) =>
      (d.corners[2] - d.corners[0]).dx.abs() * (d.corners[2] - d.corners[0]).dy.abs();
  static bool _sameFace(Detection a, Detection b) =>
      (_mid(a) - _mid(b)).distance < (a.corners[1] - a.corners[0]).distance / 2;

  static const faceEmojis = ['😎', '🥳', '🤩', '😺', '🐶', '🐼', '🦊', '🐸', '🐵', '🤖', '👻', '🌻'];
  int _emoji = 0;

  EditItem _cover(Detection d) {
    final item = switch (faceCover) {
      FaceCover.area => shapeFor(d, _state, photo.size, fx),
      FaceCover.emoji => emojiFor(d, _state, photo.size, faceEmojis[_emoji++ % faceEmojis.length]),
      FaceCover.eyes => eyeBarFor(d, _state, photo.size),
    };
    _faceOf[item.id] = d;
    return item;
  }

  /// Che sẵn những gì màn Privacy Check đã chọn: chữ và mã dùng màu đặc, mặt dùng làm mờ.
  void coverAll(List<Detection> found) {
    final usual = fx;
    fx = const EffectSpec(EffectKind.solid);
    addDetections(found.where((d) => d.target != Target.faces).toList());
    fx = usual;
    addDetections(found.where((d) => d.target == Target.faces).toList());
  }

  /// Emoji đang chọn mà đang che một khuôn mặt, để đổi emoji ngay tại chỗ.
  StickerItem? get selectedFaceEmoji {
    final s = selected;
    return s is StickerItem && _faceOf.containsKey(s.id) ? s : null;
  }

  void setMark(Watermark? m, {bool live = false}) =>
      live ? applyLive(_state.withMark(m)) : apply(_state.withMark(m));

  /// Đổi kiểu che của mọi khuôn mặt đang che.
  void setFaceCover(FaceCover c) {
    faceCover = c;
    _selected = null;
    if (faceCount == 0) return notifyListeners();
    apply(_state.withItems([
      for (final i in _state.items) _faceOf.containsKey(i.id) ? _cover(_faceOf[i.id]!) : i,
    ]));
  }

  /// Bỏ che khuôn mặt to nhất (thường là nhân vật chính), vẫn che những người còn lại.
  void showMainFace() {
    final ids = _state.items.where((i) => _faceOf.containsKey(i.id)).toList();
    if (ids.length < 2) return;
    ids.sort((a, b) => _area(_faceOf[b.id]!).compareTo(_area(_faceOf[a.id]!)));
    _selected = null;
    apply(_state.remove(ids.first.id));
  }

  static List<ShapeItem> newShapes(List<Detection> found, EditState s, Size source, EffectSpec fx,
      {void Function(Detection, ShapeItem)? onAdd}) {
    final old = s.items.whereType<ShapeItem>().toList();
    final out = <ShapeItem>[];
    for (final d in found) {
      final n = shapeFor(d, s, source, fx);
      if (old.any((o) => o.hit(n.center) && o.size.longestSide >= n.size.longestSide * 0.8)) continue;
      out.add(n);
      onAdd?.call(d, n);
    }
    return out;
  }

  void setFocus(FocusKind? kind) {
    if (kind == null) return apply(_state.withFocus(null));
    final r = _state.content(photo.size);
    final old = _state.focus;
    apply(_state.withFocus(old?.copyWith(kind: kind) ??
        FocusFx(kind: kind, fx: fx, center: r.center, radius: r.shortestSide * 0.3)));
  }

  void addSticker(String text, StickerStyle style, Color color) {
    final r = _state.content(photo.size);
    final width = r.shortestSide * (style == StickerStyle.emoji ? 0.25 : 0.55);
    final s = StickerItem(EditItem.newId(),
        center: r.center, size: stickerSize(text, style, width), text: text, style: style, color: color);
    apply(_state.add(s));
    _selected = s.id;
    notifyListeners();
  }

  void deleteSelected() {
    final id = _selected;
    if (id == null) return;
    _selected = null;
    apply(_state.remove(id));
  }

  void rotateCw() => apply(_state.rotatedCw(photo.size));
  void flip() => apply(_state.flippedH(photo.size));

  // ---- Ngón tay (tọa độ ảnh; [scale] = số điểm màn hình trên một điểm ảnh) ----

  _Grab _grab = _Grab.none;
  Offset _start = Offset.zero;
  BoxItem? _origin;
  FocusFx? _focusOrigin;

  static const handleRadius = 26.0;

  /// Vị trí 3 nút quanh vật đang chọn: xóa, xoay, đổi cỡ.
  static List<Offset> handles(BoxItem b) => [b.corners[0], b.corners[1], b.corners[2]];

  int? _handleAt(Offset p, double scale) {
    final s = selected;
    if (s is! BoxItem) return null;
    final h = handles(s);
    int? best;
    var gap = handleRadius / scale;
    // Duyệt ngược để khi hình quá nhỏ, các nút chồng nhau thì ưu tiên nút đổi cỡ.
    for (var i = h.length - 1; i >= 0; i--) {
      final d = (h[i] - p).distance;
      if (d < gap) {
        gap = d;
        best = i;
      }
    }
    return best;
  }

  BoxItem? _boxAt(Offset p, double scale) {
    final slop = 8 / scale;
    final boxes = _state.items.whereType<BoxItem>().toList();
    // Nhãn dán vẽ trên cùng nên được chọn trước.
    return boxes.reversed.whereType<StickerItem>().where((b) => b.hit(p, slop: slop)).firstOrNull ??
        boxes.reversed.whereType<ShapeItem>().where((b) => b.hit(p, slop: slop)).firstOrNull;
  }

  void tap(Offset p, double scale) {
    if (_tool == Tool.brush) {
      if (brushMode == BrushMode.lasso) return;
      apply(_state.add(_stroke([p], scale)));
      return;
    }
    if (_handleAt(p, scale) == 0) return deleteSelected();
    final hit = _boxAt(p, scale);
    if (hit != null) {
      _selected = hit.id;
    } else if (_selected != null) {
      _selected = null;
    } else if (_tool == Tool.shape && _inside(p)) {
      final side = _state.content(photo.size).shortestSide * 0.25;
      final s = _shape(p, Size(side, side));
      apply(_state.add(s));
      _selected = s.id;
    } else if (_tool == Tool.background && _movableFocus) {
      apply(_state.withFocus(_state.focus!.copyWith(center: p)));
    }
    notifyListeners();
  }

  bool _inside(Offset p) => _state.content(photo.size).contains(p);
  bool get _movableFocus => switch (_state.focus?.kind) { FocusKind.circle || FocusKind.band => true, _ => false };

  StrokeItem _stroke(List<Offset> pts, double scale) => StrokeItem(EditItem.newId(),
      points: pts, width: brushSize / scale, softness: softness,
      fx: brushMode == BrushMode.erase ? null : fx, filled: brushMode == BrushMode.lasso);

  ShapeItem _shape(Offset c, Size s) =>
      ShapeItem(EditItem.newId(), center: c, size: s, kind: shapeKind, fx: fx, softness: softness);

  void dragStart(Offset p, double scale) {
    _start = p;
    finger = p;
    _grab = _Grab.none;
    if (_tool == Tool.brush) {
      draft = _stroke([p], scale);
      _grab = _Grab.stroke;
    } else {
      final h = _handleAt(p, scale);
      final sel = selected;
      final hit = sel is BoxItem && sel.hit(p, slop: 8 / scale) ? sel : _boxAt(p, scale);
      if (h == 1 || h == 2) {
        _grab = h == 1 ? _Grab.rotate : _Grab.resize;
        _origin = sel as BoxItem;
      } else if (hit != null) {
        _grab = _Grab.move;
        _selected = hit.id;
        _origin = hit;
      } else if (_tool == Tool.shape) {
        _grab = _Grab.newShape;
        draft = _shape(p, const Size(1, 1));
        _selected = null;
      } else if (_tool == Tool.background && _movableFocus) {
        _grab = _Grab.focus;
        _focusOrigin = _state.focus;
      }
      if (_grab != _Grab.newShape) finger = null;
    }
    notifyListeners();
  }

  void dragUpdate(Offset p, double scale) {
    final minSide = 16 / scale;
    final o = _origin;
    switch (_grab) {
      case _Grab.stroke:
        finger = p;
        final d = draft! as StrokeItem;
        if ((d.points.last - p).distance * scale < 1.5) return;
        draft = StrokeItem(d.id, points: [...d.points, p], width: d.width, fx: d.fx,
            softness: d.softness, filled: d.filled);
        notifyListeners();
      case _Grab.newShape:
        finger = p;
        final r = Rect.fromPoints(_start, p);
        draft = (draft! as ShapeItem).withBox(center: r.center, size: r.size);
        notifyListeners();
      case _Grab.move:
        // Giữ tâm trong ảnh để không bao giờ kéo mất hình ra ngoài.
        final r = _state.content(photo.size);
        final c = o!.center + (p - _start);
        applyLive(_state.replace(o.withBox(
            center: Offset(c.dx.clamp(r.left, r.right), c.dy.clamp(r.top, r.bottom)))));
      case _Grab.rotate:
        var a = o!.angle + (p - o.center).direction - (_start - o.center).direction;
        final quarter = (a / (math.pi / 2)).round() * math.pi / 2;
        if ((a - quarter).abs() < 0.06) a = quarter; // hút về góc vuông
        applyLive(_state.replace(o.withBox(angle: a)));
      case _Grab.resize:
        if (o is StickerItem) {
          final k = math.max(
              minSide / o.size.shortestSide, (p - o.center).distance / (_start - o.center).distance);
          applyLive(_state.replace(o.withBox(size: o.size * k)));
        } else {
          // Góc trên-trái đứng yên, góc dưới-phải theo ngón tay.
          final anchor = o!.corners[0];
          final v = BoxItem.rotate(p - _start + o.corners[2] - anchor, -o.angle);
          final size = Size(math.max(minSide, v.dx), math.max(minSide, v.dy));
          applyLive(_state.replace(o.withBox(
              size: size, center: anchor + BoxItem.rotate(size.center(Offset.zero), o.angle))));
        }
      case _Grab.focus:
        applyLive(_state.withFocus(_focusOrigin!.copyWith(center: _focusOrigin!.center + (p - _start))));
      case _Grab.none:
        break;
    }
  }

  void dragEnd(double scale) {
    final d = draft;
    draft = null;
    finger = null;
    _origin = null;
    if (d is StrokeItem && !(d.filled && d.points.length < 3)) apply(_state.add(d));
    if (d is ShapeItem && d.size.shortestSide * scale >= 10) {
      apply(_state.add(d));
      _selected = d.id;
    }
    _grab = _Grab.none;
    endLive();
  }

  /// Ngón thứ hai chạm vào: bỏ nét dở để chuyển sang phóng to.
  void dragCancel() {
    draft = null;
    finger = null;
    _origin = null;
    _grab = _Grab.none;
    final b = _before;
    _before = null;
    if (b != null) _state = b;
    notifyListeners();
  }
}
