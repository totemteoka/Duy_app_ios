import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/guide_quiz.dart';
import '../models/guides.dart';
import '../services/app_store.dart';
import '../services/beeper.dart';
import '../theme.dart';
import '../widgets/paper.dart';

/// Ba câu hỏi sau một bài đọc. Sai thì được giải thích ngay, không trừ gì.
class GuideQuizScreen extends StatefulWidget {
  const GuideQuizScreen(this.guide, {super.key, this.random});
  final Guide guide;
  final math.Random? random;

  @override
  State<GuideQuizScreen> createState() => _GuideQuizScreenState();
}

class _GuideQuizScreenState extends State<GuideQuizScreen> {
  late final List<Ask> _asks = guideQuiz[widget.guide.id]!;
  late List<List<String>> _options = _deal();
  int _i = 0, _score = 0;
  String? _picked;

  List<List<String>> _deal() {
    final r = widget.random ?? math.Random();
    return [for (final a in _asks) [...a.options]..shuffle(r)];
  }

  void _pick(String o) {
    if (_picked != null) return;
    final ok = o == _asks[_i].answer;
    if (context.read<AppStore>().sound) context.read<Beeper>().play(ok ? 'good' : 'miss');
    setState(() {
      _picked = o;
      if (ok) _score++;
    });
  }

  void _next() {
    setState(() {
      _i++;
      _picked = null;
    });
    if (_i == _asks.length) context.read<AppStore>().quizzed(widget.guide.id, _score);
  }

  @override
  Widget build(BuildContext context) {
    final over = _i >= _asks.length;
    return Scaffold(
      appBar: AppBar(title: Text(over ? 'Quick check' : 'Question ${_i + 1} of ${_asks.length}')),
      body: SafeArea(child: Narrow(child: over ? _result() : _question())),
    );
  }

  Widget _result() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            PaperLabel('$_score of ${_asks.length}', size: 40, color: AppColors.gold, tilt: -.04),
            const SizedBox(height: 24),
            Text(_score == _asks.length ? 'All right! You could explain this to a friend.' : 'Good that you checked. The explanations stick better than a perfect score.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.4)),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () => setState(() {
                      _options = _deal();
                      _i = _score = 0;
                    }),
                child: const Text('Try again')),
          ]),
        ),
      );

  Widget _question() {
    final q = _asks[_i], done = _picked != null;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), children: [
          Semantics(header: true, child: Text(q.question, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.3))),
          const SizedBox(height: 18),
          for (final o in _options[_i])
            Panel(
              color: done && o == q.answer ? AppColors.goldTint : AppColors.paper,
              onTap: done ? null : () => _pick(o),
              child: Row(children: [
                Expanded(child: Text(o, style: TextStyle(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600, color: done && o != q.answer ? AppColors.muted : AppColors.ink))),
                if (done && o == q.answer)
                  const Icon(Icons.check_circle, color: AppColors.teal, semanticLabel: 'Correct answer')
                else if (done && o == _picked)
                  const Icon(Icons.close, color: AppColors.muted, semanticLabel: 'Your answer, not correct'),
              ]),
            ),
          if (done) ...[
            const SizedBox(height: 4),
            Semantics(liveRegion: true, child: Bullet('${_picked == q.answer ? 'Right. ' : 'Not quite. '}${q.why}', icon: Icons.lightbulb_outline)),
          ],
        ]),
      ),
      if (done)
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: SizedBox(width: double.infinity, child: FilledButton(onPressed: _next, child: Text(_i + 1 < _asks.length ? 'Next' : 'See my score')))),
    ]);
  }
}
