import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../engine/photo.dart';
import '../services/premium_service.dart';
import '../services/vision.dart';
import '../theme.dart';
import 'editor_screen.dart';
import 'paywall_screen.dart';

/// Một dòng trong kết quả kiểm tra: các vùng cùng loại.
class Finding {
  Finding(this.icon, this.title, this.areas, {this.detail = '', this.minor = false}) : on = !minor;
  final IconData icon;
  final String title, detail;
  final List<Detection> areas;

  /// Chữ thường (biển hiệu, tiêu đề...): có liệt kê nhưng không tính là rủi ro.
  final bool minor;
  bool on;

  /// Che mặt miễn phí, các loại khác thuộc PRO.
  bool get isPro => areas.any((d) => d.target.isPro);
}

const _icons = {
  InfoKind.card: Icons.credit_card,
  InfoKind.phone: Icons.phone_outlined,
  InfoKind.email: Icons.alternate_email,
  InfoKind.link: Icons.link,
  InfoKind.plate: Icons.directions_car_outlined,
  InfoKind.date: Icons.event_outlined,
  InfoKind.number: Icons.pin_outlined,
};

/// Gom những gì tìm được thành từng loại, thứ dễ lộ nhất đứng trước.
List<Finding> groupFindings(List<Detection> found) {
  List<Detection> of(Target t) => found.where((d) => d.target == t).toList();
  final byKind = <InfoKind, List<Detection>>{};
  final other = <Detection>[];
  for (final d in of(Target.text)) {
    final k = infoKind(d.text);
    k == null ? other.add(d) : (byKind[k] ??= []).add(d);
  }
  final faces = of(Target.faces), codes = of(Target.codes);
  String count(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';
  return [
    if (faces.isNotEmpty) Finding(Icons.face, count(faces.length, 'face', 'faces'), faces, detail: 'People can be recognized'),
    for (final k in InfoKind.values)
      if (byKind[k] case final v?)
        Finding(_icons[k]!, v.length == 1 ? k.label : '${k.label} × ${v.length}', v, detail: v.map((d) => d.text).join(' · ')),
    if (codes.isNotEmpty)
      Finding(Icons.qr_code_2, count(codes.length, 'QR code or barcode', 'QR codes or barcodes'), codes,
          detail: 'Anyone can scan it from the photo'),
    if (other.isNotEmpty)
      Finding(Icons.text_fields, count(other.length, 'other line of text', 'other lines of text'), other,
          detail: other.map((d) => d.text).join(' · '), minor: true),
  ];
}

/// Soi một tấm ảnh trước khi đăng: liệt kê những gì có thể làm lộ thông tin, che một lần là xong.
class CheckScreen extends StatefulWidget {
  const CheckScreen({super.key, required this.photo, required this.path});
  final Photo photo;
  final String path;
  @override
  State<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends State<CheckScreen> {
  List<Finding>? _found;
  PhotoInfo _info = const PhotoInfo();
  bool _handedOver = false, _scanning = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    // Đang quét dở thì để _scan tự dọn, tránh hủy ảnh khi còn đang đọc.
    if (!_handedOver && !_scanning) widget.photo.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    _scanning = true;
    _failed = false;
    try {
      _info = await Vision.instance.metadata(widget.path);
    } catch (e) {
      debugPrint('Metadata: $e'); // vẫn kiểm tra tiếp phần hình
    }
    try {
      _found = groupFindings(
          await Vision.instance.detect(widget.photo, {Target.faces, Target.text, Target.codes}));
    } catch (e) {
      debugPrint('Check: $e');
      _failed = true;
    }
    _scanning = false;
    if (mounted) {
      setState(() {});
    } else {
      widget.photo.dispose();
    }
  }

  Future<void> _hide(List<Finding> chosen) async {
    if (chosen.any((f) => f.isPro) && !context.read<PremiumService>().isPremium) {
      await openPaywall(context, reason: 'Hide everything Privacy Check found with one tap.');
      if (!mounted || !context.read<PremiumService>().isPremium) return;
    }
    _openEditor([for (final f in chosen) ...f.areas]);
  }

  void _openEditor(List<Detection> cover) {
    _handedOver = true;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => EditorScreen(photo: widget.photo, cover: cover)));
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium;
    final found = _found;
    final chosen = found?.where((f) => f.on).toList() ?? const <Finding>[];
    final risks = (found?.where((f) => !f.minor).length ?? 0) + (_info.isEmpty ? 0 : 1);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Check')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.3,
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: AspectRatio(
                          aspectRatio: widget.photo.size.aspectRatio,
                          child: Stack(fit: StackFit.expand, children: [
                            RawImage(image: widget.photo.image, fit: BoxFit.fill),
                            if (found != null) CustomPaint(painter: _Marks([for (final f in chosen) ...f.areas])),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (found == null && !_failed) ...[
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 12),
                    const Text('Checking faces, text, codes and file details…',
                        textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                  ] else if (_failed) ...[
                    const Text('This photo could not be checked.', textAlign: TextAlign.center),
                    TextButton(
                        onPressed: () {
                          setState(() => _failed = false);
                          _scan();
                        },
                        child: const Text('Try Again')),
                  ] else ...[
                    Text(
                        risks == 0
                            ? 'Nothing private found'
                            : risks == 1
                                ? '1 thing to look at before sharing'
                                : '$risks things to look at before sharing',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    _fileCard(),
                    for (final f in found!) _row(f, pro),
                    const SizedBox(height: 8),
                    const Text('Automatic checks can miss things. Please look at the photo yourself too.',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ]),
              ),
              if (found != null) _buttons(found, chosen, pro),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _fileCard() {
    final parts = [
      if (_info.hasLocation)
        'Where it was taken (${_info.latitude!.toStringAsFixed(4)}, ${_info.longitude!.toStringAsFixed(4)})',
      // EXIF ghi 2026:12:20 09:41:00.
      ?_info.date?.replaceFirstMapped(RegExp(r'^(\d+):(\d+):'), (m) => '${m[1]}-${m[2]}-'),
      ?_info.camera,
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(_info.hasLocation ? Icons.location_on : Icons.info_outline,
            color: _info.hasLocation ? AppColors.accent : Colors.white70),
        title: Text(_info.hasLocation ? 'Location in the file' : 'File details'),
        subtitle: Text(parts.isEmpty ? 'No location, date or camera could be read from this file' : parts.join('\n')),
        trailing: const Tooltip(
            message: 'Always removed when you save', child: Icon(Icons.verified_user_outlined, color: Color(0xFF7BD8A0))),
      ),
    );
  }

  Widget _row(Finding f, bool pro) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: CheckboxListTile(
          value: f.on,
          onChanged: (v) => setState(() => f.on = v!),
          secondary: Icon(f.icon, color: f.on ? AppColors.accent : Colors.white54),
          title: Row(children: [
            Flexible(child: Text(f.title, overflow: TextOverflow.ellipsis)),
            if (f.isPro && !pro) ...[const SizedBox(width: 8), const ProBadge()],
          ]),
          subtitle: Text(f.detail, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      );

  Widget _buttons(List<Finding> found, List<Finding> chosen, bool pro) {
    final faces = found.where((f) => !f.isPro).toList();
    final n = chosen.fold(0, (a, f) => a + f.areas.length);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 50,
          child: FilledButton(
              onPressed: () => n == 0 ? _openEditor(const []) : _hide(chosen),
              child: Text(n == 0 ? 'Continue to Editor' : 'Hide ${n == 1 ? 'It' : 'All $n'}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        ),
        if (!pro && faces.isNotEmpty && chosen.any((f) => f.isPro))
          TextButton(onPressed: () => _hide(faces), child: const Text('Hide faces only (free)')),
      ]),
    );
  }
}

class _Marks extends CustomPainter {
  _Marks(this.areas);
  final List<Detection> areas;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final fill = Paint()..color = AppColors.accent.withValues(alpha: 0.25);
    for (final d in areas) {
      final p = Path()..addPolygon([for (final c in d.corners) Offset(c.dx * size.width, c.dy * size.height)], true);
      canvas
        ..drawPath(p, fill)
        ..drawPath(p, line);
    }
  }

  @override
  bool shouldRepaint(_Marks old) => old.areas != areas;
}
