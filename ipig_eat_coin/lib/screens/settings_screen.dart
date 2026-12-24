import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/csv_export.dart';
import '../services/goal_store.dart';
import '../services/notification_service.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/lock_gate.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';
import 'share_card.dart';

Future<void> openLink(BuildContext context, String url) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) toast(context, 'Could not open $url');
}

/// Xin quyền thông báo rồi bật hoặc tắt nhắc.
Future<void> toggleReminder(BuildContext context, GoalStore s, bool on) async {
  if (on) {
    var ok = false;
    try {
      ok = await NotificationService.instance.requestPermission();
    } catch (e) {
      debugPrint('Permission: $e');
    }
    if (!ok) {
      if (context.mounted) toast(context, 'Allow notifications for iPig in your phone settings first.');
      return;
    }
  }
  await s.setReminder(on: on);
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _time(BuildContext context, GoalStore s) async {
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute));
    if (t != null) await s.setReminder(on: s.reminderOn, hour: t.hour, minute: t.minute);
  }

  Future<void> _lock(BuildContext context, GoalStore s, bool on) async {
    final ok = await confirmOwner(on ? 'Turn on the app lock' : 'Turn off the app lock');
    if (ok == null) {
      if (!on) return s.setLock(false);
      if (context.mounted) toast(context, 'Set up a passcode on this device first.');
      return;
    }
    if (ok) await s.setLock(on);
  }

  Future<void> _export(BuildContext context, GoalStore s) async {
    if (!context.read<PremiumService>().isPremium) {
      return openPaywall(context, reason: 'Take your history to Excel, Numbers or Sheets.');
    }
    // Ký tự BOM để Excel đọc đúng chữ có dấu.
    final bytes = utf8.encode('\uFEFF${buildCsv([...s.active, ...s.finished], s.spend)}');
    final ok = await shareFile(context, 'ipig.csv', bytes, 'text/csv');
    if (!ok && context.mounted) toast(context, 'Could not create the file.');
  }

  Future<void> _erase(BuildContext context, GoalStore s) async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Erase everything?'),
        content: const Text('All piggies, expenses, badges and their history will be deleted from this device. '
            'This cannot be undone. A PRO subscription is not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Erase')),
        ],
      ),
    );
    if (ok != true) return;
    await s.eraseAll();
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GoalStore>(), p = context.watch<PremiumService>();
    final time = TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute).format(context);
    Widget link(IconData i, String t, String url) => ListTile(
        leading: Icon(i), title: Text(t), trailing: const Icon(Icons.chevron_right), onTap: () => openLink(context, url));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            _group([
              if (p.isPremium)
                ListTile(
                    leading: const Icon(Icons.workspace_premium, color: AppColors.teal),
                    title: const Text('iPig PRO is on'),
                    subtitle: const Text('Manage subscription'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openLink(context, AppConfig.manageSubscriptionsUrl))
              else
                ListTile(
                    leading: const Icon(Icons.workspace_premium, color: AppColors.teal),
                    title: const Text('Get iPig PRO', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('More piggies, challenges, budgets and outfits'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPaywall(context)),
              ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore purchases'),
                  enabled: !p.busy,
                  onTap: () async {
                    final msg = await p.restore();
                    if (context.mounted) toast(context, msg);
                  }),
            ]),
            _group([
              SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Daily reminder'),
                  subtitle: const Text('Only on days the piggy is still hungry'),
                  value: s.reminderOn,
                  onChanged: (v) => toggleReminder(context, s, v)),
              ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Reminder time'),
                  trailing: Text(time, style: const TextStyle(fontSize: 16)),
                  enabled: s.reminderOn,
                  onTap: () => _time(context, s)),
            ]),
            _group([
              SwitchListTile(
                  secondary: const Icon(Icons.lock_outline),
                  title: const Text('App lock'),
                  subtitle: const Text('Face ID, fingerprint or device passcode'),
                  value: s.lockOn,
                  onChanged: (v) => _lock(context, s, v)),
              Builder(
                  builder: (c) => ListTile(
                      leading: const Icon(Icons.table_chart_outlined),
                      title: const Text('Export to CSV'),
                      trailing: p.isPremium ? const Icon(Icons.chevron_right) : const ProBadge(),
                      onTap: () => _export(c, s))),
            ]),
            _group([
              link(Icons.star_outline, 'Rate iPig', AppConfig.reviewUrl),
              link(Icons.mail_outline, 'Contact support', 'mailto:${AppConfig.supportEmail}?subject=iPig'),
              link(Icons.description_outlined, 'Terms of Use', AppConfig.termsUrl),
              if (AppConfig.privacyPolicyUrl.isNotEmpty)
                link(Icons.lock_outline, 'Privacy Policy', AppConfig.privacyPolicyUrl),
            ]),
            _group([
              ListTile(
                  leading: const Icon(Icons.delete_outline, color: Color(0xFFB3261E)),
                  title: const Text('Erase all data', style: TextStyle(color: Color(0xFFB3261E))),
                  onTap: () => _erase(context, s)),
            ]),
            const Text(
                'iPig keeps track of what you save. It does not hold or move real money.\nVersion ${AppConfig.appVersion}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, height: 1.5)),
          ]),
        ),
      ),
    );
  }

  /// Mỗi dòng là một vùng riêng cho VoiceOver, nếu không các dòng bị gộp chồng lên nhau.
  Widget _group(List<Widget> tiles) =>
      Panel(padding: EdgeInsets.zero, child: Column(children: [for (final t in tiles) MergeSemantics(child: t)]));
}
