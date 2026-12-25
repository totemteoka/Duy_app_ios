import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'camcorder.dart';
import 'outfit.dart';
import 'pro/paywall_screen.dart';
import 'pro/premium_service.dart';
import 'style.dart';
import 'week_store.dart';

/// Trang điểm cho máy quay: màu máy, vòng tay, màu da và nhãn dán kéo thả.
class DressScreen extends StatelessWidget {
  const DressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final o = context.watch<Outfit>(), week = context.watch<WeekStore>(), pro = context.watch<PremiumService>().isPremium;

    Widget row(String title, List<Piece> all, String now, void Function(String id) wear) => _Section(title, [
          for (final p in all)
            _Choice(
              label: p.name,
              on: p.id == now,
              locked: p.pro && !pro,
              onTap: () => p.pro && !pro ? openPaywall(context, reason: '${p.name} comes with PRO.') : o.change(() => wear(p.id)),
              child: p.colors.isEmpty ? const Icon(Icons.block, color: Tint.line) : _Swatch(p.colors),
            ),
        ]);

    void stick(String id) {
      if (!(pro || freeStickers.contains(id) || week.earned.contains(id))) {
        if (week.challenge.sticker == id) return toast(context, 'Win it with this week\'s challenge: ${week.challenge.title}.');
        openPaywall(context, reason: 'Win this sticker in a weekly challenge, or get them all with PRO.');
        return;
      }
      if (o.stickers.length >= Outfit.maxStickers) return toast(context, 'That is all it can hold. Tap a sticker to peel it off.');
      // Mỗi nhãn mới nằm lệch một chút để không đè lên nhau.
      o.change(() => o.stickers = [...o.stickers, Stuck(id, Offset(960 + o.stickers.length % 3 * 70, 640 - o.stickers.length % 2 * 60))]);
    }

    final tall = MediaQuery.orientationOf(context) == Orientation.portrait;
    // Hình máy quay tràn tới mép màn hình, chỉ hàng nút mới né tai thỏ.
    final notch = MediaQuery.paddingOf(context).left;
    return Scaffold(
      backgroundColor: const Color(0xFF9CC79A),
      body: SafeArea(
        left: false,
        child: Flex(direction: tall ? Axis.vertical : Axis.horizontal, children: [
          Expanded(
            flex: tall ? 5 : 6,
            child: Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12 + notch, 8, 12, 0),
                child: Row(children: [
                  PaperTag(label: 'Back', onTap: () => Navigator.pop(context), child: const Icon(Icons.arrow_back)),
                  const SizedBox(width: 10),
                  const Expanded(
                      child: Text('Dress up',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Tint.line))),
                  PaperTag(color: Tint.sun, onTap: () => openPaywall(context), child: Text(pro ? 'PRO is on' : 'Get PRO')),
                ]),
              ),
              Expanded(
                child: ClipRect(
                  child: FittedBox(
                    alignment: Alignment.bottomCenter,
                    // Lấy cả phần cổ tay nằm ngoài khung.
                    child: SizedBox(
                      width: Pose.wide.size.width + 220, height: Pose.wide.size.height,
                      child: OverflowBox(
                        maxWidth: double.infinity, alignment: Alignment.topLeft,
                        child: Transform.translate(
                          offset: const Offset(200, 0),
                          child: CamcorderArt(o,
                              keys: true,
                              onDrag: o.drag,
                              onDrop: (s) => o.change(() => s.at = Outfit.keepOff(s.at)),
                              onPeel: (s) => o.change(() => o.stickers = [for (final x in o.stickers) if (x != s) x])),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const ColoredBox(
                  color: Tint.paper,
                  child: SizedBox(
                    width: double.infinity, height: 34,
                    child: Center(child: Text('Drag a sticker to move it, tap it to peel it off', style: TextStyle(fontWeight: FontWeight.w700, color: Tint.line))))),
            ]),
          ),
          Expanded(
            flex: tall ? 7 : 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                  color: Tint.paper,
                  border: tall ? const Border(top: BorderSide(color: Tint.line, width: 2.5)) : const Border(left: BorderSide(color: Tint.line, width: 2.5))),
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 20), children: [
                row('Camcorder', machines, o.machine, (id) => o.machine = id),
                _Section('Stickers', [
                  for (final id in [...freeStickers, ...prizeStickers])
                    _Choice(
                      label: '$id sticker',
                      on: false,
                      locked: !(pro || freeStickers.contains(id) || week.earned.contains(id)),
                      onTap: () => stick(id),
                      child: Image.asset('assets/images/sticker_$id.webp', width: 46, height: 46),
                    ),
                ]),
                row('Bracelet', bracelets, o.bracelet, (id) => o.bracelet = id),
                row('Hands', hands, o.hand, (id) => o.hand = id),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Tint.line)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ]),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.on, required this.locked, required this.onTap, required this.child});
  final String label;
  final bool on, locked;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: on, label: locked ? '$label, locked' : label,
        child: Tooltip(
          message: label,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 58, height: 58,
              decoration: BoxDecoration(
                  color: on ? Tint.sun : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Tint.line, width: on ? 3 : 2)),
              child: Stack(alignment: Alignment.center, children: [
                Opacity(opacity: locked ? .5 : 1, child: child),
                if (locked) const Positioned(right: 3, bottom: 3, child: Icon(Icons.lock, size: 16, color: Tint.line)),
              ]),
            ),
          ),
        ),
      );
}

/// Ô màu chia sọc theo các màu chính.
class _Swatch extends StatelessWidget {
  const _Swatch(this.colors);
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => Container(
        width: 38, height: 38,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(shape: BoxShape.circle),
        foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Tint.line, width: 2.5)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final c in colors) Expanded(child: ColoredBox(color: c))]),
      );
}
