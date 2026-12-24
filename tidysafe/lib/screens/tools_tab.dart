import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../services/history_store.dart';
import '../services/reminder_service.dart';
import '../services/platform.dart';
import '../theme.dart';
import 'actions.dart';
import 'calendar_screen.dart';
import 'contacts_screen.dart';
import 'history_screen.dart';
import 'shrink_screen.dart';

const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class ToolsTab extends StatelessWidget {
  const ToolsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HistoryStore>(), r = context.watch<ReminderService>();
    final time = TimeOfDay(hour: r.hour, minute: r.minute).format(context);
    Widget one(ToolRow row) => Panel(padding: EdgeInsets.zero, child: row);
    return Narrow(
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        one(ToolRow(
            icon: Icons.photo_size_select_large,
            color: const Color(0xFFBE185D),
            title: 'Shrink photos',
            subtitle: 'Make many large photos smaller at once',
            onTap: () => push(context, const ShrinkScreen()))),
        one(ToolRow(
            icon: Icons.people_alt_outlined,
            color: AppColors.blue,
            title: 'Contacts',
            subtitle: 'Merge duplicates and back up',
            onTap: () => push(context, const ContactsScreen()))),
        one(ToolRow(
            icon: Icons.event_busy,
            color: const Color(0xFFC2410C),
            title: 'Past events',
            subtitle: 'Clear old calendar entries',
            onTap: () => push(context, const CalendarScreen()))),
        one(ToolRow(
            icon: Icons.insights,
            color: const Color(0xFF0E8F83),
            title: 'History',
            subtitle: h.totalBytes > 0 ? '${sizeText(h.totalBytes)} cleaned so far' : 'See what you have cleaned',
            onTap: () => push(context, const HistoryScreen()))),
        one(ToolRow(
            icon: Icons.notifications_outlined,
            color: const Color(0xFF7C3AED),
            title: 'Weekly reminder',
            subtitle: r.on ? '${weekdayNames[r.weekday - 1]} at $time' : 'Off',
            onTap: () => push(context, const ReminderScreen()))),
        one(ToolRow(
            icon: Icons.widgets_outlined,
            color: const Color(0xFFB45309),
            title: 'Storage widget',
            subtitle: 'See free space on your Home Screen',
            onTap: () => push(context, const WidgetHelpScreen()))),
      ]),
    );
  }
}

class ReminderScreen extends StatelessWidget {
  const ReminderScreen({super.key});

  Future<void> _set(BuildContext context, {bool? on, int? weekday, TimeOfDay? time}) async {
    try {
      final ok = await context
          .read<ReminderService>()
          .set(on: on, weekday: weekday, hour: time?.hour, minute: time?.minute);
      if (!ok && context.mounted) toast(context, 'Allow notifications for TidySafe in Settings first.');
    } catch (e) {
      debugPrint('Reminder: $e');
      if (context.mounted) toast(context, 'The reminder could not be set.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = context.watch<ReminderService>();
    final at = TimeOfDay(hour: r.hour, minute: r.minute);
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly reminder')),
      body: Narrow(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Panel(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
                title: const Text('Remind me every week', style: TextStyle(fontWeight: FontWeight.w700)),
                value: r.on,
                onChanged: (v) => _set(context, on: v)),
          ),
          if (r.on) ...[
            Panel(
              child: Wrap(spacing: 8, runSpacing: 4, children: [
                for (var d = 1; d <= 7; d++)
                  ChoiceChip(
                      label: Text(weekdayNames[d - 1].substring(0, 3)),
                      tooltip: weekdayNames[d - 1],
                      selected: r.weekday == d,
                      onSelected: (_) => _set(context, weekday: d)),
              ]),
            ),
            Panel(
              padding: EdgeInsets.zero,
              child: ListTile(
                  title: const Text('Time', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: Text(at.format(context), style: const TextStyle(fontSize: 16)),
                  onTap: () async {
                    final t = await showTimePicker(context: context, initialTime: at);
                    if (t != null && context.mounted) await _set(context, time: t);
                  }),
            ),
          ],
        ]),
      ),
    );
  }
}

class WidgetHelpScreen extends StatelessWidget {
  const WidgetHelpScreen({super.key});

  static const _android = [
    'Touch and hold an empty spot on your home screen.',
    'Tap Widgets.',
    'Find TidySafe, then drag the widget to where you want it.',
  ];
  static const _iphone = [
    'Touch and hold an empty spot on your Home Screen.',
    'Tap Edit, then Add Widget.',
    'Search for TidySafe and choose a size.',
    'Tap Add Widget, then Done.',
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Storage widget')),
        body: Narrow(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            for (final (i, s) in (Phone.android ? _android : _iphone).indexed)
              Panel(
                child: Row(children: [
                  CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.blue,
                      child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 14),
                  Expanded(child: Text(s, style: const TextStyle(fontSize: 16, height: 1.35))),
                ]),
              ),
            if (!Phone.android) const Text('On iOS 16 or later you can also add it to the Lock Screen.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          ]),
        ),
      );
}
