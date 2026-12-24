import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/room.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../services/world_store.dart';
import '../theme.dart';
import '../widgets/pig.dart';
import '../widgets/room_art.dart';
import 'home_screen.dart';

const _title = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink);

/// Số hạt sồi: heo mê hạt sồi, và không lẫn với tiền thật.
class Acorns extends StatelessWidget {
  const Acorns(this.count, {super.key, this.size = 15});
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: plural(count, 'acorn'),
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CustomPaint(size: Size(size, size * 1.15), painter: const _AcornPainter()),
          const SizedBox(width: 5),
          Text('$count', style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: AppColors.ink)),
        ]),
      );
}

class _AcornPainter extends CustomPainter {
  const _AcornPainter();

  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 20, s.height / 23);
    canvas.drawPath(
        Path()
          ..moveTo(3, 9)
          ..cubicTo(3, 17, 8, 20, 10, 23)
          ..cubicTo(12, 20, 17, 17, 17, 9)
          ..close(),
        Paint()..color = const Color(0xFFD08A3E));
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0.5, 3.5, 19, 7), const Radius.circular(4)),
        Paint()..color = const Color(0xFF7A4B22));
    canvas.drawRect(const Rect.fromLTWH(9, 0, 2.4, 4.5), Paint()..color = const Color(0xFF7A4B22));
  }

  @override
  bool shouldRepaint(_AcornPainter o) => false;
}

/// Phòng của heo, ba việc trong ngày và đồ trang trí.
class RoomTab extends StatefulWidget {
  const RoomTab({super.key});

  @override
  State<RoomTab> createState() => _RoomTabState();
}

class _RoomTabState extends State<RoomTab> with SingleTickerProviderStateMixin {
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  RoomSlot _slot = RoomSlot.wall;

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  void _pet() {
    HapticFeedback.lightImpact();
    if (!MediaQuery.disableAnimationsOf(context)) _hop.forward(from: 0);
    context.read<WorldStore>().mark('pet');
  }

  Future<void> _tapItem(RoomItem i) async {
    final w = context.read<WorldStore>();
    if (w.owns(i)) return w.toggle(i);
    if (w.acorns < i.price) {
      toast(context, '${plural(i.price - w.acorns, 'more acorn')} to go. Daily tasks and lessons bring acorns.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(i.name),
        content: Text('Trade ${plural(i.price, 'acorn')} for this? You have ${w.acorns}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Get it')),
        ],
      ),
    );
    if (ok == true) await w.buy(i);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>(), w = context.watch<WorldStore>();
    final pro = context.watch<PremiumService>().isPremium, g = store.selected;
    return Scaffold(
      appBar: AppBar(title: const Text('Room'), actions: [
        Center(child: Acorns(w.acorns, size: 18)),
        const SizedBox(width: 18),
      ]),
      body: Narrow(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: LayoutBuilder(
                builder: (_, box) => Stack(children: [
                  Positioned.fill(
                      child: CustomPaint(
                          painter: RoomPainter([for (final s in RoomSlot.values) ?w.placed(s)]))),
                  Positioned(
                    left: box.maxWidth * 0.22,
                    top: box.maxWidth * 0.36,
                    child: Semantics(
                      button: true,
                      label: 'Pet the piggy',
                      excludeSemantics: true,
                      child: GestureDetector(
                        key: const Key('pig'),
                        onTap: _pet,
                        child: AnimatedBuilder(
                          animation: _hop,
                          child: PigView(
                              saved: 0,
                              progress: g?.progress ?? 0.3,
                              happy: true,
                              skin: g?.skin ?? 0,
                              outfit: g?.outfit ?? 0,
                              level: store.level,
                              size: box.maxWidth * 0.56),
                          builder: (_, pig) {
                            final t = _hop.value;
                            return Stack(clipBehavior: Clip.none, children: [
                              Transform.translate(
                                  offset: Offset(0, -26 * math.sin(t * math.pi * 2).abs() * (1 - t)), child: pig),
                              if (_hop.isAnimating)
                                for (final (x, d) in const [(0.12, 0.0), (0.5, 0.15), (0.82, 0.05)])
                                  Positioned(
                                    left: box.maxWidth * 0.5 * x,
                                    top: 10 - 50 * t - 60 * d,
                                    child: Opacity(
                                        opacity: 1 - t,
                                        child: const Icon(Icons.favorite, color: Color(0xFFE5526F), size: 24)),
                                  ),
                            ]);
                          },
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _quests(w, pro),
          const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text('Decorate', style: _title)),
          Wrap(spacing: 8, children: [
            for (final s in RoomSlot.values)
              ChoiceChip(label: Text(s.label), selected: _slot == s, onSelected: (_) => setState(() => _slot = s)),
          ]),
          const SizedBox(height: 10),
          GridView.extent(
            maxCrossAxisExtent: 130,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.74,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final i in RoomItem.all) if (i.slot == _slot) _item(w, i)],
          ),
        ]),
      ),
    );
  }

  Widget _quests(WorldStore w, bool pro) {
    final list = w.quests, all = list.every(w.isClaimed);
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(all ? 'All done for today' : 'Today', style: _title)),
        Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
            child: Text(
                all
                    ? 'New tasks arrive tomorrow.'
                    : 'Finish all three for ${WorldStore.allQuestsPay * (pro ? 2 : 1)} extra acorns.',
                style: const TextStyle(color: AppColors.muted))),
        for (final q in list)
          MergeSemantics(
            child: ListTile(
              leading: Icon(w.isDone(q) ? Icons.check_circle : Icons.circle_outlined,
                  color: w.isDone(q) ? AppColors.teal : const Color(0xFFA9BCB8)),
              title: Text(q.text),
              trailing: w.isClaimed(q)
                  ? null
                  : w.isDone(q)
                      ? FilledButton(
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(64, 40),
                              backgroundColor: AppColors.gold,
                              foregroundColor: AppColors.ink),
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            final n = await w.claim(q, pro: pro);
                            if (mounted && n > 0) toast(context, 'You got ${plural(n, 'acorn')}.');
                          },
                          child: const Text('Collect'))
                      : Acorns(WorldStore.questPay * (pro ? 2 : 1)),
            ),
          ),
      ]),
    );
  }

  Widget _item(WorldStore w, RoomItem i) {
    final own = w.owns(i), used = w.placed(i.slot)?.id == i.id;
    return Semantics(
      button: true,
      selected: used,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: used ? AppColors.teal : Colors.transparent, width: 2.5)),
        child: InkWell(
          onTap: () => _tapItem(i),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12)),
                  child: Center(
                      child: AspectRatio(
                          aspectRatio: 1, child: CustomPaint(size: Size.infinite, painter: RoomItemPainter(i)))),
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(child: Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700))),
              SizedBox(
                height: 20,
                child: FittedBox(
                    child: own
                        ? Text(used ? 'In the room' : 'Yours', style: const TextStyle(color: AppColors.muted))
                        : Acorns(i.price)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
