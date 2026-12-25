import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/badges.dart';
import '../services/app_store.dart';
import '../theme.dart';
import '../widgets/paper.dart';
import 'actions.dart';
import 'report_screen.dart';
import '../widgets/profile_form.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>(), now = s.now;
    final weeks = [for (var i = 7; i >= 0; i--) weekStart(addDays(now, -7 * i))];
    final mins = [for (final w in weeks) s.weekMinutes(w).toDouble()];
    final weights = s.weights(120);
    final recent = [
      for (var i = 0; i < 30; i++)
        for (final x in s.day(addDays(now, -i)).sessions.reversed) (addDays(now, -i), x, i == 0),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Panel(
              child: Row(children: [
                _stat('${s.weekMinutes(now)}', 'minutes this week'),
                _stat('${s.activeDays(now)}/${s.profile.weekly}', 'training days'),
                _stat('${s.weekStreak}', s.weekStreak == 1 ? 'week on goal' : 'weeks on goal'),
              ]),
            ),
            Tile(title: 'Body report', leading: const IconBox(Icons.insights_outlined), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, const ReportScreen())),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Minutes per week', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const Text('Health bodies suggest at least 150 moderate minutes. The line shows it. Tap a bar for its week.', style: mutedText),
                const SizedBox(height: 14),
                Chart(values: mins, labels: [for (final w in weeks) shortDate(w)], unit: 'min', line: 150),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(child: Text('Weight', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  IconButton.outlined(tooltip: 'Add weight', onPressed: () => _weigh(context, s), icon: const Icon(Icons.add)),
                ]),
                if (weights.length < 2)
                  Text(weights.isEmpty ? 'Weigh yourself once a week, same day, same time. Daily ups and downs are mostly water.' : '${s.profile.weight(weights.first.$2)} on ${shortDate(weights.first.$1)}. Add one more to see a line.', style: mutedText)
                else
                  Chart(
                      values: [for (final w in weights) s.profile.metric ? w.$2 : w.$2 * 2.20462],
                      labels: [for (final w in weights) shortDate(w.$1)],
                      unit: s.profile.metric ? 'kg' : 'lb', bars: false, digits: 1),
              ]),
            ),
            Heading('Badges', trailing: Text('${awards.where((a) => a.value(s) >= a.goal).length} of ${awards.length}', style: mutedText)),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [for (final a in awards) _award(a, a.value(s))]),
            ),
            const Heading('Last 30 days'),
            if (recent.isEmpty) const Text('Your workouts and sports will show up here.', style: mutedText),
            for (final (d, x, today) in recent)
              Tile(
                  title: x.name,
                  subtitle: '${shortDate(d)}, ${x.minutes} min${s.profile.minor ? '' : ', about ${x.kcal} kcal'}',
                  leading: const IconBox(Icons.check, size: 40),
                  trailing: today
                      ? IconButton(tooltip: 'Remove ${x.name}', icon: const Icon(Icons.close), onPressed: () {
                          s.removeSession(x);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text('${x.name} removed'), action: SnackBarAction(label: 'Undo', onPressed: () => s.addSession(x))));
                        })
                      : null),
          ]),
        ),
      ),
    );
  }

  Widget _award(Award a, int v) {
    final done = v >= a.goal;
    return MergeSemantics(
      child: ListTile(
        leading: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: done ? AppColors.gold : Colors.transparent, shape: BoxShape.circle, border: Border.all(color: done ? AppColors.ink : AppColors.line, width: 2)),
            child: Icon(a.icon, color: done ? AppColors.ink : AppColors.muted)),
        title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(a.how, style: mutedText),
        trailing: done ? const Icon(Icons.check_circle, color: AppColors.teal, semanticLabel: 'Earned') : Text('$v/${a.goal}', style: mutedText),
      ),
    );
  }

  Widget _stat(String v, String k) => Expanded(
        child: MergeSemantics(
          child: Column(children: [
            Text(v, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text(k, textAlign: TextAlign.center, style: mutedText),
          ]),
        ),
      );

  void _weigh(BuildContext context, AppStore s) {
    var kg = s.profile.kg;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              NumberRow(label: 'Weight today', text: s.profile.weight(kg), value: kg, min: 30, max: 200, step: s.profile.metric ? .1 : .090718, onChanged: (v) => set(() => kg = v)),
              const SizedBox(height: 10),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () {
                        s.setWeight(kg);
                        Navigator.pop(c);
                      },
                      child: const Text('Save'))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Biểu đồ một chuỗi: cột hoặc đường. Chạm hay kéo để xem từng giá trị.
class Chart extends StatefulWidget {
  const Chart({super.key, required this.values, required this.labels, required this.unit, this.line, this.bars = true, this.digits = 0});
  final List<double> values;
  final List<String> labels;
  final String unit;
  final double? line;
  final bool bars;
  final int digits;

  @override
  State<Chart> createState() => _ChartState();
}

class _ChartState extends State<Chart> {
  int? _pick;

  @override
  Widget build(BuildContext context) {
    final n = widget.values.length, i = math.min(_pick ?? n - 1, n - 1);
    String at(int k) => '${widget.labels[k]}: ${widget.values[k].toStringAsFixed(widget.digits)} ${widget.unit}';
    return Semantics(
      label: [for (var k = 0; k < n; k++) at(k)].join(', '),
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(at(i), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (_, box) {
          void hit(Offset p) {
            final x = p.dx / box.maxWidth;
            setState(() => _pick = (widget.bars ? (x * n).floor() : (x * (n - 1)).round()).clamp(0, n - 1));
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => hit(d.localPosition),
            onHorizontalDragUpdate: (d) => hit(d.localPosition),
            child: CustomPaint(size: Size(box.maxWidth, 150), painter: _ChartPainter(widget.values, i, widget.line, widget.bars)),
          );
        }),
        const SizedBox(height: 6),
        SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [Text(widget.labels.first, style: mutedText), Text(widget.labels.last, style: mutedText)])),
      ]),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.v, this.pick, this.line, this.bars);
  final List<double> v;
  final int pick;
  final double? line;
  final bool bars;

  @override
  void paint(Canvas c, Size s) {
    var lo = bars ? 0.0 : v.reduce(math.min), hi = math.max(v.reduce(math.max), line ?? 0);
    // Cân nặng dao động nhỏ thì không phóng to thành núi: khung ít nhất 4 đơn vị.
    if (!bars) {
      final mid = (lo + hi) / 2, half = math.max(2.0, (hi - lo) * .6);
      lo = mid - half;
      hi = mid + half;
    } else {
      hi = math.max(hi * 1.08, 10);
    }
    double y(double x) => s.height - (x - lo) / (hi - lo) * s.height;
    c.drawLine(Offset(0, s.height), Offset(s.width, s.height), Paint()..color = AppColors.line..strokeWidth = 1.5);
    final p = Paint()..color = AppColors.teal;
    if (bars) {
      final w = s.width / v.length;
      for (final (i, x) in v.indexed) {
        if (x <= 0) continue;
        c.drawRRect(
            RRect.fromLTRBAndCorners(i * w + w * .2, y(x), (i + 1) * w - w * .2, s.height, topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
            Paint()..color = i == pick ? AppColors.teal : AppColors.teal.withValues(alpha: .45));
      }
      if (line != null) {
        for (var x = 0.0; x < s.width; x += 9) {
          c.drawLine(Offset(x, y(line!)), Offset(x + 5, y(line!)), Paint()..color = AppColors.ink..strokeWidth = 1.4);
        }
      }
      return;
    }
    Offset at(int i) => Offset(8 + (s.width - 16) * i / (v.length - 1), y(v[i]));
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    c.drawLine(Offset(at(pick).dx, 0), Offset(at(pick).dx, s.height), Paint()..color = AppColors.line..strokeWidth = 1.5);
    c.drawPath(path, Paint()..color = AppColors.teal..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeJoin = StrokeJoin.round);
    c.drawCircle(at(pick), 8, Paint()..color = AppColors.paper);
    c.drawCircle(at(pick), 6, p);
  }

  @override
  bool shouldRepaint(_ChartPainter o) => o.pick != pick || o.v != v;
}
