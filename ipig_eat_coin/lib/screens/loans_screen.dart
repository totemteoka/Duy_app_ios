import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calc.dart';
import '../models/goal.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../services/reminder_planner.dart';
import '../services/spend_store.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';
import 'settings_screen.dart';
import 'spend_sheets.dart';

const rust = Color(0xFFB4532A);
const _title = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink);

/// 7.5 hoặc 7,5 -> 7.5. null nếu không phải số từ 0 tới 1000.
double? parseRate(String s) {
  final v = double.tryParse(s.trim().replaceAll('%', '').replaceAll(',', '.'));
  return v == null || !v.isFinite || v < 0 || v > 1000 ? null : v;
}

String rateText(double r) => '${r == r.roundToDouble() ? r.toInt() : r}%';

String monthText(DateTime d) => '${dateText(d).substring(0, 3)} ${d.year}';

/// Một dòng tên - số.
class FactRow extends StatelessWidget {
  const FactRow(this.label, this.value, {super.key, this.color, this.strong = false});
  final String label, value;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted, height: 1.3))),
          const SizedBox(width: 12),
          Expanded(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      fontSize: strong ? 18 : 15, fontWeight: FontWeight.w700, color: color ?? AppColors.ink))),
        ]),
      );
}

/// Mời bật nhắc khi đang tắt, vì ngày đến hạn chỉ được báo khi nhắc đang bật.
class ReminderHint extends StatelessWidget {
  const ReminderHint({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GoalStore>();
    if (store.reminderOn) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextButton.icon(
          icon: const Icon(Icons.notifications_outlined),
          label: const Text('Remind me the day before'),
          onPressed: () => toggleReminder(context, store, true)),
    );
  }
}

/// Các khoản đang vay: còn bao nhiêu, lãi mấy phần trăm, mỗi tháng trả bao nhiêu, bao giờ xong.
class LoansScreen extends StatelessWidget {
  const LoansScreen({super.key});

  Future<void> _edit(BuildContext context, [Debt? d]) async {
    final store = context.read<GoalStore>();
    store.spend.adoptCurrency(store.selected?.currencyCode ?? store.spend.currencyCode);
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _LoanSheet(spend: store.spend, old: d));
  }

  Future<void> _pay(BuildContext context, Debt d) async {
    final s = context.read<SpendStore>(), cur = s.currency, due = s.dueOn(d);
    final amount = await showDialog<int>(
        context: context, builder: (_) => _PayDialog(debt: d, currency: s, suggested: due > 0 ? due : d.payment));
    if (amount == null) return;
    final r = await s.payDebt(d, amount);
    if (!context.mounted) return;
    toast(
        context,
        r.amount < r.interest
            ? 'This did not cover the interest of ${cur.format(r.interest)}, so the loan grew.'
            : '${cur.format(r.amount - r.interest)} off the loan, ${cur.format(r.interest)} was interest.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SpendStore>(), cur = s.currency, open = [for (final d in s.debts) if (d.balance > 0) d];
    final yearInterest = open.fold(0.0, (v, d) => v + d.balance * d.rate / 100).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Loans')),
      floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add), label: const Text('Add a loan'), onPressed: () => _edit(context)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
            if (s.debts.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'Write down what you owe, the interest rate and what you pay each month. '
                      'iPig shows when you are done, what the interest costs, and keeps the payments out of your spending money.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.4))),
            if (open.isNotEmpty)
              Panel(
                child: Column(children: [
                  Text(cur.format(s.debtTotal),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const Text('still to pay back', style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 8),
                  FactRow('Payments each month', cur.format(s.debtPerMonth)),
                  FactRow('Interest a year at this level', cur.format(yearInterest)),
                ]),
              ),
            if (open.isNotEmpty) const ReminderHint(),
            for (final d in s.debts) _card(context, s, d),
            if (open.isNotEmpty) _plan(context, s, open),
          ]),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, SpendStore s, Debt d) {
    final cur = s.currency, now = s.now(), done = d.balance == 0;
    final p = done ? null : payoff(d.balance, d.rate, d.payment);
    final next = nextDue(d, now), left = daysBetween(now, next), paid = s.dueOn(d) == 0;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(d.name, style: _title)),
          IconButton(
              tooltip: 'Edit ${d.name}', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, d)),
        ]),
        if (done)
          const Text('Paid off. Well done!', style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700))
        else ...[
          LinearProgressIndicator(
              value: 1 - d.balance / d.start,
              minHeight: 9,
              color: AppColors.teal,
              backgroundColor: AppColors.background,
              borderRadius: BorderRadius.circular(5)),
          const SizedBox(height: 8),
          FactRow('Still owed', '${cur.format(d.balance)} of ${cur.format(d.start)}', strong: true),
          FactRow('Interest rate', '${rateText(d.rate)} a year'),
          FactRow('Monthly payment', cur.format(d.payment)),
          FactRow('Of that, interest now', cur.format(d.monthInterest)),
          if (p == null)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('The payment does not cover the interest, so this loan never ends. Try to pay more.',
                    style: TextStyle(color: rust, fontWeight: FontWeight.w600)))
          else ...[
            FactRow('Paid off in', '${monthsText(p.months)}, ${monthText(DateTime(now.year, now.month + p.months - (paid ? 0 : 1)))}'),
            FactRow('Interest until then', cur.format(p.interest)),
          ],
          const SizedBox(height: 6),
          Text(
              paid
                  ? 'Paid for this month. Next on ${dateText(next)}.'
                  : left < 0
                      ? 'Was due on ${dateText(next)}: ${cur.format(s.dueOn(d))}'
                      : left == 0
                          ? 'Due today: ${cur.format(s.dueOn(d))}'
                          : 'Due in ${plural(left, 'day')}: ${cur.format(s.dueOn(d))}',
              style: TextStyle(color: !paid && left < 0 ? rust : AppColors.teal, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (paid)
            OutlinedButton(onPressed: () => _pay(context, d), child: const Text('Pay extra'))
          else
            FilledButton(onPressed: () => _pay(context, d), child: const Text('I paid this')),
        ],
      ]),
    );
  }

  /// So sánh hai cách trả và tác dụng của việc trả thêm.
  Widget _plan(BuildContext context, SpendStore s, List<Debt> open) {
    if (!context.watch<PremiumService>().isPremium) {
      return Panel(
        onTap: () => openPaywall(context, reason: 'See how much faster you could be free of debt.'),
        child: const Row(children: [
          Icon(Icons.route_outlined, color: AppColors.teal),
          SizedBox(width: 14),
          Expanded(child: Text('Payoff plan: pay less interest and finish sooner', style: TextStyle(fontSize: 16))),
          ProBadge(),
        ]),
      );
    }
    final cur = s.currency, base = cur.decimals == 0 ? 100000 : 5000;
    final plan = payDebts(open, s.debtExtra, avalanche: s.avalanche);
    final other = payDebts(open, s.debtExtra, avalanche: !s.avalanche);
    final now = payDebts(open, 0, avalanche: s.avalanche);
    // Tháng này trả hết rồi thì kỳ đầu tiên là tháng sau.
    final d = s.now(), first = open.every((x) => s.dueOn(x) == 0) ? 0 : 1;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Payoff plan', style: _title),
        const SizedBox(height: 10),
        Text('Pay extra each month', style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          for (final v in [0, base, base * 2, base * 4, base * 10])
            ChoiceChip(
                label: Text(v == 0 ? 'Nothing' : cur.format(v)),
                selected: s.debtExtra == v,
                onSelected: (_) => s.setDebtPlan(extra: v)),
        ]),
        if (open.length > 1) ...[
          const SizedBox(height: 10),
          const Text('Where the extra money goes first', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, children: [
            for (final (t, v) in const [('Highest rate', true), ('Smallest loan', false)])
              ChoiceChip(
                  label: Text(t), selected: s.avalanche == v, onSelected: (_) => s.setDebtPlan(highestFirst: v)),
          ]),
        ],
        const SizedBox(height: 10),
        if (plan == null)
          const Text('With these payments the loans never end. Add something extra.', style: TextStyle(color: rust))
        else ...[
          FactRow('Free of debt', monthText(DateTime(d.year, d.month + plan.months - first)), strong: true),
          FactRow('Interest in total', cur.format(plan.interest)),
          if (now != null && now.months > plan.months)
            FactRow('Compared to no extra',
                '${monthsText(now.months - plan.months)} sooner, ${cur.format(now.interest - plan.interest)} less interest',
                color: AppColors.teal),
          if (open.length > 1 && other != null && other.interest != plan.interest)
            FactRow(
                s.avalanche ? 'Smallest loan first' : 'Highest rate first',
                '${cur.format((other.interest - plan.interest).abs())} '
                '${other.interest > plan.interest ? 'more' : 'less'} interest'),
          if (open.length > 1) ...[
            const SizedBox(height: 8),
            for (final (i, (name, m)) in plan.order.indexed)
              FactRow('${i + 1}. $name', monthText(DateTime(d.year, d.month + m - first))),
          ],
        ],
        const SizedBox(height: 8),
        const Text('An estimate. Fees and how your lender counts interest can change it.',
            style: TextStyle(color: AppColors.muted, fontSize: 13)),
      ]),
    );
  }
}

class _PayDialog extends StatefulWidget {
  const _PayDialog({required this.debt, required this.currency, required this.suggested});
  final Debt debt;
  final SpendStore currency;
  final int suggested;

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  late final _amount = TextEditingController(text: widget.currency.currency.editText(widget.suggested));
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.debt.name),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          MoneyField(
              key: const Key('pay'),
              controller: _amount,
              currency: widget.currency.currency,
              label: 'Amount paid',
              error: _error),
          const SizedBox(height: 10),
          const Text('It is written down under Loans in your spending. iPig does not move real money.',
              style: TextStyle(color: AppColors.muted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                final v = widget.currency.currency.parse(_amount.text);
                v == null ? setState(() => _error = 'Enter an amount above zero') : Navigator.pop(context, v);
              },
              child: const Text('Paid')),
        ],
      );
}

class _LoanSheet extends StatefulWidget {
  const _LoanSheet({required this.spend, this.old});
  final SpendStore spend;
  final Debt? old;

  @override
  State<_LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends State<_LoanSheet> {
  late final _d = widget.old;
  late final _cur = widget.spend.currency;
  late final _name = TextEditingController(text: _d?.name);
  late final _balance = TextEditingController(text: _d == null || _d.balance == 0 ? '' : _cur.editText(_d.balance));
  late final _rate = TextEditingController(text: _d == null ? '' : rateText(_d.rate).replaceAll('%', ''));
  late final _pay = TextEditingController(text: _d == null ? '' : _cur.editText(_d.payment));
  late int _day = _d?.dueDay ?? widget.spend.now().day;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    for (final c in [_name, _balance, _rate, _pay]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim(), balance = _cur.parse(_balance.text);
    final rate = parseRate(_rate.text), pay = _cur.parse(_pay.text);
    setState(() => _errors = {
          if (name.isEmpty) 'name': 'Give it a name',
          if (balance == null) 'balance': 'Enter an amount above zero',
          if (rate == null) 'rate': 'Enter a rate, 0 if there is none',
          if (pay == null) 'pay': 'Enter an amount above zero',
        });
    if (_errors.isNotEmpty) return;
    final nav = Navigator.of(context);
    await widget.spend
        .saveDebt(id: _d?.id, name: name, balance: balance!, rate: rate!, payment: pay!, dueDay: _day);
    nav.pop();
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text('Delete ${_d!.name}?'),
              content: const Text('Payments you already wrote down stay in your spending.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
              ],
            ));
    if (ok != true) return;
    await widget.spend.removeDebt(_d!.id);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Narrow(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_d == null ? 'New loan' : 'Edit loan',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 14),
            TextField(
                key: const Key('loanName'),
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                    labelText: 'Name', hintText: 'Car loan, credit card…', counterText: '', errorText: _errors['name'])),
            const SizedBox(height: 10),
            MoneyField(
                key: const Key('loanBalance'),
                controller: _balance,
                currency: _cur,
                label: 'Still owed today',
                error: _errors['balance']),
            const SizedBox(height: 10),
            TextField(
                key: const Key('loanRate'),
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Interest rate a year', suffixText: '%', errorText: _errors['rate'])),
            const SizedBox(height: 10),
            MoneyField(
                key: const Key('loanPay'),
                controller: _pay,
                currency: _cur,
                label: 'Payment each month',
                error: _errors['pay']),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
                initialValue: _day,
                decoration: const InputDecoration(labelText: 'Day of the month it is due'),
                items: [for (var i = 1; i <= 31; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                onChanged: (v) => setState(() => _day = v!)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save loan')),
            if (_d != null)
              TextButton(
                  onPressed: _delete,
                  child: const Text('Delete loan', style: TextStyle(color: Color(0xFFB3261E)))),
          ]),
        ),
      );
}
