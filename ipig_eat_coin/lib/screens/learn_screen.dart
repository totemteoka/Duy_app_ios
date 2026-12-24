import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/lessons.dart';
import '../models/money.dart';
import '../models/tools.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../services/world_store.dart';
import '../theme.dart';
import 'goal_editor.dart';
import 'home_screen.dart';
import 'loans_screen.dart';
import 'paywall_screen.dart';
import 'room_screen.dart';
import 'spend_sheets.dart';

const _title = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink);

/// Bài học ngắn và các máy tính.
class LearnTab extends StatelessWidget {
  const LearnTab({super.key});

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WorldStore>(), pro = context.watch<PremiumService>().isPremium;
    return Scaffold(
      appBar: AppBar(title: const Text('Learn')),
      body: Narrow(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${w.lessonsDone} of ${Chapter.lessonCount} lessons done', style: _title),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                  value: w.lessonsDone / Chapter.lessonCount,
                  minHeight: 10,
                  color: AppColors.gold,
                  backgroundColor: AppColors.background,
                  borderRadius: BorderRadius.circular(6)),
            ]),
          ),
          for (final c in Chapter.all) _chapter(context, w, c, open: c.free || pro),
          const Padding(padding: EdgeInsets.fromLTRB(4, 12, 4, 10), child: Text('Calculators', style: _title)),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              for (final t in Tool.all)
                MergeSemantics(
                  child: ListTile(
                      leading: Icon(t.icon, color: AppColors.teal),
                      title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(t.about),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => push(context, ToolScreen(tool: t))),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _chapter(BuildContext context, WorldStore w, Chapter c, {required bool open}) => Panel(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(children: [
              Icon(c.icon, color: AppColors.teal),
              const SizedBox(width: 12),
              Expanded(child: Text(c.name, style: _title)),
              if (!open) const ProBadge(),
            ]),
          ),
          for (final l in c.lessons)
            MergeSemantics(
              child: ListTile(
                  title: Text(l.title),
                  trailing: Icon(
                      w.learned(l)
                          ? Icons.check_circle
                          : open
                              ? Icons.chevron_right
                              : Icons.lock_outline,
                      color: w.learned(l) ? AppColors.teal : AppColors.muted),
                  onTap: () => open
                      ? push(context, LessonScreen(lesson: l))
                      : openPaywall(context, reason: 'Open all ${Chapter.lessonCount} money lessons.')),
            ),
        ]),
      );
}

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.lesson});
  final Lesson lesson;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int? _pick;
  int _won = 0;

  Future<void> _answer(int i) async {
    if (_pick == widget.lesson.right) return;
    setState(() => _pick = i);
    if (i != widget.lesson.right) return;
    HapticFeedback.mediumImpact();
    final n = await context
        .read<WorldStore>()
        .finishLesson(widget.lesson, pro: context.read<PremiumService>().isPremium);
    if (mounted) setState(() => _won = n);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lesson, right = _pick == l.right;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), children: [
            Text(l.title,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink, height: 1.2)),
            const SizedBox(height: 16),
            for (final p in l.body)
              Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(p, style: const TextStyle(fontSize: 17, height: 1.5, color: AppColors.ink))),
            const SizedBox(height: 6),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l.question,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 12),
                for (final (i, a) in l.answers.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.all(14),
                          foregroundColor: AppColors.ink,
                          alignment: Alignment.centerLeft,
                          backgroundColor: _pick != i
                              ? null
                              : right
                                  ? AppColors.gold.withValues(alpha: 0.45)
                                  : const Color(0xFFFBE1D8)),
                      onPressed: () => _answer(i),
                      child: Row(children: [
                        Expanded(child: Text(a)),
                        if (_pick == i) Icon(right ? Icons.check : Icons.close, color: right ? AppColors.teal : rust),
                      ]),
                    ),
                  ),
                if (_pick != null)
                  Text(right ? l.why : 'Not quite. Have another go.',
                      style: const TextStyle(fontSize: 16, height: 1.4, color: AppColors.ink)),
                if (right) ...[
                  if (_won > 0) ...[
                    const SizedBox(height: 12),
                    Row(children: [const Text('You earned '), Acorns(_won, size: 18)]),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class ToolScreen extends StatefulWidget {
  const ToolScreen({super.key, required this.tool});
  final Tool tool;

  @override
  State<ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends State<ToolScreen> {
  late final _text = [for (final _ in widget.tool.fields) TextEditingController()];
  late final Currency _cur;

  @override
  void initState() {
    super.initState();
    final store = context.read<GoalStore>();
    _cur = Currency.of(store.selected?.currencyCode ?? store.spend.currencyCode);
    WidgetsBinding.instance.addPostFrameCallback((_) => store.world.mark('tool'));
  }

  @override
  void dispose() {
    for (final c in _text) {
      c.dispose();
    }
    super.dispose();
  }

  num? _value(int i) {
    final f = widget.tool.fields[i], t = _text[i].text.trim();
    if (t.isEmpty && f.optional) return 0;
    switch (f.kind) {
      case FieldKind.money:
        return _cur.parse(t);
      case FieldKind.percent:
        final r = parseRate(t);
        return r != null && r <= 100 ? r : null;
      case FieldKind.count:
        final n = int.tryParse(t);
        return n != null && n > 0 && n <= f.max ? n : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tool, v = [for (var i = 0; i < t.fields.length; i++) _value(i)];
    final r = v.contains(null) ? null : t.compute([for (final x in v) x!], _cur);
    String? error(int i) {
      if (_text[i].text.trim().isEmpty || v[i] != null) return null;
      return switch (t.fields[i].kind) {
        FieldKind.money => 'Enter an amount above zero',
        FieldKind.percent => 'Enter a number from 0 to 100',
        FieldKind.count => 'Enter a whole number from 1 to ${t.fields[i].max}',
      };
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.name)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            for (final (i, f) in t.fields.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: f.kind == FieldKind.money
                    ? MoneyField(
                        key: Key('tool$i'),
                        controller: _text[i],
                        currency: _cur,
                        label: f.optional ? '${f.label} (optional)' : f.label,
                        error: error(i),
                        onChanged: (_) => setState(() {}))
                    : TextField(
                        key: Key('tool$i'),
                        controller: _text[i],
                        keyboardType: TextInputType.numberWithOptions(decimal: f.kind == FieldKind.percent),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                            labelText: f.label,
                            suffixText: f.kind == FieldKind.percent ? '%' : null,
                            errorText: error(i))),
              ),
            if (r != null)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(r.lines.first.$1, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                  Text(r.lines.first.$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.teal)),
                  const SizedBox(height: 8),
                  for (final (a, b) in r.lines.skip(1)) FactRow(a, b),
                  if (r.note != null) ...[
                    const SizedBox(height: 6),
                    Text(r.note!, style: const TextStyle(color: AppColors.muted, height: 1.35)),
                  ],
                  if (r.goal != null) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                        icon: const Icon(Icons.savings),
                        label: const Text('Make it a piggy'),
                        onPressed: () => startNewGoal(context,
                            editor: GoalEditor(name: r.goalName, target: r.goal, currencyCode: _cur.code))),
                  ],
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
