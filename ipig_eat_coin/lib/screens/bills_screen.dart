import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/goal.dart';
import '../models/recurring.dart';
import '../services/goal_store.dart';
import '../services/spend_store.dart';
import '../theme.dart';
import 'loans_screen.dart';
import 'spend_sheets.dart';

/// Hóa đơn và gói thuê bao lặp lại.
class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});

  Future<void> _edit(BuildContext context, [Bill? b]) async {
    final store = context.read<GoalStore>();
    store.spend.adoptCurrency(store.selected?.currencyCode ?? store.spend.currencyCode);
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _BillSheet(spend: store.spend, old: b));
  }

  Future<void> _paid(BuildContext context, Bill b) async {
    final s = context.read<SpendStore>();
    final write = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${b.name} is paid?'),
        content: Text('Write ${s.currency.format(b.plan.amount)} into your spending too?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Already there')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Write it down')),
        ],
      ),
    );
    if (write != null) await s.payBill(b, write: write);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SpendStore>(), cur = s.currency, now = s.now(), list = s.bills;
    return Scaffold(
      appBar: AppBar(title: const Text('Bills and subscriptions')),
      floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add), label: const Text('Add a bill'), onPressed: () => _edit(context)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
            if (list.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'Rent, phone, streaming, gym. Add what comes back again and again, and see what it all costs in a year.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.4)))
            else
              Panel(
                child: Column(children: [
                  Text(cur.format((s.billsPerYear / 12).round()),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  Text('a month on average, ${cur.format(s.billsPerYear)} a year',
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            if (list.isNotEmpty) const ReminderHint(),
            for (final b in list)
              if (daysBetween(now, b.plan.next) case final left)
                Panel(
                  onTap: () => _edit(context, b),
                  padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Icon(SpendCategory.of(b.category).icon, color: SpendCategory.of(b.category).color),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(b.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink))),
                      Text(cur.format(b.plan.amount),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ]),
                    Row(children: [
                      Expanded(
                          child: Text(
                              left < 0
                                  ? 'Was due on ${dateText(b.plan.next)}'
                                  : left == 0
                                      ? 'Due today'
                                      : 'Due in ${plural(left, 'day')}, every ${b.plan.every.name}',
                              style: TextStyle(color: left < 0 ? rust : AppColors.muted))),
                      TextButton(onPressed: () => _paid(context, b), child: const Text('Paid')),
                    ]),
                  ]),
                ),
          ]),
        ),
      ),
    );
  }
}

class _BillSheet extends StatefulWidget {
  const _BillSheet({required this.spend, this.old});
  final SpendStore spend;
  final Bill? old;

  @override
  State<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends State<_BillSheet> {
  late final _b = widget.old;
  late final _cur = widget.spend.currency;
  late final _name = TextEditingController(text: _b?.name);
  late final _amount = TextEditingController(text: _b == null ? '' : _cur.editText(_b.plan.amount));
  late String _cat = _b?.category ?? 'bills';
  late Every _every = _b?.plan.every ?? Every.month;
  late DateTime _next = _b?.plan.next ?? dayOf(widget.spend.now());
  String? _nameError, _amountError;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim(), v = _cur.parse(_amount.text), old = _b?.plan;
    setState(() {
      _nameError = name.isEmpty ? 'Give it a name' : null;
      _amountError = v == null ? 'Enter an amount above zero' : null;
    });
    if (name.isEmpty || v == null) return;
    final nav = Navigator.of(context);
    // Không đổi lịch thì giữ mốc cũ, để ngày 31 không trôi thành 28.
    final same = old != null && old.every == _every && old.next == _next;
    await widget.spend.saveBill(
        id: _b?.id,
        name: name,
        category: _cat,
        plan: Recurring(every: _every, amount: v, first: same ? old.first : _next, done: same ? old.done : 0));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Narrow(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
                key: const Key('billName'),
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: 'Name', counterText: '', errorText: _nameError)),
            const SizedBox(height: 10),
            MoneyField(
                key: const Key('billAmount'), controller: _amount, currency: _cur, label: 'Amount', error: _amountError),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final (t, e) in const [('Weekly', Every.week), ('Monthly', Every.month), ('Yearly', Every.year)])
                ChoiceChip(label: Text(t), selected: _every == e, onSelected: (_) => setState(() => _every = e)),
            ]),
            const SizedBox(height: 6),
            OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text('Next due: ${dateText(_next)}'),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: _next,
                      firstDate: addDays(_next.isBefore(widget.spend.now()) ? _next : widget.spend.now(), -31),
                      lastDate: addDays(widget.spend.now(), 800));
                  if (d != null) setState(() => _next = d);
                }),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final c in SpendCategory.all)
                ChoiceChip(
                    avatar: Icon(c.icon, size: 18, color: c.color),
                    showCheckmark: false,
                    label: Text(c.name),
                    selected: _cat == c.id,
                    onSelected: (_) => setState(() => _cat = c.id)),
            ]),
            const SizedBox(height: 14),
            FilledButton(onPressed: _save, child: const Text('Save bill')),
            if (_b != null)
              TextButton(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    await widget.spend.removeBill(_b.id);
                    nav.pop();
                  },
                  child: const Text('Delete bill', style: TextStyle(color: Color(0xFFB3261E)))),
          ]),
        ),
      );
}
