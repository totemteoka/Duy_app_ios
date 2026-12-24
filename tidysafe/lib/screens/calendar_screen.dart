import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/device.dart';
import '../services/history_store.dart';
import '../theme.dart';
import 'actions.dart';

/// Xóa sự kiện đã qua.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const _ages = [(30, '1 month'), (180, '6 months'), (365, '1 year'), (1095, '3 years')];
  late final Device _d = context.read<Device>();
  Access _access = Access.ask;
  List<PastEvent>? _list;
  String? _error;
  int _age = 365;
  bool _busy = false;
  final Set<String> _picked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool ask = false}) async {
    try {
      final a = await _d.calendarAccess(ask: ask);
      final age = _age;
      final list = a.ok ? await _d.listEvents(DateTime.now().subtract(Duration(days: age))) : null;
      if (!mounted || age != _age) return;
      setState(() {
        _access = a;
        _list = list?..sort((x, y) => y.start.compareTo(x.start));
        _picked.clear();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _delete() async {
    final ids = [for (final e in _list!) if (_picked.contains(e.id)) e.id];
    final n = await allowance(context, FreeUse.events, ids.length, 'event');
    if (n == 0 || !mounted) return;
    if (!await confirm(context, 'Delete ${plural(n, 'event')}?',
            'They are removed from every device that shares this calendar. This cannot be undone.', 'Delete') ||
        !mounted) {
      return;
    }
    final history = context.read<HistoryStore>();
    setState(() => _busy = true);
    try {
      final done = await _d.deleteEvents(ids.take(n).toList());
      await history.add(CleanKind.calendar, done, 0);
      if (mounted) await spend(context, FreeUse.events, done);
      if (mounted) toast(context, 'Deleted ${plural(done, 'event')}.');
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final denied = _access == Access.denied;
    return Scaffold(
      appBar: AppBar(title: const Text('Past events'), actions: [
        if (list != null && list.isNotEmpty)
          TextButton(
              onPressed: () => setState(() =>
                  _picked.isEmpty ? _picked.addAll([for (final e in list) e.id]) : _picked.clear()),
              child: Text(_picked.isEmpty ? 'Select all' : 'Clear')),
      ]),
      body: _error != null
          ? EmptyNote(icon: Icons.error_outline, title: 'Could not open the calendar', text: _error!, action: 'Try again', onAction: _load)
          : !_access.ok
              ? EmptyNote(
                  icon: Icons.event_busy,
                  title: denied ? 'Calendar access is off' : 'Clear old events',
                  text: denied
                      ? 'Turn on full Calendar access for TidySafe in Settings.'
                      : 'Remove events from months or years ago. Your calendar stays on this device.',
                  action: denied ? 'Open Settings' : 'Continue',
                  onAction: denied ? () => openAppSettings(context) : () => _load(ask: true))
              : list == null || _busy
                  ? const Center(child: CircularProgressIndicator())
                  : Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Wrap(spacing: 8, children: [
                          for (final a in _ages)
                            ChoiceChip(
                                label: Text('Over ${a.$2}'),
                                selected: _age == a.$1,
                                onSelected: (_) {
                                  setState(() => _age = a.$1);
                                  _load();
                                }),
                        ]),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20),
                        child: Text('Repeating events and meetings with guests are left out, so nobody gets a cancellation.',
                            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                      ),
                      Expanded(
                        child: list.isEmpty
                            ? const EmptyNote(icon: Icons.verified_outlined, title: 'Nothing this old', text: 'Try a shorter time.')
                            : Narrow(
                                child: ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: list.length,
                                  itemBuilder: (_, i) => Panel(
                                    padding: EdgeInsets.zero,
                                    child: CheckboxListTile(
                                        value: _picked.contains(list[i].id),
                                        title: Text(list[i].title.isEmpty ? 'Untitled' : list[i].title,
                                            style: const TextStyle(fontWeight: FontWeight.w600)),
                                        subtitle: Text('${dateText(list[i].start)} · ${list[i].calendar}'),
                                        onChanged: (v) =>
                                            setState(() => v! ? _picked.add(list[i].id) : _picked.remove(list[i].id))),
                                  ),
                                ),
                              ),
                      ),
                      if (_picked.isNotEmpty) DangerBar(label: 'Delete ${_picked.length}', onPressed: _delete),
                    ]),
    );
  }
}
