import 'dart:math' as math;

import 'goal.dart';

enum Every { day, week, month, year }

/// Khoản để dành tự lặp lại. App chỉ ghi sổ giúp, không chuyển tiền thật.
class Recurring {
  const Recurring({required this.every, required this.amount, required this.first, this.done = 0});
  final Every every;
  final int amount;

  /// Ngày của lần đầu tiên; các lần sau tính từ đây nên ngày 31 không bị trôi thành 28.
  final DateTime first;

  /// Đã qua bao nhiêu lần.
  final int done;

  DateTime occurrence(int n) {
    switch (every) {
      case Every.day:
        return addDays(first, n);
      case Every.week:
        return addDays(first, 7 * n);
      case Every.month:
        final last = DateTime(first.year, first.month + n + 1, 0).day;
        return DateTime(first.year, first.month + n, math.min(first.day, last));
      case Every.year:
        final last = DateTime(first.year + n, first.month + 1, 0).day;
        return DateTime(first.year + n, first.month, math.min(first.day, last));
    }
  }

  DateTime get next => occurrence(done);

  /// Quy ra một năm.
  int get perYear => amount * switch (every) { Every.day => 365, Every.week => 52, Every.month => 12, Every.year => 1 };

  Recurring withDone(int n) => Recurring(every: every, amount: amount, first: first, done: n);

  Map<String, dynamic> toJson() =>
      {'every': every.name, 'amount': amount, 'first': first.toIso8601String(), 'done': done};

  factory Recurring.fromJson(Map<String, dynamic> j) => Recurring(
      every: Every.values.byName(j['every'] as String),
      amount: j['amount'] as int,
      first: DateTime.parse(j['first'] as String),
      done: j['done'] as int);
}
