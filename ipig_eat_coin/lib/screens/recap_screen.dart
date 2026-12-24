import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/awards.dart';
import '../models/expense.dart';
import '../models/money.dart';
import '../services/goal_store.dart';
import '../theme.dart';
import '../widgets/bars.dart';
import 'loans_screen.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Nhìn lại một năm: tiền để dành, ngày cho ăn, chi tiêu.
class RecapScreen extends StatefulWidget {
  const RecapScreen({super.key});

  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  int _back = 0;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>(), spend = store.spend, year = store.now().year - _back;
    final goals = [...store.active, ...store.finished];
    final perMonth = <String, List<int>>{}; // tiền tách theo loại, vì không quy đổi được
    for (final g in goals) {
      for (final e in g.entries.where((e) => e.at.year == year)) {
        (perMonth[g.currencyCode] ??= List.filled(12, 0))[e.at.month - 1] += e.amount;
      }
    }
    final days = {for (final d in feedDaysOf(goals)) if (d.year == year) d};
    final cats = <String, int>{};
    for (final e in spend.items.where((e) => e.at.year == year)) {
      cats.update(e.category, (v) => v + e.amount, ifAbsent: () => e.amount);
    }
    final top = cats.entries.isEmpty ? null : cats.entries.reduce((a, b) => b.value > a.value ? b : a);
    final spent = cats.values.fold(0, (a, b) => a + b);
    const title = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink);
    return Scaffold(
      appBar: AppBar(title: Text('Your $year'), actions: [
        IconButton(
            tooltip: 'Previous year',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _back++)),
        IconButton(
            tooltip: 'Next year',
            icon: const Icon(Icons.chevron_right),
            onPressed: _back == 0 ? null : () => setState(() => _back--)),
      ]),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Panel(
              child: Column(children: [
                for (final m in perMonth.entries)
                  FactRow('Saved', Currency.of(m.key).format(m.value.fold(0, (a, b) => a + b)), strong: true),
                FactRow('Days you fed a piggy', '${days.length}'),
                FactRow('Longest streak', plural(bestStreakIn(days), 'day')),
                FactRow('Piggies finished', '${goals.where((g) => g.finishedAt?.year == year).length}'),
                if (top != null) ...[
                  FactRow('Spent', spend.currency.format(spent)),
                  FactRow('Most went to', '${SpendCategory.of(top.key).name}, ${spend.currency.format(top.value)}'),
                ],
                FactRow('Badges won', '${store.awards.values.where((d) => d.year == year).length}'),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Every day you fed a piggy', style: title),
                const SizedBox(height: 12),
                Semantics(
                  label: '${days.length} days in $year',
                  child: AspectRatio(aspectRatio: 34 / 13, child: CustomPaint(painter: _YearPainter(year, days))),
                ),
              ]),
            ),
            for (final m in perMonth.entries)
              BarsPanel(
                  title: perMonth.length == 1 ? 'Saved by month' : 'Saved by month, ${m.key}',
                  // Tháng lấy ra nhiều hơn bỏ vào thì cột bằng 0.
                  bars: [for (final (i, v) in m.value.indexed) (_mon[i].substring(0, 1), v < 0 ? 0 : v)],
                  money: Currency.of(m.key).format),
          ]),
        ),
      ),
    );
  }
}

/// 12 hàng tháng, mỗi hàng 31 ô.
class _YearPainter extends CustomPainter {
  _YearPainter(this.year, this.days);
  final int year;
  final Set<DateTime> days;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 34;
    for (var m = 1; m <= 12; m++) {
      final tp = TextPainter(
          text: TextSpan(
              text: _mon[m - 1], style: TextStyle(fontSize: u * 0.85, color: AppColors.muted)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(0, (m - 1) * u * 1.08));
      for (var d = 1; d <= DateTime(year, m + 1, 0).day; d++) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH((d + 1.9) * u, (m - 1) * u * 1.08 + u * 0.08, u * 0.84, u * 0.84), Radius.circular(u * 0.22)),
            Paint()..color = days.contains(DateTime(year, m, d)) ? AppColors.gold : const Color(0xFFE3EEEB));
      }
    }
  }

  @override
  bool shouldRepaint(_YearPainter o) => o.year != year || o.days.length != days.length;
}
