import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/goal.dart';
import '../services/goal_store.dart';
import '../services/photo_store.dart';
import '../services/premium_service.dart';
import '../services/world_store.dart';
import '../theme.dart';
import '../widgets/pig.dart';
import 'amount_sheet.dart';
import 'awards_screen.dart';
import 'goal_editor.dart';
import 'goals_screen.dart';
import 'insights_screen.dart';
import 'learn_screen.dart';
import 'paywall_screen.dart';
import 'room_screen.dart';
import 'settings_screen.dart';
import 'share_card.dart';
import 'spending_screen.dart';

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => screen));

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Mở màn tạo heo. Bản miễn phí nuôi một heo một lúc.
Future<void> startNewGoal(BuildContext context, {GoalEditor editor = const GoalEditor()}) async {
  final store = context.read<GoalStore>();
  if (store.active.isNotEmpty && !context.read<PremiumService>().isPremium) {
    await openPaywall(context, reason: 'Raise as many piggies as you like with PRO.');
    if (!context.mounted || !context.read<PremiumService>().isPremium) return;
  }
  await push(context, editor);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.day = 0});

  /// Đổi khi sang ngày mới, để màn này vẽ lại.
  final int day;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>();
    final g = store.selected, waiting = context.watch<WorldStore>().waiting;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final fresh = store.takeFreshAwards();
      if (mounted && fresh.isNotEmpty) {
        toast(context, 'New badge: ${fresh.map((a) => a.name).join(', ')}');
      }
    });
    return Scaffold(
      body: switch (_tab) {
        1 => const SpendingTab(),
        2 => const RoomTab(),
        3 => const LearnTab(),
        4 => const AwardsTab(),
        _ => g == null ? _Welcome(hasFinished: store.finished.isNotEmpty) : _GoalView(goal: g, store: store),
      },
      bottomNavigationBar: NavigationBar(
        height: 66,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.savings_outlined), selectedIcon: Icon(Icons.savings), label: 'Piggy'),
          const NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Spending'),
          NavigationDestination(
              icon: Badge(
                  isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.cottage_outlined)),
              selectedIcon: const Icon(Icons.cottage),
              label: 'Room'),
          const NavigationDestination(
              icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school), label: 'Learn'),
          const NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: 'Awards'),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.hasFinished});
  final bool hasFinished;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: AppColors.header),
        child: SafeArea(
          child: Stack(children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const PigView(saved: 0, progress: 0.35, happy: true, skin: 0),
                    const SizedBox(height: 24),
                    Text(hasFinished ? 'Ready for the next one?' : 'Meet your piggy bank',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    const Text(
                        'Choose what you are saving for and when you need it. '
                        'Your piggy tells you how much to feed it each day.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 16, height: 1.4)),
                    const SizedBox(height: 28),
                    FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
                        onPressed: () => startNewGoal(context),
                        child: const Text('Set a savings goal')),
                    if (hasFinished)
                      TextButton(
                          onPressed: () => push(context, const GoalsScreen()),
                          child: const Text('See finished piggies', style: TextStyle(color: Colors.white))),
                  ]),
                ),
              ),
            ),
            Align(
                alignment: Alignment.topRight,
                child: IconButton(
                    tooltip: 'Settings',
                    color: Colors.white,
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () => push(context, const SettingsScreen()))),
          ]),
        ),
      );
}

class _GoalView extends StatelessWidget {
  const _GoalView({required this.goal, required this.store});
  final Goal goal;
  final GoalStore store;

  @override
  Widget build(BuildContext context) {
    final g = goal, now = store.now(), cur = g.currency;
    final streak = Goal.streakOf([...store.active, ...store.finished], now);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          decoration: const BoxDecoration(
              gradient: AppColors.header,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
          child: SafeArea(
            bottom: false,
            child: Narrow(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 22),
                child: Column(children: [
                  Row(children: [
                    IconButton(
                        tooltip: 'Insights',
                        color: Colors.white,
                        icon: const Icon(Icons.bar_chart_rounded),
                        onPressed: () {
                          store.world.mark('insights');
                          push(context, InsightsScreen(goalId: g.id));
                        }),
                    Expanded(
                      child: TextButton(
                        onPressed: () => push(context, const GoalsScreen()),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Flexible(
                              child: Text(g.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700))),
                          const Icon(Icons.expand_more, color: Colors.white),
                        ]),
                      ),
                    ),
                    IconButton(
                        tooltip: 'Settings',
                        color: Colors.white,
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => push(context, const SettingsScreen())),
                  ]),
                  PigView(
                      key: ValueKey(g.id),
                      saved: g.saved,
                      progress: g.progress,
                      happy: g.fedToday(now),
                      skin: g.skin,
                      outfit: g.outfit,
                      level: store.level,
                      size: 210),
                  const SizedBox(height: 12),
                  Text(cur.format(g.saved),
                      style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w800, height: 1.1)),
                  Text('of ${cur.format(g.target)}', style: const TextStyle(color: Colors.white, fontSize: 16)),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                            value: g.progress,
                            minHeight: 12,
                            color: AppColors.gold,
                            backgroundColor: Colors.black26)),
                  ),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                    _chip(Icons.pie_chart_outline, '${(g.progress * 100).floor()}%'),
                    _chip(Icons.event_outlined,
                        g.daysLeft(now) > 0 ? '${plural(g.daysLeft(now), 'day')} left' : 'Past the date'),
                    if (streak > 0) _chip(Icons.local_fire_department, '$streak-day streak'),
                    _chip(Icons.pets, 'Level ${store.level}'),
                  ]),
                ]),
              ),
            ),
          ),
        ),
        Narrow(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (g.reached)
                _Reached(goal: g)
              else if (g.isChallenge)
                _ChallengeBoard(goal: g, now: now)
              else
                _TodayCard(goal: g, now: now),
              if (g.reached && g.isChallenge) _ChallengeBoard(goal: g, now: now),
              if (g.recurring case final r? when !g.reached)
                Panel(
                  onTap: () => push(context, GoalEditor(goal: g)),
                  child: Row(children: [
                    const Icon(Icons.event_repeat, color: AppColors.teal),
                    const SizedBox(width: 14),
                    Expanded(child: Text('${cur.format(r.amount)} is added every ${r.every.name}, next on ${dateText(r.next)}')),
                  ]),
                ),
              if (PhotoStore.file(g.photo) case final f?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.file(f,
                          height: 200,
                          fit: BoxFit.cover,
                          semanticLabel: 'Photo of ${g.name}',
                          errorBuilder: (_, _, _) => const SizedBox())),
                ),
              if (g.entries.isNotEmpty) _History(goal: g),
              if (g.saved > 0)
                TextButton.icon(
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Share my progress'),
                    onPressed: () => push(context, ShareCardScreen(goal: g, level: store.level))),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 17, color: Colors.white),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ]),
      );
}

Future<void> _move(BuildContext context, Goal g, {required bool takeOut}) async {
  final store = context.read<GoalStore>();
  final r = await showAmountSheet(context, g, store.now(), takeOut: takeOut);
  if (r == null) return;
  HapticFeedback.mediumImpact();
  await store.addEntry(g.id, takeOut ? -r.$1 : r.$1, note: r.$2);
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.goal, required this.now});
  final Goal goal;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final g = goal, cur = g.currency;
    final left = g.leftToday(now), done = g.depositedOn(now), late = g.daysLeft(now) <= 0;
    final ahead = g.aheadBy(now);
    final (title, amount, sub) = late
        ? ('Still to save', cur.format(g.remaining), 'The date has passed. Move it to get a new daily amount.')
        : left > 0
            ? (
                done > 0 ? 'A little more today' : 'Feed your piggy today',
                cur.format(left),
                done > 0
                    ? '${cur.format(done)} of ${cur.format(g.quotaToday(now))} done today'
                    : 'Then ${cur.format(g.target)} is ready by ${dateText(g.end)}'
              )
            : (
                'Piggy is full for today',
                cur.format(done),
                g.daysLeft(now) > 1
                    ? 'From tomorrow: ${cur.format(g.quotaOn(addDays(now, 1)))} a day'
                    : 'See you tomorrow!'
              );
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(amount,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.ink)),
        Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.35)),
        if (!late && ahead != 0) ...[
          const SizedBox(height: 8),
          Text(
              ahead > 0
                  ? '${cur.format(ahead)} ahead of plan'
                  : '${cur.format(-ahead)} behind plan, already spread over the days left',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: ahead > 0 ? AppColors.teal : const Color(0xFFB4532A), fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
            icon: const Icon(Icons.savings),
            label: const Text('Feed the piggy'),
            onPressed: () => _move(context, g, takeOut: false)),
        const SizedBox(height: 8),
        if (late)
          OutlinedButton(
              onPressed: () => push(context, GoalEditor(goal: g)), child: const Text('Change the date'))
        else if (g.saved > 0)
          TextButton(onPressed: () => _move(context, g, takeOut: true), child: const Text('Take money out')),
      ]),
    );
  }
}

class _Reached extends StatelessWidget {
  const _Reached({required this.goal});
  final Goal goal;

  @override
  Widget build(BuildContext context) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('You did it!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          Text('${goal.currency.format(goal.saved)} saved for ${goal.name}.',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 16)),
          const SizedBox(height: 16),
          FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
              icon: const Icon(Icons.celebration),
              label: const Text('Break the piggy'),
              onPressed: () => push(context, CelebrationScreen(goal: goal))),
          if (!goal.isChallenge)
            TextButton(
                onPressed: () => push(context, GoalEditor(goal: goal)),
                child: const Text('Keep going with a bigger goal')),
        ]),
      );
}

/// Đập heo: ăn mừng rồi chuyển heo sang mục đã xong.
class CelebrationScreen extends StatelessWidget {
  const CelebrationScreen({super.key, required this.goal});
  final Goal goal;

  @override
  Widget build(BuildContext context) {
    final days = daysBetween(goal.start, context.read<GoalStore>().now()) + 1;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.header),
        child: Stack(children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(children: [
                  PigView(saved: goal.saved, progress: 1, happy: true, skin: goal.skin, outfit: goal.outfit),
                  const SizedBox(height: 20),
                  Text(goal.currency.format(goal.saved),
                      style: const TextStyle(color: AppColors.gold, fontSize: 44, fontWeight: FontWeight.w800)),
                  Text('${goal.name}, saved in ${plural(days, 'day')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 18)),
                  const SizedBox(height: 28),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        await context.read<GoalStore>().breakPiggy(goal.id);
                        nav.popUntil((r) => r.isFirst);
                      },
                      child: const Text('Finish and enjoy it')),
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Not yet', style: TextStyle(color: Colors.white))),
                ]),
              ),
            ),
          ),
          if (!MediaQuery.disableAnimationsOf(context)) const Positioned.fill(child: Confetti()),
        ]),
      ),
    );
  }
}

/// Bảng ô của thử thách 52 tuần / 100 phong bì.
class _ChallengeBoard extends StatelessWidget {
  const _ChallengeBoard({required this.goal, required this.now});
  final Goal goal;
  final DateTime now;

  Future<void> _tap(BuildContext context, int n) async {
    final g = goal, store = context.read<GoalStore>();
    final amount = g.currency.format(g.slotValue(n));
    final filled = g.filledSlots.contains(n);
    final what = g.slotName(n);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(what),
        content: Text(filled ? 'Take $amount back out and empty this one?' : 'Put $amount in the piggy?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true), child: Text(filled ? 'Empty it' : 'Save $amount')),
        ],
      ),
    );
    if (ok != true) return;
    if (filled) {
      await store.removeEntry(g.id, g.entries.firstWhere((e) => e.slot == n).id);
    } else {
      HapticFeedback.mediumImpact();
      await store.addEntry(g.id, g.slotValue(n), slot: n, note: what);
    }
  }

  /// Rút ngẫu nhiên một phong bì chưa mở.
  void _surprise(BuildContext context) {
    final free = [for (var n = 1; n <= goal.slots; n++) if (!goal.filledSlots.contains(n)) n];
    if (free.isNotEmpty) _tap(context, free[math.Random().nextInt(free.length)]);
  }

  @override
  Widget build(BuildContext context) {
    final g = goal, weekly = g.hasSchedule, week = g.slotOn(now);
    final fed = g.fedToday(now);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            weekly
                ? (fed ? '${g.slotName(week)} is done' : '${g.slotName(week)}: save ${g.currency.format(g.slotValue(week))}')
                : (g.kind == GoalKind.custom
                    ? (fed ? 'On track for today' : 'Pick any box today')
                    : (fed ? 'Envelope done for today' : 'Pick any envelope today')),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 4),
        Text('${g.filledSlots.length} of ${g.slots} done. Tap a number to fill it.',
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        if (g.kind == GoalKind.noSpend30)
          const Text('Fill a day only if you bought nothing you did not need.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        if (!g.hasSchedule && !g.reached) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
              icon: const Icon(Icons.casino_outlined),
              label: const Text('Surprise me'),
              onPressed: () => _surprise(context)),
        ],
        const SizedBox(height: 14),
        GridView.extent(
          padding: EdgeInsets.zero,
          maxCrossAxisExtent: 56,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var n = 1; n <= g.slots; n++)
              Semantics(
                button: true,
                label: '${g.slotName(n)}, ${g.filledSlots.contains(n) ? 'done' : 'empty'}',
                excludeSemantics: true,
                child: Material(
                  color: g.filledSlots.contains(n) ? AppColors.gold : AppColors.background,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: weekly && n == week
                          ? const BorderSide(color: AppColors.teal, width: 2.5)
                          : BorderSide.none),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _tap(context, n),
                    child: Center(
                        child: Text('$n',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink))),
                  ),
                ),
              ),
          ],
        ),
      ]),
    );
  }
}

class _History extends StatefulWidget {
  const _History({required this.goal});
  final Goal goal;

  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  bool _all = false;

  Future<void> _delete(Entry e) async {
    final store = context.read<GoalStore>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text('${widget.goal.currency.format(e.amount)} on ${dateText(e.at)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final done = await store.removeEntry(widget.goal.id, e.id);
    if (!done && mounted) toast(context, 'Some of this money was already taken out, so it cannot be deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.goal.entries.reversed.toList();
    final shown = _all ? list : list.take(5).toList();
    return Panel(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Text('History', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink))),
        for (final e in shown)
          ListTile(
            leading: Icon(e.amount > 0 ? Icons.add_circle : Icons.remove_circle,
                color: e.amount > 0 ? AppColors.teal : const Color(0xFFB4532A)),
            title: Text(widget.goal.currency.format(e.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text([dateText(e.at), if (e.note.isNotEmpty) e.note].join(' · ')),
            trailing: IconButton(
                tooltip: 'Delete entry', icon: const Icon(Icons.close, size: 20), onPressed: () => _delete(e)),
          ),
        if (list.length > 5)
          Center(
              child: TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'Show less' : 'Show all ${list.length}'))),
      ]),
    );
  }
}
