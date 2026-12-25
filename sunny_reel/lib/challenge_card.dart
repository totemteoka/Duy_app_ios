import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'film.dart';
import 'reel_store.dart';
import 'style.dart';
import 'week_store.dart';

/// Tính cảnh vừa chụp vào thử thách tuần; vừa đủ thì trao nhãn dán.
Future<void> countShot(BuildContext context, Shot shot, ShotKind kind) async {
  final week = context.read<WeekStore>();
  var scene = const Scene();
  try {
    if (await shot.thumb() case final t?) scene = await Film.scene(t);
  } catch (e) {
    debugPrint('Scene: $e');
  }
  final won = week.add(kind, scene);
  if (won && context.mounted) await showChallenge(context);
}

Future<void> showChallenge(BuildContext context) => showDialog<void>(context: context, builder: (_) => const ChallengeCard());

class ChallengeCard extends StatelessWidget {
  const ChallengeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WeekStore>(), c = w.challenge;
    final tall = MediaQuery.orientationOf(context) == Orientation.portrait;
    return Dialog(
      backgroundColor: Tint.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Tint.line, width: 2.5)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Flex(direction: tall ? Axis.vertical : Axis.horizontal, mainAxisSize: tall ? MainAxisSize.min : MainAxisSize.max, children: [
            Transform.rotate(
                angle: -.08,
                child: Opacity(opacity: w.done ? 1 : .55, child: Image.asset('assets/images/sticker_${c.sticker}.webp', width: 130, height: 130))),
            const SizedBox.square(dimension: 20),
            Flexible(
              flex: tall ? 0 : 1, fit: tall ? FlexFit.loose : FlexFit.tight,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Tint.line, fontSize: 15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(w.done ? 'You won this sticker!' : 'This week', style: const TextStyle(color: Tint.red, fontWeight: FontWeight.w900)),
                  Text(c.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
                  const SizedBox(height: 4),
                  Text(w.done ? 'Stick it on your camcorder in Dress up.' : c.hint),
                  const SizedBox(height: 12),
                  Row(children: [
                    for (var i = 0; i < c.goal; i++)
                      Container(
                        width: 26, height: 26, margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                            color: i < w.progress ? Tint.sun : Colors.white, shape: BoxShape.circle, border: Border.all(color: Tint.line, width: 2.5)),
                        child: i < w.progress ? const Icon(Icons.check, size: 16, color: Tint.line) : null,
                      ),
                    Expanded(
                        child: Text(w.done ? 'Next week: ${w.next.title}' : w.daysLeft == 1 ? 'Last day' : '${w.daysLeft} days left',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
                  ]),
                  const SizedBox(height: 12),
                  PaperTag(color: Tint.sun, onTap: () => Navigator.pop(context), child: Text(w.done ? 'Yay!' : 'Let\'s shoot')),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
