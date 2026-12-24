import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/goal.dart';
import '../theme.dart';
import '../widgets/pig.dart';

/// Gửi một file trong thư mục tạm qua bảng chia sẻ. iPad cần biết vị trí để neo bảng.
Future<bool> shareFile(BuildContext context, String name, List<int> bytes, String mime) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    final f = File('${(await getTemporaryDirectory()).path}/$name');
    await f.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: mime)], sharePositionOrigin: origin));
    return true;
  } catch (e) {
    debugPrint('Share: $e');
    return false;
  }
}

/// Thẻ tiến độ để khoe; giấu được số tiền.
class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key, required this.goal, required this.level});
  final Goal goal;
  final int level;

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _card = GlobalKey();
  bool _amounts = false, _busy = false;

  Future<void> _share(BuildContext button) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final box = _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final ok = button.mounted && await shareFile(button, 'ipig.png', png!.buffer.asUint8List(), 'image/png');
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Could not share the card.')));
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.goal;
    return Scaffold(
      appBar: AppBar(title: const Text('Share progress')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: RepaintBoundary(
                  key: _card,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                    decoration:
                        BoxDecoration(gradient: AppColors.header, borderRadius: BorderRadius.circular(28)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(g.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      Center(
                        child: CustomPaint(
                            size: const Size.square(190),
                            painter:
                                PigPainter(skin: PigSkin.of(g.skin), fill: g.progress, outfit: g.outfit)),
                      ),
                      const SizedBox(height: 14),
                      Text('${(g.progress * 100).floor()}% saved',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.gold, fontSize: 32, fontWeight: FontWeight.w800)),
                      if (_amounts)
                        Text('${g.currency.format(g.saved)} of ${g.currency.format(g.target)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 17)),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                          value: g.progress,
                          minHeight: 12,
                          color: AppColors.gold,
                          backgroundColor: Colors.black26,
                          borderRadius: BorderRadius.circular(8)),
                      const SizedBox(height: 14),
                      Text('Level ${widget.level} piggy · iPig',
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
                title: const Text('Show amounts'),
                value: _amounts,
                onChanged: (v) => setState(() => _amounts = v)),
            const SizedBox(height: 8),
            Builder(
                builder: (c) => FilledButton.icon(
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Share'),
                    onPressed: _busy ? null : () => _share(c))),
          ]),
        ),
      ),
    );
  }
}
