import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/guides.dart';
import '../models/meals.dart';
import '../models/profile.dart';
import '../services/app_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'learn_screen.dart';
import 'paywall_screen.dart';
import 'settings_screen.dart';

class FuelTab extends StatefulWidget {
  const FuelTab({super.key});

  @override
  State<FuelTab> createState() => _FuelTabState();
}

class _FuelTabState extends State<FuelTab> {
  static int _shuffle = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), p = s.profile, t = p.targets(), d = s.today, pro = context.watch<PremiumService>().isPremium;
    return Narrow(
      child: ListView(key: const PageStorageKey('fuel'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Semantics(header: true, child: const Text('Eat well', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
        const SizedBox(height: 12),
        if (t == null)
          const Panel(child: Text('You are still growing, so we do not count calories here. Eat regular meals, fill half your plate with vegetables and fruit, and add protein each time. Questions about weight are best asked to a parent and a doctor.', style: TextStyle(fontSize: 18, height: 1.4)))
        else
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _num('${t.kcal}', 'kcal a day'),
                _num('${t.proteinG} g', 'protein'),
                _num('${t.cups}', 'glasses of water'),
              ]),
              const SizedBox(height: 10),
              Text(t.note ?? '${p.goal.label}: ${p.goal.about.toLowerCase()}. These are estimates.', style: mutedText),
              Wrap(children: [
                TextButton(onPressed: () => push(context, const ProfileScreen()), child: const Text('Change my details')),
                TextButton(onPressed: () => push(context, const SourcesScreen()), child: const Text('Sources')),
              ]),
            ]),
          ),
        const Heading('Hand portions'),
        const Text('No scale needed. Your own hand is the measure.', style: mutedText),
        const SizedBox(height: 10),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Column(children: [
            for (final x in Portion.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text(t == null ? x.examples : 'Aim for ${t.portions[x]} ${x.unit}', style: mutedText),
                    ]),
                  ),
                  if (t != null && (d.food[x] ?? 0) >= t.portions[x]!) const Icon(Icons.check_circle, color: AppColors.teal, size: 20),
                  PlusMinus(label: x.label, value: '${d.food[x] ?? 0}', onMinus: (d.food[x] ?? 0) == 0 ? null : () => s.setFood(x, d.food[x]! - 1), onPlus: () => s.setFood(x, (d.food[x] ?? 0) + 1)),
                ]),
              ),
          ]),
        ),
        Heading('Menu for today', trailing: TextButton.icon(onPressed: () => setState(() => _shuffle++), icon: const Icon(Icons.shuffle), label: const Text('Shuffle'))),
        for (final m in menuFor(s.now, p.goal, p.veg, shuffle: _shuffle)) MealCard(m, numbers: !p.minor),
        Tile(
            title: 'Week menu and shopping list',
            leading: const IconBox(Icons.shopping_basket_outlined, color: AppColors.goldTint, ink: AppColors.ink),
            trailing: pro ? const Icon(Icons.chevron_right) : const ProBadge(),
            onTap: () => pro ? push(context, const WeekMenuScreen()) : openPaywall(context, reason: 'Plan a whole week of meals')),
        Tile(
            title: 'Food guides',
            leading: const IconBox(Icons.menu_book_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, const LearnScreen(topic: Topic.food))),
        const Heading('Easy swaps'),
        Panel(
          child: Column(children: [
            for (final (i, (a, b, c)) in _swapsToday(context.watch<AppStore>().now).indexed) ...[
              if (i > 0) const Divider(height: 22),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.swap_horiz, color: AppColors.teal),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a, style: mutedText),
                  Text(b, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text(c, style: mutedText),
                ])),
              ]),
            ],
          ]),
        ),
        const Panel(
            color: AppColors.goldTint,
            child: Bullet('Pregnant, breastfeeding, living with diabetes, kidney disease, allergies or an eating disorder? Please get your plan from a doctor or dietitian, not from an app.',
                icon: Icons.health_and_safety_outlined, color: AppColors.ink)),
      ]),
    );
  }

  Widget _num(String v, String k) => Expanded(
        child: MergeSemantics(
          child: Column(children: [
            Text(v, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            Text(k, textAlign: TextAlign.center, style: mutedText),
          ]),
        ),
      );
}

class MealCard extends StatelessWidget {
  const MealCard(this.m, {super.key, this.numbers = true});
  final Meal m;
  final bool numbers;

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('meal ${m.name}'),
            title: Text(m.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            subtitle: Text(numbers ? '${m.slot.label}, about ${m.kcal} kcal, ${m.protein} g protein' : m.slot.label, style: mutedText),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.items.join(', '), style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
              const SizedBox(height: 6),
              Text(m.how, style: const TextStyle(height: 1.4)),
            ],
          ),
        ),
      );
}

/// Nguyên liệu cả tuần kèm số lần dùng.
Map<String, int> shoppingList(Iterable<Meal> all) {
  final out = <String, int>{};
  for (final m in all) {
    for (final i in m.items) {
      out[i] = (out[i] ?? 0) + 1;
    }
  }
  return Map.fromEntries(out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}

class WeekMenuScreen extends StatefulWidget {
  const WeekMenuScreen({super.key});

  @override
  State<WeekMenuScreen> createState() => _WeekMenuScreenState();
}

class _WeekMenuScreenState extends State<WeekMenuScreen> {
  final _have = <String>{};
  int _shuffle = 0;
  static const _names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), p = s.profile;
    final week = [for (var i = 0; i < 7; i++) (addDays(s.now, i), menuFor(addDays(s.now, i), p.goal, p.veg, shuffle: _shuffle))];
    final list = shoppingList([for (final d in week) ...d.$2]);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('Week menu'),
            actions: [IconButton(tooltip: 'Shuffle the week', icon: const Icon(Icons.shuffle), onPressed: () => setState(() => _shuffle++))],
            bottom: const TabBar(tabs: [Tab(text: 'Menu'), Tab(text: 'Shopping list')])),
        body: SafeArea(
          child: Narrow(
            child: TabBarView(children: [
              ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                for (final (i, (d, l)) in week.indexed) ...[
                  Heading(i == 0 ? 'Today' : _names[d.weekday - 1]),
                  for (final m in l) MealCard(m, numbers: !p.minor),
                ],
              ]),
              ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
                Panel(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    for (final e in list.entries)
                      CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(e.key, style: TextStyle(decoration: _have.contains(e.key) ? TextDecoration.lineThrough : null)),
                          secondary: Text(plural(e.value, 'meal'), style: mutedText),
                          value: _have.contains(e.key),
                          onChanged: (v) => setState(() => v! ? _have.add(e.key) : _have.remove(e.key))),
                  ]),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Mỗi ngày năm gợi ý đổi món, xoay vòng.
List<(String, String, String)> _swapsToday(DateTime d) {
  final n = DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
  return [for (var i = 0; i < 5; i++) swaps[(n + i) % swaps.length]];
}
