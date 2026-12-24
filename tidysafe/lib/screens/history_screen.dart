import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../services/history_store.dart';
import '../services/platform.dart';
import '../theme.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static (IconData, String) _look(CleanRecord r) => switch (r.kind) {
        CleanKind.photos => (Icons.photo_outlined, 'Deleted ${plural(r.count, 'item')}'),
        CleanKind.video => (Icons.compress, 'Compressed ${plural(r.count, 'video')}'),
        CleanKind.shrink => (Icons.photo_size_select_large, 'Shrank ${plural(r.count, 'photo')}'),
        CleanKind.contacts => (Icons.people_alt_outlined, 'Removed ${plural(r.count, 'extra contact')}'),
        CleanKind.calendar => (Icons.event_busy, 'Deleted ${plural(r.count, 'event')}'),
      };

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HistoryStore>();
    final weeks = h.weekly(8);
    final top = max(1, weeks.reduce(max));
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: h.records.isEmpty
          ? const EmptyNote(icon: Icons.insights, title: 'Nothing cleaned yet', text: 'What you delete, compress and merge will be counted here.')
          : Narrow(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sizeText(h.totalBytes),
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const Text('cleaned with TidySafe', style: TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 18),
                    Semantics(
                      label: 'Last 8 weeks, oldest first: ${weeks.map((b) => b == 0 ? 'none' : sizeText(b)).join(', ')}',
                      child: ExcludeSemantics(
                        child: SizedBox(
                          height: 120,
                          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            for (final (i, b) in weeks.indexed)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                                    if (b == top)
                                      FittedBox(
                                          child: Text(sizeText(b),
                                              style: const TextStyle(fontSize: 11, color: AppColors.ink, fontWeight: FontWeight.w600))),
                                    const SizedBox(height: 4),
                                    Container(
                                        height: 4 + 90 * b / top,
                                        decoration: BoxDecoration(
                                            color: i == weeks.length - 1 ? AppColors.blue : const Color(0xFFA9C1F5),
                                            borderRadius: BorderRadius.circular(5))),
                                  ]),
                                ),
                              ),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
                      Text('8 weeks ago', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                      Text('This week', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                    ])),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(!Phone.android
                          ? 'Deleted photos keep using space until you empty Recently Deleted in Photos.'
                          : Phone.sdk >= 30
                              ? 'Deleted photos keep using space while they are in the trash, up to 30 days.'
                              : 'Space is freed as soon as you delete.',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ),
                for (final r in h.records.take(100))
                  Panel(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                        leading: Icon(_look(r).$1, color: AppColors.blue),
                        title: Text(_look(r).$2),
                        subtitle: Text(dateText(r.at)),
                        trailing: r.bytes > 0 ? Text(sizeText(r.bytes), style: const TextStyle(fontWeight: FontWeight.w700)) : null),
                  ),
              ]),
            ),
    );
  }
}
