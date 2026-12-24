import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/goal.dart';
import '../models/money.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../services/spend_store.dart';
import '../services/world_store.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';

Widget _label(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.ink)));

/// Ô nhập tiền; ký hiệu đứng đúng bên theo loại tiền.
class MoneyField extends StatelessWidget {
  const MoneyField({super.key, required this.controller, required this.currency, this.label, this.error, this.onChanged, this.autofocus = false});
  final TextEditingController controller;
  final Currency currency;
  final String? label, error;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.numberWithOptions(decimal: currency.decimals > 0),
        onChanged: onChanged,
        decoration: InputDecoration(
            labelText: label,
            errorText: error,
            prefixText: currency.after ? null : currency.symbol,
            suffixText: currency.after ? currency.symbol : null),
      );
}

/// Ghi hoặc sửa một khoản chi. Trả về khoản có amount 0 nghĩa là xóa.
Future<Expense?> showExpenseSheet(BuildContext context, {Expense? old}) {
  final store = context.read<GoalStore>();
  store.spend.adoptCurrency(store.selected?.currencyCode ?? store.spend.currencyCode);
  return showModalBottomSheet<Expense>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ExpenseSheet(old: old, currency: store.spend.currency, now: store.now()));
}

class _ExpenseSheet extends StatefulWidget {
  const _ExpenseSheet({required this.old, required this.currency, required this.now});
  final Expense? old;
  final Currency currency;
  final DateTime now;

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  late final _amount =
      TextEditingController(text: widget.old == null ? '' : widget.currency.editText(widget.old!.amount));
  late final _note = TextEditingController(text: widget.old?.note);
  late String _cat = widget.old?.category ?? SpendCategory.all.first.id;
  late DateTime _at = widget.old?.at ?? widget.now;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _done(int amount) => Navigator.pop(
      context, Expense(id: widget.old?.id ?? '', amount: amount, category: _cat, at: _at, note: _note.text.trim()));

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Narrow(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.old == null ? 'New expense' : 'Edit expense',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 14),
            MoneyField(
                key: const Key('amount'),
                controller: _amount,
                currency: widget.currency,
                label: 'Amount',
                error: _error,
                autofocus: widget.old == null,
                onChanged: (_) => _error == null ? null : setState(() => _error = null)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final c in SpendCategory.all)
                ChoiceChip(
                    avatar: Icon(c.icon, size: 18, color: c.color),
                    showCheckmark: false,
                    label: Text(c.name),
                    selected: _cat == c.id,
                    onSelected: (_) => setState(() => _cat = c.id)),
            ]),
            const SizedBox(height: 10),
            TextField(
                key: const Key('note'),
                controller: _note,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Note (optional)', counterText: '')),
            const SizedBox(height: 10),
            OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(daysBetween(_at, widget.now) == 0 ? 'Today' : dateText(_at)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context, initialDate: _at, firstDate: DateTime(2015), lastDate: widget.now);
                  if (d != null) setState(() => _at = d);
                }),
            const SizedBox(height: 10),
            FilledButton(
                onPressed: () {
                  final v = widget.currency.parse(_amount.text);
                  v == null ? setState(() => _error = 'Enter an amount above zero') : _done(v);
                },
                child: const Text('Save')),
            if (widget.old != null)
              TextButton(
                  onPressed: () => _done(0),
                  child: const Text('Delete expense', style: TextStyle(color: Color(0xFFB3261E)))),
          ]),
        ),
      );
}

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  late final SpendStore _s = context.read<SpendStore>();
  late String _code;
  late final TextEditingController _total;
  late final Map<String, TextEditingController> _cats;

  @override
  void initState() {
    super.initState();
    _s.adoptCurrency(context.read<GoalStore>().selected?.currencyCode ?? _s.currencyCode);
    _code = _s.currencyCode;
    String t(int? v) => v == null ? '' : _s.currency.editText(v);
    _total = TextEditingController(text: t(_s.budget));
    _cats = {for (final c in SpendCategory.all) c.id: TextEditingController(text: t(_s.categoryBudgets[c.id]))};
  }

  @override
  void dispose() {
    _total.dispose();
    for (final c in _cats.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final cur = Currency.of(_code), nav = Navigator.of(context);
    final fields = [_total, ..._cats.values];
    if (fields.any((f) => f.text.trim().isNotEmpty && cur.parse(f.text) == null)) {
      toast(context, 'Check the amounts, or leave a box empty for no limit.');
      return;
    }
    await _s.setBudget(total: cur.parse(_total.text), currency: _code, categories: {
      for (final c in _cats.entries)
        c.key: ?cur.parse(c.value.text)
    });
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium, cur = Currency.of(_code);
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly budget')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            _label('Currency'),
            DropdownButtonFormField<String>(
                initialValue: _code,
                items: [
                  for (final c in Currency.all) DropdownMenuItem(value: c.code, child: Text('${c.code} ${c.symbol.trim()}')),
                ],
                onChanged: _s.canChangeCurrency ? (v) => setState(() => _code = v!) : null),
            _label('Total for a month'),
            MoneyField(key: const Key('budget'), controller: _total, currency: cur),
            Row(children: [Expanded(child: _label('Limits by category')), if (!pro) const ProBadge()]),
            if (!pro)
              OutlinedButton(
                  onPressed: () => openPaywall(context, reason: 'Give every category its own limit.'),
                  child: const Text('Open category limits'))
            else
              for (final c in SpendCategory.all)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MoneyField(controller: _cats[c.id]!, currency: cur, label: c.name),
                ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save budget')),
          ]),
        ),
      ),
    );
  }
}

/// Luật tự để dành theo khoản chi: làm tròn lên, và phụ thu cho một nhóm.
class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  late final SpendStore _s = context.read<SpendStore>();
  late int _round = _s.roundTo;
  late String? _cat = _s.treatCategory;
  late final _treat = TextEditingController(text: _s.treatAmount == 0 ? '' : _s.currency.editText(_s.treatAmount));

  @override
  void dispose() {
    _treat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cur = _s.currency, base = cur.decimals == 0 ? 1000 : 100;
    return Scaffold(
      appBar: AppBar(title: const Text('Save while you spend')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            const Text(
                'Each expense you write down can add a little to your piggy. '
                'Remember to move the real money yourself.',
                style: TextStyle(color: AppColors.muted, height: 1.4)),
            _label('Round every expense up to'),
            Wrap(spacing: 8, children: [
              for (final v in [0, base, base * 5, base * 10])
                ChoiceChip(
                    label: Text(v == 0 ? 'Off' : cur.format(v)),
                    selected: _round == v,
                    onSelected: (_) => setState(() => _round = v)),
            ]),
            _label('Add a bit every time I spend on'),
            Wrap(spacing: 8, children: [
              ChoiceChip(
                  label: const Text('Off'), selected: _cat == null, onSelected: (_) => setState(() => _cat = null)),
              for (final c in SpendCategory.all)
                ChoiceChip(
                    label: Text(c.name), selected: _cat == c.id, onSelected: (_) => setState(() => _cat = c.id)),
            ]),
            if (_cat != null) ...[
              const SizedBox(height: 10),
              MoneyField(key: const Key('treat'), controller: _treat, currency: cur, label: 'Amount each time'),
            ],
            const SizedBox(height: 20),
            FilledButton(
                onPressed: () async {
                  final v = cur.parse(_treat.text), nav = Navigator.of(context);
                  if (_cat != null && v == null) return toast(context, 'Enter an amount above zero');
                  await _s.setRules(round: _round, category: _cat, treat: v ?? 0);
                  nav.pop();
                },
                child: const Text('Save rules')),
          ]),
        ),
      ),
    );
  }
}

/// Danh sách chờ: để món muốn mua ở đây vài ngày. Bỏ qua được thì tiền vào heo.
class WishesScreen extends StatelessWidget {
  const WishesScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final store = context.read<GoalStore>();
    store.spend.adoptCurrency(store.selected?.currencyCode ?? store.spend.currencyCode);
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _WishSheet(spend: store.spend, world: store.world));
  }

  Future<void> _skip(BuildContext context, Wish w) async {
    final store = context.read<GoalStore>(), jar = store.spendJar;
    final price = store.spend.currency.format(w.price);
    if (jar != null) {
      final feed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Nice, you skipped it!'),
          content: Text('Put the $price into ${jar.name} instead?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Just skip')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Feed the piggy')),
          ],
        ),
      );
      if (feed == null) return;
      if (feed) await store.addEntry(jar.id, w.price, note: 'Skipped: ${w.name}');
    }
    await store.spend.removeWish(w.id, skipped: true);
  }

  Future<void> _buy(BuildContext context, Wish w) async {
    final store = context.read<GoalStore>();
    await store.addExpense(w.price, 'shopping', note: w.name);
    await store.spend.removeWish(w.id);
    if (context.mounted) toast(context, 'Written down under Shopping.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SpendStore>(), cur = s.currency, now = s.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Think it over')),
      floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add), label: const Text('Add a thing'), onPressed: () => _add(context)),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
            if (s.skippedTotal > 0)
              Panel(
                child: Column(children: [
                  Text(cur.format(s.skippedTotal),
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.teal)),
                  const Text('kept by not buying', style: TextStyle(color: AppColors.muted)),
                ]),
              ),
            if (s.wishes.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'Want something? Park it here for a few days. If you no longer want it, the piggy gets the money.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.4))),
            for (final w in s.wishes)
              if (daysBetween(now, w.until) case final left)
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(
                          child: Text(w.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink))),
                      Text(cur.format(w.price), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ]),
                    const SizedBox(height: 4),
                    Text(
                        [
                          left > 0 ? '${plural(left, 'day')} to think' : 'Time to decide',
                          if (s.hourly > 0) '${(w.price / s.hourly).toStringAsFixed(1)} hours of work',
                        ].join(' · '),
                        style: TextStyle(color: left > 0 ? AppColors.muted : AppColors.teal)),
                    const SizedBox(height: 8),
                    Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                      TextButton(onPressed: () => _buy(context, w), child: const Text('I bought it')),
                      TextButton(onPressed: () => _skip(context, w), child: const Text('Skip it')),
                    ]),
                  ]),
                ),
          ]),
        ),
      ),
    );
  }
}

class _WishSheet extends StatefulWidget {
  const _WishSheet({required this.spend, required this.world});
  final SpendStore spend;
  final WorldStore world;

  @override
  State<_WishSheet> createState() => _WishSheetState();
}

class _WishSheetState extends State<_WishSheet> {
  final _name = TextEditingController(), _price = TextEditingController();
  late final _hour =
      TextEditingController(text: widget.spend.hourly == 0 ? '' : widget.spend.currency.editText(widget.spend.hourly));
  int _days = 7;
  String? _nameError, _priceError;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _hour.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cur = widget.spend.currency, v = cur.parse(_price.text), name = _name.text.trim();
    setState(() {
      _nameError = name.isEmpty ? 'What do you want?' : null;
      _priceError = v == null ? 'Enter an amount above zero' : null;
    });
    if (v == null || name.isEmpty) return;
    final nav = Navigator.of(context);
    await widget.spend.addWish(name, v, _days);
    await widget.world.mark('wish');
    final hour = cur.parse(_hour.text) ?? 0;
    if (hour != widget.spend.hourly) await widget.spend.setHourly(hour);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Narrow(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
                key: const Key('wish'),
                controller: _name,
                autofocus: true,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: 'What do you want?', counterText: '', errorText: _nameError)),
            const SizedBox(height: 10),
            MoneyField(
                key: const Key('price'), controller: _price, currency: widget.spend.currency, label: 'Price', error: _priceError),
            _label('Wait for'),
            Wrap(spacing: 8, children: [
              for (final d in [1, 3, 7, 30])
                ChoiceChip(
                    label: Text(plural(d, 'day')), selected: _days == d, onSelected: (_) => setState(() => _days = d)),
            ]),
            const SizedBox(height: 14),
            MoneyField(
                controller: _hour, currency: widget.spend.currency, label: 'What you earn per hour (optional)'),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Start waiting')),
          ]),
        ),
      );
}
