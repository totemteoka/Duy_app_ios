import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';

import '../models.dart';
import '../services/app_state.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final q = _query.toLowerCase();
    final items = q.isEmpty
        ? app.history
        : app.history
            .where((h) => h.title.toLowerCase().contains(q) || h.url.toLowerCase().contains(q))
            .toList();

    return WideScaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (app.history.isNotEmpty)
            TextButton(
              onPressed: () => _confirmClear(context),
              child: const Text('Clear', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search history',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Text('No history', style: TextStyle(color: Colors.grey)),
                  )
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final h = items[i];
                      final showHeader = i == 0 || !_sameDay(items[i - 1].visitedAt, h.visitedAt);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showHeader)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Text(_dayLabel(h.visitedAt),
                                  style: Theme.of(context).textTheme.labelLarge),
                            ),
                          _tile(context, app, h),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, AppState app, HistoryEntry h) => Dismissible(
        key: ObjectKey(h),
        direction: DismissDirection.endToStart,
        background: Container(
          color: Colors.red,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        onDismissed: (_) => app.removeHistory(h),
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.history),
          title: Text(h.title.isEmpty ? h.url : h.title,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(h.url, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(_time(h.visitedAt), style: const TextStyle(color: Colors.grey)),
          onTap: () => Navigator.pop(context, h.url),
        ),
      );

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all history?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true && context.mounted) await context.read<AppState>().clearHistory();
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _dayLabel(DateTime d) {
    final now = DateTime.now();
    if (_sameDay(d, now)) return 'Today';
    if (_sameDay(d, now.subtract(const Duration(days: 1)))) return 'Yesterday';
    return '${d.day}/${d.month}/${d.year}';
  }

  static String _time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
