import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercises.dart';
import '../models/pose.dart';
import '../screens/actions.dart';
import '../screens/paywall_screen.dart';
import '../services/app_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import '../widgets/profile_form.dart';
import 'drill_screen.dart';
import 'life.dart';
import 'life_more.dart';
import 'poses.dart';

const _icons = {
  Stat.strength: Icons.fitness_center, Stat.stamina: Icons.directions_run, Stat.flexibility: Icons.self_improvement,
  Stat.focus: Icons.center_focus_strong, Stat.charm: Icons.favorite,
};
const _careerIcons = {'office': Icons.laptop_mac, 'fire': Icons.local_fire_department, 'chef': Icons.soup_kitchen, 'coach': Icons.sports, 'dance': Icons.music_note, 'teacher': Icons.school, 'nurse': Icons.medical_services, 'builder': Icons.construction};
const _gearIcons = {'mat': Icons.horizontal_rule, 'shoes': Icons.directions_run, 'bells': Icons.fitness_center, 'book': Icons.menu_book, 'outfit': Icons.checkroom, 'bike': Icons.directions_bike, 'bed': Icons.bed, 'garden': Icons.local_florist};
const _careerScenes = {'office': 'home', 'fire': 'street', 'chef': 'street', 'coach': 'park', 'dance': 'evening', 'teacher': 'street', 'nurse': 'street', 'builder': 'street'};

class LifeTab extends StatefulWidget {
  const LifeTab({super.key});

  @override
  State<LifeTab> createState() => _LifeTabState();
}

class _LifeTabState extends State<LifeTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = context.read<AppStore>(), l = context.read<LifeStore>();
      if (l.started && s.trainedToday && l.claimReal(dayKey(s.now))) toast(context, 'You really trained today! Energy +25');
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LifeStore>();
    if (!l.started) return const _Setup();
    final c = l.career, couple = l.stage >= 2, evening = l.slot == 2, weak = l.energy < 20;
    final me = weak ? tired : idle;
    return Narrow(
      child: ListView(key: const PageStorageKey('life'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Picture(
          scene: evening ? 'evening' : l.slot == 0 ? 'park' : 'street',
          ratio: 1.12,
          labels: [
            Positioned(left: 12, top: 12, child: PaperLabel('Day ${l.day}, ${LifeStore.slotNames[l.slot].toLowerCase()}', size: 16, tilt: -.03)),
            Positioned(right: 12, top: 12, child: PaperLabel('${l.coins}', icon: Icons.monetization_on, size: 16, color: AppColors.gold, tilt: .03)),
          ],
          child: couple
              ? PairView(a: me, b: idle, lookA: l.look, lookB: l.partner, mood: weak ? 0 : 1, hearts: l.stage >= 3 && !weak)
              : FigureView(me, look: l.look, mood: weak ? -1 : 1, ring: true, label: 'Your character'),
        ),
        const SizedBox(height: 14),
        if (l.news != null) Panel(color: AppColors.goldTint, child: Bullet(l.news!, icon: Icons.wb_sunny_outlined, color: AppColors.ink)),
        if (l.moment case final Moment m)
          Panel(
            color: AppColors.goldTint,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Something came up', style: mutedText),
              const SizedBox(height: 4),
              Text(m.line, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.3)),
              for (final o in m.choices)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: OutlinedButton(
                        style: OutlinedButton.styleFrom(backgroundColor: AppColors.paper, padding: const EdgeInsets.all(12)),
                        onPressed: () {
                          final r = l.choose(o);
                          if (r != null) _tell(r, r.good ? wave : tired, 'street');
                        },
                        child: Text(o.text, textAlign: TextAlign.center))),
            ]),
          ),
        Panel(
          child: Column(children: [
            _bar(Icons.bolt, 'Energy', l.energy, color: l.energy < 25 ? const Color(0xFFE58A1F) : AppColors.gold),
            for (final s in Stat.values) _bar(_icons[s]!, s.label, l.stat(s)),
          ]),
        ),
        _action(Icons.fitness_center, 'Train', 'Get stronger, fitter or more flexible', LifeStore.trainCost, () => _train(l)),
        _action(_careerIcons[c.id]!, 'Work: ${c.titles[l.level]}', l.jobDone ? 'Top of your career!' : 'Experience ${l.xp} of ${l.xpNeed}', l.workCost, () => _work(l),
            trailing: TextButton(onPressed: () => push(context, const CareerScreen()), child: const Text('Career'))),
        _action(Icons.favorite, 'Date: ${stages[l.stage]}', l.loveDone ? 'Keep choosing each other' : 'Closeness ${l.love} of ${l.loveNeed}', LifeStore.dateCost, () => _date(l), rose: true),
        _action(Icons.restaurant, 'Eat', 'Good food gives lasting energy', 0, () => _eat(l)),
        _action(Icons.bedtime, 'Rest', 'Energy up, sore muscles recover', 0, () => _tell(l.rest(), idle, 'home')),
        Tile(
            title: 'Shop',
            subtitle: '${l.owned.length} of ${shop.length} things owned',
            leading: const IconBox(Icons.storefront, color: AppColors.goldTint, ink: AppColors.ink),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, const ShopScreen())),
        const SizedBox(height: 4),
        const Text('Real life helps: train in Limbry today and your character gains more.', textAlign: TextAlign.center, style: mutedText),
        TextButton(onPressed: () => _restart(l), child: const Text('Start a new life')),
      ]),
    );
  }

  Widget _bar(IconData i, String name, int v, {Color color = AppColors.teal}) => Semantics(
        label: '$name $v of 100',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Icon(i, size: 20),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
              flex: 5,
              child: Container(
                height: 15,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                foregroundDecoration: BoxDecoration(border: Border.all(color: AppColors.ink, width: 2), borderRadius: BorderRadius.circular(8)),
                child: Align(alignment: Alignment.centerLeft, child: AnimatedFractionallySizedBox(duration: const Duration(milliseconds: 400), widthFactor: v / 100, heightFactor: 1, child: ColoredBox(color: color))),
              ),
            ),
            SizedBox(width: 38, child: Text('$v', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800))),
          ]),
        ),
      );

  Widget _action(IconData i, String t, String sub, int cost, VoidCallback go, {Widget? trailing, bool rose = false}) {
    final ok = context.read<LifeStore>().energy >= cost;
    return Tile(
        title: t,
        subtitle: ok ? sub : 'Too tired. Eat or rest first.',
        leading: IconBox(i, color: rose ? AppColors.roseTint : AppColors.tealTint, ink: rose ? AppColors.rose : AppColors.teal),
        trailing: trailing ?? (cost > 0 ? Text('-$cost', style: const TextStyle(fontWeight: FontWeight.w800)) : null),
        onTap: ok ? go : () => toast(context, 'Too tired for that. Eat something or rest.'));
  }

  Future<void> _tell(Outcome o, Move move, String scene, {bool pair = false}) => push(context, OutcomeScreen(o, move, scene, pair: pair));

  Future<T?> _sheet<T>(String title, List<Widget> Function(BuildContext) items) => showModalBottomSheet<T>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .8),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [Heading(title), ...items(c)]),
          ),
        ),
      );

  Future<void> _train(LifeStore l) async {
    final d = await _sheet<Drill>('What will you train?', (c) => [
          for (final d in Drill.values)
            Tile(
                title: d.label,
                subtitle: l.sore(d) ? 'Still sore: half the gain' : 'Builds ${d.stat.label.toLowerCase()}${d == Drill.mobility ? ' and focus' : ''}',
                leading: IconBox(_icons[d.stat]!),
                trailing: l.sore(d) ? const Icon(Icons.hourglass_bottom) : const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(c, d)),
        ]);
    if (d == null || !mounted) return;
    final moves = switch (d) { Drill.strength => ['squat', 'pushup', 'lunge', 'sumo', 'press', 'slrdl'], Drill.cardio => ['run', 'jack', 'rope', 'skater', 'march', 'knees'], Drill.mobility => ['hipflexor', 'catcow', 'downdog', 'cobra', 'child', 'tree'] };
    final id = moves[l.day % moves.length];
    final score = await push<double>(context, DrillScreen(drill: d, exercise: id, title: exerciseOf(id).name));
    if (score == null || !mounted) return;
    final o = l.train(d, score, realToday: context.read<AppStore>().trainedToday);
    await _tell(o, o.good ? cheer : tired, 'park');
  }

  Future<void> _work(LifeStore l) async {
    final c = l.career;
    final score = await push<double>(context, DrillScreen(drill: c.drill, exercise: c.move, title: c.titles[l.level], scene: _careerScenes[c.id]));
    if (score == null || !mounted) return;
    final o = l.work(score);
    await _tell(o, o.good ? cheer : tired, 'street');
  }

  Future<void> _date(LifeStore l) async {
    final d = await _sheet<DateIdea>('Where will you go?', (c) => [
          for (final d in dates)
            Tile(
                title: d.name,
                subtitle: l.dateOpen(d) ? d.about : 'Opens at: ${stages[d.stage].toLowerCase()}',
                leading: IconBox(_icons[d.stat]!, color: AppColors.roseTint, ink: AppColors.rose),
                trailing: Icon(l.dateOpen(d) ? Icons.chevron_right : Icons.lock_outline),
                onTap: l.dateOpen(d) ? () => Navigator.pop(c, d) : null),
        ]);
    if (d == null || !mounted) return;
    final talk = await push<int>(context, DateScreen(d));
    if (talk == null || !mounted) return;
    final o = l.date(d, talk);
    await _tell(o, l.stage >= 2 && o.good ? holdHands : o.good ? wave : idle, d.scene, pair: true);
  }

  Future<void> _eat(LifeStore l) async {
    final i = await _sheet<int>('What will you eat?', (c) => [
          for (final (i, m) in LifeStore.meals.indexed)
            Tile(title: m.$1, subtitle: m.$2, leading: const IconBox(Icons.restaurant), trailing: Text(m.$4 == 0 ? 'Free' : '${m.$4} coins', style: const TextStyle(fontWeight: FontWeight.w800)), onTap: () => Navigator.pop(c, i)),
        ]);
    if (i == null || !mounted) return;
    await _tell(l.eat(i), idle, 'home');
  }

  Future<void> _restart(LifeStore l) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Start a new life?'),
              content: const Text('Your Life Up progress goes back to day 1. Your real workouts are not touched.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Start again')),
              ],
            ));
    if (ok == true) await l.reset();
  }
}

class _Setup extends StatefulWidget {
  const _Setup();

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late Look _me = context.read<LifeStore>().baseLook, _other = context.read<LifeStore>().partner;
  int _who = 0;

  @override
  Widget build(BuildContext context) => Narrow(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          Picture(
              scene: 'street',
              ratio: 1.1,
              room: 58,
              labels: const [Positioned(left: 14, top: 14, child: PaperLabel('Life Up', size: 28, color: AppColors.gold, tilt: -.05))],
              child: PairView(a: wave, b: idle, lookA: _me, lookB: _other)),
          const SizedBox(height: 16),
          const Text('Train your character, grow in a career and build a loving relationship. A strong, rested body makes both easier.', style: TextStyle(fontSize: 19, height: 1.4)),
          const SizedBox(height: 16),
          SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 0, label: Text('You')), ButtonSegment(value: 1, label: Text('Someone special'))],
              selected: {_who},
              onSelectionChanged: (v) => setState(() => _who = v.first)),
          const SizedBox(height: 14),
          LookForm(_who == 0 ? _me : _other, (v) => setState(() => _who == 0 ? _me = v : _other = v)),
          const SizedBox(height: 14),
          FilledButton(onPressed: () => context.read<LifeStore>().begin(_me, _other), child: const Text('Start day 1')),
          const Padding(padding: EdgeInsets.only(top: 10), child: Text('All characters are adults.', textAlign: TextAlign.center, style: mutedText)),
        ]),
      );
}

class OutcomeScreen extends StatelessWidget {
  const OutcomeScreen(this.o, this.move, this.scene, {super.key, this.pair = false});
  final Outcome o;
  final Move move;
  final String scene;
  final bool pair;

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LifeStore>();
    return Scaffold(
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Picture(
                    scene: scene,
                    ratio: .98,
                    room: 66,
                    labels: [Positioned(left: 14, right: 14, top: 18, child: Center(child: PaperLabel(o.title, size: 28, color: o.good ? AppColors.gold : AppColors.paper, tilt: -.05)))],
                    child: pair
                        ? PairView(a: move, b: move == wave ? idle : move, lookA: l.look, lookB: l.partner, facing: move == holdHands, gap: move == holdHands ? .9 : 1, mood: o.good ? 1 : 0, hearts: o.good && l.stage >= 2)
                        : FigureView(move, look: l.look, mood: o.good ? 1 : -1, ring: true, label: 'Your character')),
                const SizedBox(height: 18),
                Panel(child: Column(children: [for (final x in o.lines) Bullet(x)])),
              ]),
            ),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Continue')))),
          ]),
        ),
      ),
    );
  }
}

/// Buổi hẹn: hai tình huống nhỏ về lắng nghe và tôn trọng. Trả về tổng điểm.
class DateScreen extends StatefulWidget {
  const DateScreen(this.idea, {super.key});
  final DateIdea idea;

  @override
  State<DateScreen> createState() => _DateScreenState();
}

class _DateScreenState extends State<DateScreen> {
  int _i = 0, _sum = 0;
  int? _pick;
  // Đảo thứ tự để câu hay nhất không luôn nằm đầu.
  late final _order = [for (final t in widget.idea.talks) [for (var i = 0; i < t.choices.length; i++) i]..shuffle()];

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LifeStore>(), d = widget.idea, t = d.talks[_i], got = _pick == null ? null : t.choices[_pick!];
    final move = got != null && got.$2 == 2 && l.stage >= 2
        ? holdHands
        : switch (d.stat) { Stat.stamina => exerciseOf('run').move, Stat.flexibility => danceA, Stat.charm || Stat.strength => stroll, _ => idle };
    return Scaffold(
      appBar: AppBar(title: Text(d.name), leading: IconButton(tooltip: 'Leave', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: SafeArea(
        child: Narrow(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: [
                Picture(
                    scene: d.scene,
                    ratio: 1.15,
                    room: 52,
                    labels: [if (got != null) Positioned(left: 14, top: 14, child: PaperLabel(got.$2 == 2 ? 'PERFECT!' : got.$2 == 1 ? 'Okay' : 'Hmm...', size: 24, tilt: -.05, color: got.$2 == 2 ? AppColors.gold : AppColors.paper))],
                    child: PairView(a: move, b: move, lookA: l.look, lookB: l.partner, facing: move == holdHands, gap: move == holdHands ? .9 : 1, mood: got == null || got.$2 > 0 ? 1 : 0, hearts: got?.$2 == 2)),
                const SizedBox(height: 18),
                Text(t.line, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.35)),
                const SizedBox(height: 14),
                if (got == null)
                  for (final k in _order[_i]) Tile(title: t.choices[k].$1, onTap: () => setState(() {
                        _pick = k;
                        _sum += t.choices[k].$2;
                      }))
                else ...[
                  Text('You: ${got.$1}', style: mutedText.copyWith(fontSize: 18)),
                  const SizedBox(height: 10),
                  Panel(color: got.$2 == 2 ? AppColors.roseTint : AppColors.paper, child: Text(got.$3, style: const TextStyle(fontSize: 19, height: 1.4))),
                ],
              ]),
            ),
            if (got != null)
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed: () => _i + 1 < d.talks.length
                              ? setState(() {
                                  _i++;
                                  _pick = null;
                                })
                              : Navigator.pop(context, _sum),
                          child: const Text('Continue')))),
          ]),
        ),
      ),
    );
  }
}

/// Cửa hàng trong game, chỉ dùng xu kiếm được khi chơi.
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LifeStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Shop')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Text('You have ${l.coins} coins. Coins come from work in the game and are never sold for real money.', style: mutedText),
            const SizedBox(height: 12),
            for (final g in shop)
              Tile(
                  title: g.name,
                  subtitle: g.about,
                  color: l.has(g.id) ? AppColors.goldTint : AppColors.paper,
                  leading: IconBox(_gearIcons[g.id]!),
                  trailing: l.has(g.id) ? const Icon(Icons.check_circle, color: AppColors.teal, semanticLabel: 'Owned') : Text('${g.price}', semanticsLabel: '${g.price} coins', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: l.coins >= g.price ? AppColors.ink : AppColors.muted)),
                  onTap: l.has(g.id) ? null : () => toast(context, l.buy(g) ? '${g.name} is yours!' : 'You need ${g.price - l.coins} more coins.')),
          ]),
        ),
      ),
    );
  }
}

class CareerScreen extends StatelessWidget {
  const CareerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LifeStore>(), pro = context.watch<PremiumService>().isPremium;
    return Scaffold(
      appBar: AppBar(title: const Text('Career')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            const Text('Change any time. You keep your level in every job.', style: mutedText),
            const SizedBox(height: 12),
            for (final c in careers)
              Tile(
                  title: c.name,
                  subtitle: 'Needs ${c.needs.$1.label.toLowerCase()} and ${c.needs.$2.label.toLowerCase()}\n${c.titles.join(', ')}',
                  color: c.id == l.careerId ? AppColors.goldTint : AppColors.paper,
                  leading: IconBox(_careerIcons[c.id]!),
                  trailing: c.pro && !pro ? const ProBadge() : c.id == l.careerId ? const Icon(Icons.check_circle, color: AppColors.teal) : const Icon(Icons.chevron_right),
                  onTap: () {
                    if (c.pro && !pro) {
                      openPaywall(context, reason: 'Become a ${c.name.toLowerCase()}');
                      return;
                    }
                    l.setCareer(c.id);
                    Navigator.pop(context);
                  }),
          ]),
        ),
      ),
    );
  }
}
