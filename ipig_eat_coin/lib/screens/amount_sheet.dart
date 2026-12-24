import 'package:material_ui/material_ui.dart';

import '../models/goal.dart';
import '../theme.dart';

/// Hỏi số tiền bỏ vào hoặc lấy ra. Trả về (số tiền dương, ghi chú).
Future<(int, String)?> showAmountSheet(BuildContext context, Goal g, DateTime now, {required bool takeOut}) =>
    showModalBottomSheet<(int, String)>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _AmountSheet(goal: g, now: now, takeOut: takeOut));

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({required this.goal, required this.now, required this.takeOut});
  final Goal goal;
  final DateTime now;
  final bool takeOut;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final _amount = TextEditingController(
      text: widget.takeOut || widget.goal.leftToday(widget.now) == 0
          ? ''
          : widget.goal.currency.editText(widget.goal.leftToday(widget.now)));
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final g = widget.goal, v = g.currency.parse(_amount.text);
    if (v == null) return setState(() => _error = 'Enter an amount above zero');
    if (widget.takeOut && v > g.saved) {
      return setState(() => _error = 'The piggy only has ${g.currency.format(g.saved)}');
    }
    Navigator.pop(context, (v, _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.goal, cur = g.currency;
    final today = g.leftToday(widget.now);
    final quick = widget.takeOut
        ? {'Everything': g.saved}
        : {
            if (today > 0) 'Today': today,
            if (today > 0 && today * 2 < g.remaining) 'Double': today * 2,
            if (g.remaining > 0) 'All that is left': g.remaining,
          };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Narrow(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.takeOut ? 'Take money out' : 'Feed the piggy',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 14),
          TextField(
            key: const Key('amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: cur.decimals > 0),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
                labelText: 'Amount', prefixText: cur.after ? null : cur.symbol, suffixText: cur.after ? cur.symbol : null, errorText: _error),
            onChanged: (_) => _error == null ? null : setState(() => _error = null),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final q in quick.entries)
              ActionChip(
                  label: Text('${q.key} ${cur.format(q.value)}'),
                  onPressed: () => setState(() {
                        _amount.text = cur.editText(q.value);
                        _error = null;
                      })),
          ]),
          const SizedBox(height: 8),
          TextField(
              controller: _note,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (optional)', counterText: '')),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: Text(widget.takeOut ? 'Take out' : 'Save')),
        ]),
      ),
    );
  }
}
