import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calc.dart';
import '../models/goal.dart';
import '../models/money.dart';
import '../models/recurring.dart';
import '../services/goal_store.dart';
import '../services/photo_store.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/pig.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';
import 'spend_sheets.dart';

/// Tạo heo mới, hoặc sửa heo đang nuôi.
class GoalEditor extends StatefulWidget {
  const GoalEditor({super.key, this.goal, this.name = '', this.target, this.currencyCode});
  final Goal? goal;

  /// Điền sẵn cho heo mới, từ máy tính.
  final String name;
  final int? target;
  final String? currencyCode;

  @override
  State<GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<GoalEditor> {
  late final Goal? _g = widget.goal;
  late final DateTime _now = context.read<GoalStore>().now();
  late final _name = TextEditingController(text: _g?.name ?? widget.name);
  late final _amount = TextEditingController(text: _g != null ? _g.currency.editText(_g.target) : widget.target == null ? '' : _cur.editText(widget.target!));
  late String _code = _g?.currencyCode ?? widget.currencyCode ?? context.read<GoalStore>().selected?.currencyCode ?? 'USD';
  late GoalKind _kind = _g?.kind ?? GoalKind.flexible;
  late int _skin = _g?.skin ?? 0;
  late DateTime _end = _g?.end ?? addDays(_now, 99);
  late String? _photo = _g?.photo;
  late Every? _every = _g?.recurring?.every;
  late final _auto = TextEditingController(
      text: _g?.recurring == null ? '' : _g!.currency.editText(_g.recurring!.amount));
  late DateTime _autoFrom = _g?.recurring?.next ?? addDays(dayOf(_now), 1);
  bool _reverse = false;
  int _count = 30;
  bool _growing = false, _shuffle = true;
  // Cố định trong một lần mở màn, để số xem trước và số được lưu giống nhau.
  late final int _seed = _now.millisecondsSinceEpoch % 1000000007;
  String? _nameError, _amountError, _autoError;
  bool _saving = false;

  Currency get _cur => Currency.of(_code);
  bool get _challenge => _kind != GoalKind.flexible;
  bool get _custom => _kind == GoalKind.custom;

  /// Heo thường và thử thách tự tạo: người dùng nhập tổng và ngày.
  bool get _ownTotal => !_challenge || _custom;
  List<int>? _boxes(int total) => splitAmount(total, _count,
      growing: _growing, seed: _growing && _shuffle ? _seed : null, unit: _cur.decimals == 0 ? 1000 : 100);
  bool get _canReverse => _kind == GoalKind.week52 || _kind == GoalKind.penny365;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _auto.dispose();
    // Ảnh vừa chọn mà không lưu thì xóa đi. Đang lưu thì ảnh đã thuộc về heo.
    if (!_saving && _photo != null && _photo != _g?.photo) PhotoStore.delete(_photo!);
    super.dispose();
  }

  Future<bool> _pro(String reason) async {
    if (context.read<PremiumService>().isPremium) return true;
    await openPaywall(context, reason: reason);
    return mounted && context.read<PremiumService>().isPremium;
  }

  Future<void> _pickKind(GoalKind k) async {
    if (k == _kind) return;
    if (k != GoalKind.flexible && !await _pro('Savings challenges are part of PRO.')) return;
    setState(() {
      _kind = k;
      _amountError = null;
      _amount.text = k == GoalKind.flexible || k == GoalKind.custom ? '' : _cur.editText(switch (k) {
              GoalKind.penny365 => _cur.decimals == 0 ? 100 : 1,
              GoalKind.noSpend30 => _cur.decimals == 0 ? 10000 : 500,
              _ => _cur.decimals == 0 ? 1000 : 100,
            });
    });
  }

  Future<void> _pickPhoto() async {
    final src = await showDialog<ImageSource>(
      context: context,
      builder: (c) => SimpleDialog(title: const Text('Add a photo'), children: [
        SimpleDialogOption(
            onPressed: () => Navigator.pop(c, ImageSource.gallery), child: const Text('Choose from photos')),
        SimpleDialogOption(
            onPressed: () => Navigator.pop(c, ImageSource.camera), child: const Text('Take a photo')),
      ]),
    );
    if (src == null) return;
    try {
      final name = await PhotoStore.pick(src);
      if (name == null) return;
      if (!mounted) return await PhotoStore.delete(name);
      _dropPhoto(name);
    } catch (e) {
      debugPrint('Photo: $e');
      if (mounted) toast(context, 'Could not open photos. Check the permission in your phone settings.');
    }
  }

  void _dropPhoto(String? next) {
    if (_photo != null && _photo != _g?.photo) PhotoStore.delete(_photo!);
    setState(() => _photo = next);
  }

  Future<void> _pickEvery(Every? e) async {
    if (e != null && _every == null && !await _pro('Automatic saving is part of PRO.')) return;
    if (mounted) setState(() => _every = e);
  }

  /// Giữ nguyên lịch cũ nếu không đổi gì, để mốc ngày 31 không bị mất.
  Recurring? _recurring(int? amount) {
    if (_challenge || _every == null || amount == null) return null;
    final old = _g?.recurring;
    if (old != null && old.every == _every && old.amount == amount && old.next == _autoFrom) return old;
    return Recurring(every: _every!, amount: amount, first: _autoFrom);
  }

  Future<void> _pickDate() async {
    final first = dayOf(_now);
    final d = await showDatePicker(
        context: context,
        initialDate: _end.isBefore(first) ? addDays(first, 30) : _end,
        firstDate: first,
        lastDate: addDays(first, 365 * 30));
    if (d != null) setState(() => _end = d);
  }

  Future<void> _save() async {
    if (_saving) return;
    final v = _cur.parse(_amount.text), name = _name.text.trim();
    final auto = _cur.parse(_auto.text), autoMissing = !_challenge && _every != null && auto == null;
    final boxes = _custom && _g == null && v != null ? _boxes(v) : const <int>[];
    final past = _ownTotal && daysBetween(_now, _end) < 0;
    setState(() {
      _nameError = name.isEmpty ? 'What are you saving for?' : null;
      _amountError = v == null
          ? 'Enter an amount above zero'
          : boxes == null
              ? 'Too small for $_count boxes'
              : null;
      _autoError = autoMissing ? 'Enter an amount above zero' : null;
    });
    if (v == null || name.isEmpty || autoMissing || boxes == null) return;
    if (past) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pick a date from today on.')));
      return;
    }
    _saving = true;
    final store = context.read<GoalStore>(), nav = Navigator.of(context);
    final g = _g;
    if (g != null) {
      // Lấy bản mới nhất: heo có thể đã đổi trong lúc màn này đang mở.
      await store.update((store.byId(g.id) ?? g).copyWith(
          name: name,
          target: _challenge ? null : v,
          currencyCode: _code,
          end: _ownTotal ? _end : null,
          skin: _skin,
          photo: () => _photo,
          recurring: () => _recurring(auto)));
    } else {
      await store.create(
          name: name,
          target: _ownTotal ? v : Goal.challengeTarget(_kind, v),
          currencyCode: _code,
          end: _ownTotal ? _end : Goal.challengeEnd(_kind, _now),
          kind: _kind,
          unitAmount: _ownTotal ? 0 : v,
          boxes: boxes,
          reverse: _reverse && _canReverse,
          skin: _skin,
          photo: _photo,
          recurring: _recurring(auto));
    }
    nav.pop();
  }

  String? _plan() {
    final v = _cur.parse(_amount.text);
    if (v == null) return null;
    if (_canReverse) {
      final n = Goal.slotsOf(_kind), word = _kind == GoalKind.week52 ? 'week' : 'day';
      final end = 'You finish with ${_cur.format(Goal.challengeTarget(_kind, v))}.';
      return _reverse
          ? '${_cur.format(v * n)} in $word 1, ${_cur.format(v * (n - 1))} in $word 2, down to ${_cur.format(v)}. $end'
          : '${_cur.format(v)} in $word 1, ${_cur.format(v * 2)} in $word 2, up to ${_cur.format(v * n)}. $end';
    }
    if (_kind == GoalKind.noSpend30) {
      return 'Save ${_cur.format(v)} for every day you buy nothing extra. '
          'A perfect month gives ${_cur.format(Goal.challengeTarget(_kind, v))}.';
    }
    if (_kind == GoalKind.envelope100) {
      return '100 envelopes from ${_cur.format(v)} to ${_cur.format(v * 100)}, one a day in any order. '
          'You finish with ${_cur.format(Goal.challengeTarget(_kind, v))}.';
    }
    if (_custom) {
      final b = _boxes(v);
      if (b == null) return null;
      final s = [...b]..sort();
      return s.first == s.last
          ? '$_count boxes of ${_cur.format(s.first)} each.'
          : '$_count boxes from ${_cur.format(s.first)} to ${_cur.format(s.last)}.';
    }
    final days = daysBetween(_now, _end) + 1;
    final left = v - (_g?.saved ?? 0);
    if (days <= 0 || left <= 0) return null;
    return 'About ${_cur.format((left + days - 1) ~/ days)} a day for ${plural(days, 'day')}.';
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium;
    final plan = _plan();
    // Đã có tiền trong heo thì không đổi loại tiền, vì các khoản cũ không quy đổi được.
    final lockCurrency = (_g?.entries.isNotEmpty ?? false) || (_g?.isChallenge ?? false);
    return Scaffold(
      appBar: AppBar(title: Text(_g == null ? 'New piggy' : 'Edit piggy')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (_g == null) ...[
              _label('How do you want to save?'),
              for (final (k, icon, t, s) in const [
                (GoalKind.flexible, Icons.savings, 'My own goal', 'Any amount, any date, a new amount every day'),
                (GoalKind.week52, Icons.calendar_view_week, '52-week challenge', 'A bit more each week for a year'),
                (GoalKind.envelope100, Icons.mail_outline, '100-envelope challenge', 'Fill 100 envelopes in any order'),
                (GoalKind.penny365, Icons.today, '365-day challenge', 'Start with a cent, add one every day'),
                (GoalKind.noSpend30, Icons.block, '30 no-spend days', 'Save for each day without extra shopping'),
                (GoalKind.custom, Icons.grid_view, 'Make your own', 'Your total, your number of boxes'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                            color: _kind == k ? AppColors.teal : Colors.transparent, width: 2)),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      selected: _kind == k,
                      leading: Icon(icon),
                      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(s),
                      trailing: k != GoalKind.flexible && !pro ? const ProBadge() : null,
                      onTap: () => _pickKind(k),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
            ],
            _label('Saving for'),
            TextField(
                key: const Key('name'),
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null),
                decoration: InputDecoration(
                    hintText: 'A trip, a bike, a rainy day…', counterText: '', errorText: _nameError)),
            if (_g == null) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final (icon, t) in const [
                    (Icons.flight, 'Trip'),
                    (Icons.shield_outlined, 'Emergency fund'),
                    (Icons.phone_iphone, 'New phone'),
                    (Icons.card_giftcard, 'Gifts'),
                    (Icons.home_outlined, 'Home deposit'),
                    (Icons.directions_car_outlined, 'Car'),
                    (Icons.favorite_border, 'Wedding'),
                    (Icons.school_outlined, 'Course'),
                    (Icons.pets, 'Pet'),
                    (Icons.child_care, 'Baby'),
                    (Icons.pedal_bike, 'Bike'),
                    (Icons.build_outlined, 'Repairs'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                          avatar: Icon(icon, size: 18),
                          label: Text(t),
                          onPressed: () => setState(() {
                                _name.text = t;
                                _nameError = null;
                              })),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 16),
            if (_g == null || !_challenge) ...[
              _label(switch (_kind) {
                GoalKind.flexible => 'How much do you need?',
                GoalKind.week52 => 'First week',
                GoalKind.envelope100 => 'Smallest envelope',
                GoalKind.penny365 => 'First day',
                GoalKind.noSpend30 => 'Each no-spend day',
                GoalKind.custom => 'How much in total?',
              }),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextField(
                      key: const Key('target'),
                      controller: _amount,
                      keyboardType: TextInputType.numberWithOptions(decimal: _cur.decimals > 0),
                      onChanged: (_) => setState(() => _amountError = null),
                      decoration: InputDecoration(hintText: '0', errorText: _amountError)),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 128,
                  child: DropdownButtonFormField<String>(
                    initialValue: _code,
                    isExpanded: true,
                    items: [
                      for (final c in Currency.all)
                        DropdownMenuItem(value: c.code, child: Text('${c.code} ${c.symbol.trim()}', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: lockCurrency ? null : (v) => setState(() => _code = v!),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
            ],
            if (_g == null && _canReverse)
              SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: const Text('Start big, finish small'),
                  value: _reverse,
                  onChanged: (v) => setState(() => _reverse = v)),
            if (_g == null && _custom) ...[
              _label('How many boxes?'),
              Wrap(spacing: 8, children: [
                for (final n in const [10, 20, 30, 50, 75, 100, 150, 200])
                  ChoiceChip(label: Text('$n'), selected: _count == n, onSelected: (_) => setState(() => _count = n)),
              ]),
              const SizedBox(height: 14),
              _label('What is in the boxes?'),
              Wrap(spacing: 8, children: [
                for (final (t, grow, mix) in const [
                  ('Same amount', false, false),
                  ('Growing', true, false),
                  ('Surprise', true, true),
                ])
                  ChoiceChip(
                      label: Text(t),
                      selected: _growing == grow && (!grow || _shuffle == mix),
                      onSelected: (_) => setState(() {
                            _growing = grow;
                            _shuffle = mix;
                          })),
              ]),
              const SizedBox(height: 14),
            ],
            if (_ownTotal) ...[
              _label('When do you need it?'),
              Wrap(spacing: 8, children: [
                for (final (t, n) in const [('1 month', 30), ('3 months', 91), ('6 months', 182), ('1 year', 365)])
                  ChoiceChip(
                      label: Text(t),
                      selected: daysBetween(_now, _end) == n,
                      onSelected: (_) => setState(() => _end = addDays(dayOf(_now), n))),
              ]),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                  icon: const Icon(Icons.event), label: Text(dateText(_end)), onPressed: _pickDate),
              const SizedBox(height: 16),
            ],
            if (plan != null && (_g == null || !_challenge)) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(14)),
                child: Text(plan, style: const TextStyle(fontSize: 16, height: 1.35, color: AppColors.ink)),
              ),
              const SizedBox(height: 16),
            ],
            if (!_challenge) ...[
              Row(children: [
                Expanded(child: _label('Add money automatically')),
                if (!pro) const ProBadge(),
              ]),
              Wrap(spacing: 8, children: [
                for (final (t, e) in const [('Off', null), ('Every day', Every.day), ('Every week', Every.week), ('Every month', Every.month)])
                  ChoiceChip(label: Text(t), selected: _every == e, onSelected: (_) => _pickEvery(e)),
              ]),
              if (_every != null) ...[
                const SizedBox(height: 8),
                MoneyField(
                    key: const Key('auto'),
                    controller: _auto,
                    currency: _cur,
                    label: 'Amount',
                    error: _autoError,
                    onChanged: (_) => _autoError == null ? null : setState(() => _autoError = null)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                    icon: const Icon(Icons.event_repeat),
                    label: Text('First one: ${dateText(_autoFrom)}'),
                    onPressed: () async {
                      final d = await showDatePicker(
                          context: context,
                          initialDate: _autoFrom,
                          firstDate: dayOf(_now),
                          lastDate: addDays(dayOf(_now), 366));
                      if (d != null) setState(() => _autoFrom = d);
                    }),
                const Padding(
                    padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text('iPig writes it down for you. Set up the real transfer with your bank.',
                        style: TextStyle(color: AppColors.muted))),
              ],
              const SizedBox(height: 16),
            ],
            _label('Photo'),
            if (PhotoStore.file(_photo) case final f?)
              Stack(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.file(f, height: 170, width: double.infinity, fit: BoxFit.cover)),
                Positioned(
                    top: 6,
                    right: 6,
                    child: IconButton.filledTonal(
                        tooltip: 'Remove photo', icon: const Icon(Icons.close), onPressed: () => _dropPhoto(null))),
              ])
            else
              OutlinedButton.icon(
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add a photo of your goal'),
                  onPressed: _pickPhoto),
            const SizedBox(height: 16),
            _label('Piggy color'),
            SizedBox(
              height: 92,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final (i, s) in PigSkin.all.indexed)
                  Semantics(
                    button: true,
                    selected: i == _skin,
                    label: '${s.name} piggy',
                    child: GestureDetector(
                      onTap: () async {
                        if (i == 0 || i == _skin || await _pro('Piggy colors are part of PRO.')) {
                          if (mounted) setState(() => _skin = i);
                        }
                      },
                      child: Container(
                        width: 84,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: i == _skin ? AppColors.teal : Colors.transparent, width: 2.5)),
                        child: Stack(children: [
                          Positioned.fill(
                              child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: CustomPaint(painter: PigPainter(skin: s)))),
                          if (i > 0 && !pro) const Positioned(top: 4, right: 4, child: ProBadge()),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _save, child: Text(_g == null ? 'Start saving' : 'Save changes')),
          ]),
        ),
      ),
    );
  }

  Widget _label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.ink)));
}
