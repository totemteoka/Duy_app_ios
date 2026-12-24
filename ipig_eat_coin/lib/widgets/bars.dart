import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Biểu đồ cột có tổng ở trên.
class BarsPanel extends StatelessWidget {
  const BarsPanel({super.key, required this.title, required this.bars, required this.money});
  final String title;
  final List<(String, int)> bars;
  final String Function(int) money;

  @override
  Widget build(BuildContext context) {
    final top = bars.fold(0, (m, b) => math.max(m, b.$2));
    final total = bars.fold(0, (s, b) => s + b.$2);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: AppColors.muted)),
        Text(money(total),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 14),
        SizedBox(
          height: 130,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (label, v) in bars)
              Expanded(
                child: Semantics(
                  label: '$label ${money(v)}',
                  excludeSemantics: true,
                  child: Column(children: [
                    // Cột chiếm phần còn lại sau nhãn, nên chữ to không làm tràn.
                    Expanded(
                      child: FractionallySizedBox(
                        alignment: Alignment.bottomCenter,
                        heightFactor: top == 0 || v == 0 ? 0.04 : 0.08 + 0.92 * v / top,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                              color: v == 0 ? const Color(0xFFD5E4E1) : AppColors.teal,
                              borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
