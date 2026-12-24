import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../services/goal_store.dart';
import '../services/premium_service.dart';
import '../services/spend_store.dart';
import '../theme.dart';
import '../widgets/bars.dart';
import 'bills_screen.dart';
import 'home_screen.dart';
import 'loans_screen.dart';
import 'paywall_screen.dart';
import 'spend_sheets.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December'
];

/// Sổ chi tiêu tháng, ngân sách và danh sách chờ mua.
class SpendingTab extends StatefulWidget {
  const SpendingTab({super.key});

  @override
  State<SpendingTab> createState() => _SpendingTabState();
}

class _SpendingTabState extends State<SpendingTab> {
  int _back = 0; // lùi mấy tháng so với tháng này

  Future<bool> _pro(String reason) async {
    if (context.read<PremiumService>().isPremium) return true;
    await openPaywall(context, reason: reason);
    return mounted && context.read<PremiumService>().isPremium;
  }

  Future<void> _add() async {
    final store = context.read<GoalStore>();
    final e = await showExpenseSheet(context);
    if (e == null) return;
    HapticFeedback.lightImpact();
    final extra = await store.addExpense(e.amount, e.category, at: e.at, note: e.note);
    if (extra > 0 && mounted) toast(context, '${store.spend.currency.format(extra)} went to the piggy.');
  }

  Future<void> _edit(Expense old) async {
    final spend = context.read<SpendStore>();
    final e = await showExpenseSheet(context, old: old);
    if (e == null) return;
    e.amount == 0 ? await spend.remove(old.id) : await spend.replace(e);
  }

  Future<void> _sweep(DateTime m, int left) async {
    final store = context.read<GoalStore>(), jar = store.spendJar;
    if (jar == null) {
      toast(context, 'Create a piggy in ${store.spend.currencyCode} first.');
      return;
    }
    await store.addEntry(jar.id, left, note: 'Left over from ${_months[m.month - 1]}');
    await store.spend.markSwept(m);
    if (mounted) toast(context, '${store.spend.currency.format(left)} added to ${jar.name}.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SpendStore>(), pro = context.watch<PremiumService>().isPremium;
    final now = s.now(), cur = s.currency;
    final m = DateTime(now.year, now.month - _back);
    final total = s.totalIn(m), budget = s.budget, left = s.leftoverOf(m), cats = s.byCategory(m);
    final items = s.inMonth(m), safe = _back == 0 ? s.safePerDay : null;
    final reserved = _back == 0 ? s.reserved : 0, open = s.debts.where((d) => d.balance > 0).length;
    const title = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink);
    return Scaffold(
      appBar: AppBar(title: const Text('Spending'), actions: [
        IconButton(
            tooltip: 'Budget', icon: const Icon(Icons.tune), onPressed: () => push(context, const BudgetScreen())),
      ]),
      floatingActionButton:
          FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Expense'), onPressed: _add),
      body: Narrow(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _back++)),
            Flexible(
                child: Text('${_months[m.month - 1]} ${m.year}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: _back == 0 ? null : () => setState(() => _back--)),
          ]),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(cur.format(total),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text(budget == null ? 'spent' : 'spent of ${cur.format(budget)}',
                  textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              if (budget == null)
                OutlinedButton(
                    onPressed: () => push(context, const BudgetScreen()), child: const Text('Set a monthly budget'))
              else ...[
                LinearProgressIndicator(
                    value: (total / budget).clamp(0.0, 1.0),
                    minHeight: 12,
                    color: total > budget ? rust : AppColors.teal,
                    backgroundColor: AppColors.background,
                    borderRadius: BorderRadius.circular(8)),
                if (safe != null) ...[
                  const SizedBox(height: 10),
                  if (reserved > 0) ...[
                    FactRow('Loans and bills still to pay', cur.format(reserved)),
                    FactRow('Left to spend', cur.format(budget - total - reserved),
                        color: budget - total - reserved < 0 ? rust : null),
                    const SizedBox(height: 6),
                  ],
                  Text(
                      safe >= 0
                          ? 'You can spend ${cur.format(safe)} a day until the month ends'
                          : reserved > 0 && total <= budget
                              ? '${cur.format(-safe)} short for loans and bills'
                              : '${cur.format(-safe)} over budget',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: safe >= 0 ? AppColors.teal : rust, fontWeight: FontWeight.w600)),
                ],
              ],
              if (budget == null && reserved > 0) FactRow('Loans and bills still to pay', cur.format(reserved)),
              if (left > 0) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                    icon: const Icon(Icons.savings),
                    label: Text('Feed the ${cur.format(left)} left over'),
                    onPressed: () => _sweep(m, left)),
              ],
            ]),
          ),
          if (_back == 0) ...[
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                MergeSemantics(
                    child: ListTile(
                        leading: const Icon(Icons.account_balance, color: AppColors.teal),
                        title: const Text('Loans', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(open == 0
                            ? 'What you owe, the interest and when it ends'
                            : '${cur.format(s.debtTotal)} owed, ${cur.format(s.debtPerMonth)} a month'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => push(context, const LoansScreen()))),
                MergeSemantics(
                    child: ListTile(
                        leading: const Icon(Icons.event_repeat, color: AppColors.teal),
                        title: const Text('Bills and subscriptions', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(s.bills.isEmpty
                            ? 'See what they cost you in a year'
                            : '${s.bills.first.name} next, ${dateText(s.bills.first.plan.next)}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => push(context, const BillsScreen()))),
                MergeSemantics(
                    child: ListTile(
                    leading: const Icon(Icons.hourglass_bottom, color: AppColors.teal),
                    title: const Text('Think it over', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(s.wishes.isEmpty
                        ? 'Park things you want to buy for a few days'
                        : '${plural(s.wishes.length, 'thing')} waiting'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => push(context, const WishesScreen()))),
                MergeSemantics(
                    child: ListTile(
                    leading: const Icon(Icons.autorenew, color: AppColors.teal),
                    title: const Text('Save while you spend', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(s.roundTo == 0 && s.treatAmount == 0
                        ? 'Round up, or add a little for every treat'
                        : [
                            if (s.roundTo > 0) 'Round up to ${cur.format(s.roundTo)}',
                            if (s.treatAmount > 0)
                              '${cur.format(s.treatAmount)} for ${SpendCategory.of(s.treatCategory!).name.toLowerCase()}',
                          ].join(', ')),
                    trailing: pro ? const Icon(Icons.chevron_right) : const ProBadge(),
                    onTap: () async {
                      if (await _pro('Let every purchase feed the piggy.') && context.mounted) {
                        await push(context, const RulesScreen());
                      }
                    })),
              ]),
            ),
          ],
          if (cats.isNotEmpty)
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Where it went', style: title),
                const SizedBox(height: 6),
                for (final (c, sum) in cats) _category(c, sum, total, s.categoryBudgets[c.id], cur.format),
              ]),
            ),
          if (s.items.isNotEmpty)
            if (pro)
              BarsPanel(
                  title: 'Last 6 months',
                  bars: [
                    for (var i = 5; i >= 0; i--)
                      if (DateTime(now.year, now.month - i) case final d)
                        (_months[d.month - 1].substring(0, 3), s.totalIn(d))
                  ],
                  money: cur.format)
            else
              Panel(
                onTap: () => _pro('See how your months compare.'),
                child: const Row(children: [
                  Icon(Icons.bar_chart_rounded, color: AppColors.teal),
                  SizedBox(width: 14),
                  Expanded(child: Text('Compare the last 6 months', style: TextStyle(fontSize: 16))),
                  ProBadge(),
                ]),
              ),
          if (items.isEmpty)
            const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Nothing written down for this month.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)))
          else
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                for (final e in items)
                  if (SpendCategory.of(e.category) case final c)
                    ListTile(
                        leading: CircleAvatar(
                            backgroundColor: c.color.withValues(alpha: 0.15), child: Icon(c.icon, color: c.color, size: 21)),
                        title: Text(e.note.isEmpty ? c.name : e.note, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(dateText(e.at)),
                        trailing: Text(cur.format(e.amount),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        onTap: () => _edit(e)),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _category(SpendCategory c, int sum, int total, int? limit, String Function(int) money) {
    final over = limit != null && sum > limit;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(children: [
        Row(children: [
          Icon(c.icon, size: 19, color: c.color),
          const SizedBox(width: 10),
          Expanded(child: Text(c.name)),
          Text(limit == null ? money(sum) : '${money(sum)} of ${money(limit)}',
              style: TextStyle(fontWeight: FontWeight.w700, color: over ? rust : AppColors.ink)),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(
            value: (sum / (limit ?? total)).clamp(0.0, 1.0),
            minHeight: 7,
            color: over ? rust : c.color,
            backgroundColor: AppColors.background,
            borderRadius: BorderRadius.circular(4)),
      ]),
    );
  }
}
