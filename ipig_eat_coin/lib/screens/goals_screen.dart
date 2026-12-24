import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/goal.dart';
import '../models/money.dart';
import '../services/goal_store.dart';
import '../theme.dart';
import '../widgets/pig.dart';
import 'goal_editor.dart';
import 'home_screen.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  Future<void> _delete(BuildContext context, Goal g) async {
    final store = context.read<GoalStore>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${g.name}?'),
        content: const Text('The piggy and its whole history will be erased. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await store.delete(g.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('My piggies')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (store.active.length > 1) _total(store),
            for (final g in store.active) _tile(context, store, g),
            const SizedBox(height: 4),
            FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('New piggy'),
                onPressed: () => startNewGoal(context)),
            if (store.finished.isNotEmpty) ...[
              const Padding(
                  padding: EdgeInsets.fromLTRB(4, 28, 4, 10),
                  child: Text('Finished',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink))),
              for (final g in store.finished) _tile(context, store, g),
            ],
          ]),
        ),
      ),
    );
  }

  /// Tổng trong mọi heo đang nuôi, tách theo loại tiền.
  Widget _total(GoalStore store) {
    final sums = <String, int>{};
    for (final g in store.active) {
      sums.update(g.currencyCode, (v) => v + g.saved, ifAbsent: () => g.saved);
    }
    return Panel(
      child: Column(children: [
        const Text('In all piggies', style: TextStyle(color: AppColors.muted)),
        for (final s in sums.entries)
          Text(Currency.of(s.key).format(s.value),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
      ]),
    );
  }

  Widget _tile(BuildContext context, GoalStore store, Goal g) {
    final done = g.finishedAt != null;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
      onTap: done
          ? null
          : () {
              store.select(g.id);
              Navigator.pop(context);
            },
      child: Row(children: [
        CustomPaint(
            size: const Size.square(58),
            painter: PigPainter(
                skin: PigSkin.of(g.skin), outfit: g.outfit, fill: g.progress, happy: done || g.fedToday(store.now()))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(
                done
                    ? '${g.currency.format(g.saved)} on ${dateText(g.finishedAt!)}'
                    : '${g.currency.format(g.saved)} of ${g.currency.format(g.target)}',
                style: const TextStyle(color: AppColors.muted)),
            if (!done) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(value: g.progress, minHeight: 6, borderRadius: BorderRadius.circular(4)),
            ],
          ]),
        ),
        MergeSemantics(
            child: PopupMenuButton<String>(
          tooltip: 'Options for ${g.name}',
          onSelected: (v) => v == 'edit' ? push(context, GoalEditor(goal: g)) : _delete(context, g),
          itemBuilder: (_) => [
            if (!done) const PopupMenuItem(value: 'edit', child: Text('Edit')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        )),
      ]),
    );
  }
}
