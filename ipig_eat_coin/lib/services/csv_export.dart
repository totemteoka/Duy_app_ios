import '../models/expense.dart';
import '../models/goal.dart';
import 'spend_store.dart';

String _cell(String s) {
  // Excel coi ô bắt đầu bằng = + - @ là công thức.
  if (RegExp(r'^[=+\-@\t]').hasMatch(s)) s = "'$s";
  return s.contains(RegExp('[",\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Mọi khoản tiết kiệm và chi tiêu trong một bảng, cũ nhất trước.
String buildCsv(Iterable<Goal> goals, SpendStore spend) {
  final rows = <(DateTime, List<String>)>[
    for (final g in goals)
      for (final e in g.entries)
        (
          e.at,
          [
            e.amount > 0 ? 'Saved' : 'Taken out',
            _cell(g.name),
            g.currency.plainText(e.amount),
            g.currencyCode,
            _cell(e.note)
          ]
        ),
    for (final e in spend.items)
      (
        e.at,
        [
          'Spent',
          SpendCategory.of(e.category).name,
          spend.currency.plainText(-e.amount),
          spend.currencyCode,
          _cell(e.note)
        ]
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    'Date,Type,Piggy or category,Amount,Currency,Note',
    for (final (d, r) in rows) [_date(d), ...r].join(','),
  ].join('\r\n');
}
