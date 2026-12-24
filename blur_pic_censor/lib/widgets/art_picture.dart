import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Tranh minh họa được vẽ một lần thành ảnh rồi dùng lại. Impeller (iPhone) không tự giữ hình đã vẽ:
/// để nguyên tranh nét thì mỗi khung lúc cuộn phải vẽ lại hết các đường cong và bóng mờ.
class ArtPicture extends StatefulWidget {
  const ArtPicture(this.id, this.draw, {super.key, this.radius = 0, this.shade = false});

  /// Mỗi [id] ứng với đúng một hình.
  final String id;
  final void Function(Canvas c, Size s) draw;

  /// Bo góc và nền tối dưới chân được vẽ luôn vào ảnh, để lúc cuộn không phải cắt góc và phủ thêm lớp.
  final double radius;
  final bool shade;

  @override
  State<ArtPicture> createState() => _ArtPictureState();
}

class _ArtPictureState extends State<ArtPicture> {
  static final _made = <(String, int, int), ui.Image>{};
  static final _line = Queue<_ArtPictureState>();
  static bool _running = false;

  Size _size = Size.zero;
  double _ratio = 1;

  (String, int, int) get _key => (widget.id, (_size.width * _ratio).round(), (_size.height * _ratio).round());

  /// Mỗi khung hình chỉ vẽ một tranh, để lúc mở app không bị khựng.
  static void _next(Duration _) {
    _running = false;
    while (_line.isNotEmpty) {
      final s = _line.removeFirst();
      if (!s.mounted || _made.containsKey(s._key)) {
        if (s.mounted) s._show();
        continue;
      }
      _made[s._key] = s._make();
      s._show();
      break;
    }
    if (_line.isNotEmpty) _go();
  }

  static void _go() {
    if (_running) return;
    _running = true;
    SchedulerBinding.instance
      ..addPostFrameCallback(_next)
      ..scheduleFrame();
  }

  void _show() => setState(() {});

  ui.Image _make() {
    final (_, w, h) = _key;
    final rec = ui.PictureRecorder(), c = Canvas(rec), all = Offset.zero & _size;
    c.scale(w / _size.width, h / _size.height);
    if (widget.radius > 0) {
      c.clipRRect(RRect.fromRectAndRadius(all, Radius.circular(widget.radius)));
    } else {
      c.clipRect(all);
    }
    c.save();
    widget.draw(c, _size);
    c.restore();
    if (widget.shade) {
      c.drawRect(
          all,
          Paint()
            ..shader = const LinearGradient(begin: Alignment(0, .2), end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xDD000000)])
                .createShader(all));
    }
    final pic = rec.endRecording();
    try {
      return pic.toImageSync(w, h);
    } finally {
      pic.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _size = box.biggest;
        _ratio = math.min(3, MediaQuery.devicePixelRatioOf(context));
        if (_size.isEmpty) return const SizedBox();
        final image = _made[_key];
        if (image == null && !_line.contains(this)) {
          _line.add(this);
          _go();
        }
        return RawImage(image: image, width: _size.width, height: _size.height, fit: BoxFit.fill);
      });
}
