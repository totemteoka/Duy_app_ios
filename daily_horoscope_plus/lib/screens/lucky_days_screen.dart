import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/horoscope_engine.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/common.dart';

enum _Focus { overall, love, career, money }

/// Lịch tháng: ngày tốt cho tình yêu, công việc, tiền bạc (PRO).
class LuckyDaysScreen extends StatefulWidget {
  const LuckyDaysScreen({super.key});

  @override
  State<LuckyDaysScreen> createState() => _LuckyDaysScreenState();
}

class _LuckyDaysScreenState extends State<LuckyDaysScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  _Focus _focus = _Focus.overall;
  int? _signIndex;

  int _score(Reading r) => switch (_focus) {
        _Focus.overall => r.overall * 2 + r.love + r.career + r.money + r.health,
        _Focus.love => r.love * 3 + r.overall,
        _Focus.career => r.career * 3 + r.overall,
        _Focus.money => r.money * 3 + r.overall,
      };

  @override
  Widget build(BuildContext context) {
    final mySign = context.watch<ProfileService>().sign;
    final sign = zodiacSigns[_signIndex ?? mySign?.index ?? 0];
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final readings = [
      for (var d = 1; d <= days; d++) HoroscopeEngine.reading(sign, Period.today, now: DateTime(_month.year, _month.month, d)),
    ];
    final scores = [for (final r in readings) _score(r)];
    final best = [for (var i = 0; i < days; i++) i]..sort((a, b) => scores[b].compareTo(scores[a]));
    final top = best.take(5).toSet();
    final lo = scores.reduce((a, b) => a < b ? a : b), hi = scores.reduce((a, b) => a > b ? a : b);
    double level(int v) => hi == lo ? 0.5 : (v - lo) / (hi - lo);
    final today = DateTime.now();
    final lead = DateTime(_month.year, _month.month, 1).weekday - 1;
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November',
      'December'
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Lucky Days')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: adaptiveMaxWidth(context)),
          child: AdaptiveListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            Row(children: [
              SignBadge(sign, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButton<int>(
                  value: sign.index,
                  isExpanded: true,
                  underline: const SizedBox(),
                  items: [for (final s in zodiacSigns) DropdownMenuItem(value: s.index, child: Text(s.name))],
                  onChanged: (v) => setState(() => _signIndex = v),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            SegmentedButton<_Focus>(
              segments: const [
                ButtonSegment(value: _Focus.overall, label: Text('All'), icon: Icon(Icons.auto_awesome, size: 16)),
                ButtonSegment(value: _Focus.love, label: Text('Love'), icon: Icon(Icons.favorite, size: 16)),
                ButtonSegment(value: _Focus.career, label: Text('Work'), icon: Icon(Icons.work, size: 16)),
                ButtonSegment(value: _Focus.money, label: Text('Money'), icon: Icon(Icons.savings, size: 16)),
              ],
              selected: {_focus},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _focus = s.first),
            ),
            const SizedBox(height: 12),
            ProGate(
              reason: 'Plan your month with Lucky Days – PRO',
              previewHeight: 420,
              child: Panel(
                child: Column(children: [
                  Row(children: [
                    IconButton(
                      onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text('${months[_month.month - 1]} ${_month.year}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ]),
                  Row(children: [
                    for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                      Expanded(
                          child: Text(w, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))),
                  ]),
                  const SizedBox(height: 6),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: MediaQuery.sizeOf(context).width > 700 ? 1.8 : 1,
                    children: [
                      for (var i = 0; i < lead; i++) const SizedBox(),
                      for (var i = 0; i < days; i++)
                        _DayCell(
                          day: i + 1,
                          level: level(scores[i]),
                          isTop: top.contains(i),
                          isToday: today.year == _month.year && today.month == _month.month && today.day == i + 1,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.star_rounded, color: AppColors.gold, size: 18),
                    SizedBox(width: 4),
                    Text('Best days of the month', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  ]),
                ]),
              ),
            ),
            const ColumnBreak(),
            const SectionTitle('Your best days'),
            ProGate(
              reason: 'Unlock your best days with PRO',
              previewHeight: 200,
              child: Panel(
                child: Column(children: [
                  for (final i in best.take(5).toList()..sort())
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        const Icon(Icons.star_rounded, color: AppColors.gold, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(formatDate(DateTime(_month.year, _month.month, i + 1)),
                              style: const TextStyle(color: AppColors.text)),
                        ),
                        Text('Lucky ${readings[i].luckyNumber} · ${readings[i].luckyColor}',
                            style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      ]),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.level, required this.isTop, required this.isToday});
  final int day;

  /// 0..1 so với các ngày khác trong tháng.
  final double level;
  final bool isTop, isToday;

  @override
  Widget build(BuildContext context) {
    final alpha = 0.08 + level * 0.72;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.goldDeep.withValues(alpha: alpha.clamp(0, 0.8)),
        borderRadius: BorderRadius.circular(10),
        border: isToday ? Border.all(color: Colors.white, width: 1.5) : null,
      ),
      child: Stack(children: [
        Center(
          child: Text('$day',
              style: TextStyle(
                  color: level >= 0.6 ? Colors.black : AppColors.text, fontWeight: isTop ? FontWeight.w800 : FontWeight.w500)),
        ),
        if (isTop)
          const Positioned(
              top: 2, right: 3, child: Icon(Icons.star_rounded, size: 12, color: Colors.white)),
      ]),
    );
  }
}
