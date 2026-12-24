import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart' show monthsText, plural;
import 'calc.dart';
import 'money.dart';

enum FieldKind { money, percent, count }

class ToolField {
  const ToolField(this.label, this.kind, {this.optional = false, this.max = 100000});
  final String label;
  final FieldKind kind;
  final bool optional;
  final int max;
}

class ToolResult {
  const ToolResult(this.lines, {this.note, this.goal, this.goalName = ''});

  /// Dòng đầu là kết quả chính.
  final List<(String, String)> lines;
  final String? note;

  /// Có thì hiện nút lập heo với số tiền này.
  final int? goal;
  final String goalName;
}

/// Máy tính nhỏ: khai báo ô nhập và cách tính, màn hình dùng chung.
class Tool {
  const Tool(this.name, this.about, this.icon, this.fields, this.compute);
  final String name, about;
  final IconData icon;
  final List<ToolField> fields;

  /// Tiền theo đơn vị nhỏ nhất, phần trăm và số đếm giữ nguyên. Ô không bắt buộc bỏ trống thì là 0.
  final ToolResult Function(List<num> v, Currency c) compute;

  static final all = [
    Tool('Savings growth', 'What monthly saving turns into', Icons.show_chart, const [
      ToolField('You start with', FieldKind.money, optional: true),
      ToolField('You add each month', FieldKind.money),
      ToolField('Interest a year', FieldKind.percent),
      ToolField('Years', FieldKind.count, max: 60),
    ], (v, c) {
      final months = v[3].toInt() * 12, end = growth(v[0].toInt(), v[1].toInt(), v[2].toDouble(), months);
      final paid = v[0].toInt() + v[1].toInt() * months;
      return ToolResult([
        ('You end up with', c.format(end)),
        ('You paid in', c.format(paid)),
        ('Interest earned', c.format(end - paid)),
      ], note: 'With the same rate every year. Real rates change, and taxes and fees are not included.');
    }),
    Tool('When will I be done?', 'From an amount you can spare', Icons.event_available, const [
      ToolField('You need', FieldKind.money),
      ToolField('You already have', FieldKind.money, optional: true),
      ToolField('You can save each week', FieldKind.money),
    ], (v, c) {
      final left = math.max(0, v[0].toInt() - v[1].toInt()), w = v[2].toInt(), weeks = (left + w - 1) ~/ w;
      return ToolResult([
        ('You are done in', weeks == 0 ? 'You have it already' : plural(weeks, 'week')),
        ('Still to save', c.format(left)),
        ('With 10% more a week', plural((left / (w * 1.1)).ceil(), 'week')),
      ], goal: left > 0 ? v[0].toInt() : null);
    }),
    Tool('50/30/20 split', 'A starting point for your budget', Icons.pie_chart_outline, const [
      ToolField('Monthly income after tax', FieldKind.money),
    ], (v, c) {
      final all = v[0].toInt(), needs = all ~/ 2, wants = all * 3 ~/ 10;
      return ToolResult([
        ('Saving and debt, 20%', c.format(all - needs - wants)),
        ('Needs, 50%', c.format(needs)),
        ('Wants, 30%', c.format(wants)),
      ], note: 'A rule of thumb. If rent is high where you live, needs may take more.');
    }),
    Tool('Emergency fund', 'How big should your cushion be?', Icons.shield_outlined, const [
      ToolField('What you need to live each month', FieldKind.money),
      ToolField('Months to cover', FieldKind.count, max: 24),
    ], (v, c) {
      final need = v[0].toInt() * v[1].toInt();
      return ToolResult([
        ('Your cushion', c.format(need)),
        ('Saved in a year', '${c.format((need / 12).ceil())} a month'),
        ('Saved in two years', '${c.format((need / 24).ceil())} a month'),
      ], note: 'Three to six months is a common target.', goal: need, goalName: 'Emergency fund');
    }),
    Tool('Loan check', 'What a loan really costs', Icons.account_balance_outlined, const [
      ToolField('Amount', FieldKind.money),
      ToolField('Interest a year', FieldKind.percent),
      ToolField('Payment each month', FieldKind.money),
      ToolField('Extra each month', FieldKind.money, optional: true),
    ], (v, c) {
      final a = v[0].toInt(), r = v[1].toDouble(), p = v[2].toInt(), extra = v[3].toInt();
      final base = payoff(a, r, p), fast = extra == 0 ? null : payoff(a, r, p + extra);
      if (base == null) {
        return ToolResult([
          ('Paid off', 'Never'),
          if (fast != null) ('With the extra', '${monthsText(fast.months)}, ${c.format(fast.interest)} interest'),
        ], note: 'The payment does not cover the interest.');
      }
      return ToolResult([
        ('Interest in total', c.format(base.interest)),
        ('Paid off in', monthsText(base.months)),
        ('You pay back', c.format(a + base.interest)),
        if (fast != null) ('With the extra', '${monthsText(fast.months)}, ${c.format(fast.interest)} interest'),
      ], note: 'An estimate without fees.');
    }),
    Tool('Price in hours', 'How long do you work for it?', Icons.schedule, const [
      ToolField('Price', FieldKind.money),
      ToolField('You take home per hour', FieldKind.money),
    ], (v, c) {
      final h = v[0] / v[1];
      return ToolResult([
        ('Hours of work', h.toStringAsFixed(1)),
        ('Days of 8 hours', (h / 8).toStringAsFixed(1)),
      ]);
    }),
    Tool('Best buy', 'Which pack is cheaper?', Icons.balance, const [
      ToolField('Price of pack A', FieldKind.money),
      ToolField('Pieces or grams in A', FieldKind.count),
      ToolField('Price of pack B', FieldKind.money),
      ToolField('Pieces or grams in B', FieldKind.count),
    ], (v, c) {
      final a = v[0] / v[1], b = v[2] / v[3], low = math.min(a, b), high = math.max(a, b);
      String each(num x) => c.after
          ? '${(x / c.unit).toStringAsFixed(3)} ${c.symbol}'
          : '${c.symbol}${(x / c.unit).toStringAsFixed(3)}';
      return ToolResult([
        ('Cheaper', a == b ? 'The same' : a < b ? 'Pack A' : 'Pack B'),
        if (a != b) ('You save', '${((high - low) / high * 100).toStringAsFixed(0)}%'),
        ('A, per piece', each(a)),
        ('B, per piece', each(b)),
      ]);
    }),
    Tool('Future price', 'What inflation does to a price', Icons.trending_up, const [
      ToolField('Price today', FieldKind.money),
      ToolField('Prices rise each year', FieldKind.percent),
      ToolField('Years', FieldKind.count, max: 60),
    ], (v, c) {
      final k = math.pow(1 + v[1] / 100, v[2]);
      return ToolResult([
        ('It will cost', c.format((v[0] * k).round())),
        ("Today's ${c.format(v[0].toInt())} will buy", '${c.format((v[0] / k).round())} worth'),
      ]);
    }),
  ];
}
