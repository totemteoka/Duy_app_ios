import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/awards.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/pig.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';
import 'recap_screen.dart';

/// Cấp của heo, tủ đồ và huy hiệu.
class AwardsTab extends StatelessWidget {
  const AwardsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>(), pro = context.watch<PremiumService>().isPremium;
    final g = store.selected, days = store.feedDays, next = nextOutfit(days);
    final from = Outfit.all[store.level - 1].days;
    const title = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink);
    return Scaffold(
      appBar: AppBar(title: const Text('Awards'), actions: [
        IconButton(
            tooltip: 'Your year',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => push(context, const RecapScreen())),
      ]),
      body: Narrow(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          Panel(
            child: Column(children: [
              PigView(
                  saved: 0,
                  progress: g?.progress ?? 0.3,
                  happy: true,
                  skin: g?.skin ?? 0,
                  outfit: g?.outfit ?? 0,
                  level: store.level,
                  size: 150),
              const SizedBox(height: 8),
              Text('Level ${store.level}',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text('Fed on ${plural(days, 'day')}', style: const TextStyle(color: AppColors.muted)),
              if (next != null) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                    value: (days - from) / (next.days - from),
                    minHeight: 10,
                    color: AppColors.gold,
                    backgroundColor: AppColors.background,
                    borderRadius: BorderRadius.circular(6)),
                const SizedBox(height: 8),
                Text('Feed on ${plural(next.days - days, 'more day')} to grow and win: ${next.name}',
                    textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink)),
              ],
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 4), child: const Text('Wardrobe', style: title)),
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                  g == null
                      ? 'Create a piggy to dress it up.'
                      : pro
                          ? 'Everything is open with PRO.'
                          : 'Win outfits by feeding, or open them all with PRO.',
                  style: const TextStyle(color: AppColors.muted))),
          GridView.extent(
            maxCrossAxisExtent: 130,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.8,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final (i, o) in Outfit.all.indexed)
                _outfit(context, store, i, o, open: pro || days >= o.days, worn: g?.outfit == i),
            ],
          ),
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
              child: Text('Badges  ${store.awards.length}/${Award.all.length}', style: title)),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              for (final a in Award.all)
                ListTile(
                  leading: CircleAvatar(
                      backgroundColor: store.awards.containsKey(a.id) ? AppColors.gold : AppColors.background,
                      child: Icon(a.icon,
                          color: store.awards.containsKey(a.id) ? AppColors.ink : const Color(0xFFA9BCB8))),
                  title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(a.how),
                  trailing: store.awards[a.id] == null
                      ? null
                      : Text(dateText(store.awards[a.id]!), style: const TextStyle(color: AppColors.muted)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _outfit(BuildContext context, GoalStore store, int i, Outfit o, {required bool open, required bool worn}) {
    final g = store.selected;
    return Semantics(
      button: true,
      selected: worn,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: worn ? AppColors.teal : Colors.transparent, width: 2.5)),
        child: InkWell(
          onTap: g == null
              ? null
              : () => open
                  ? store.update(g.copyWith(outfit: i))
                  : openPaywall(context, reason: 'Open the whole wardrobe with PRO.'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              Expanded(
                child: Opacity(
                    opacity: open ? 1 : 0.4,
                    child: SizedBox.expand(
                        child: CustomPaint(painter: PigPainter(skin: PigSkin.of(g?.skin ?? 0), outfit: i)))),
              ),
              const SizedBox(height: 4),
              FittedBox(child: Text(o.name, style: const TextStyle(fontWeight: FontWeight.w700))),
              FittedBox(
                  child: Text(open ? (worn ? 'Wearing' : 'Open') : '${o.days} days',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13))),
            ]),
          ),
        ),
      ),
    );
  }
}
