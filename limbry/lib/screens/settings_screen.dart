import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../game/life.dart';
import '../models/profile.dart';
import '../services/app_store.dart';
import '../services/notification_service.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/figure.dart';
import '../widgets/paper.dart';
import '../widgets/profile_form.dart';
import '../game/poses.dart';
import 'actions.dart';
import 'onboarding_screen.dart';
import 'paywall_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PremiumService>(), s = context.watch<AppStore>(), r = s.reminders;
    Widget link(IconData i, String t, String url) => ListTile(leading: Icon(i), title: Text(t), trailing: const Icon(Icons.chevron_right), onTap: () => openLink(context, url));

    Future<void> remind(bool on, void Function(ReminderPrefs) change) async {
      if (on && !await NotificationService.instance.requestPermission()) {
        if (context.mounted) toast(context, 'Allow notifications for Limbry in your phone settings first.');
        return;
      }
      await s.setReminders(change);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            _group([
              ListTile(
                  leading: const Icon(Icons.workspace_premium, color: AppColors.teal),
                  title: Text(p.isPremium ? 'Limbry PRO is on' : 'Get Limbry PRO', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(p.isPremium ? 'Manage subscription' : 'All plans, workouts, menus and careers'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => p.isPremium ? openLink(context, AppConfig.manageSubscriptionsUrl) : openPaywall(context)),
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
              ListTile(leading: const Icon(Icons.person_outline), title: const Text('Body and goals'), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, const ProfileScreen())),
              ListTile(leading: const Icon(Icons.face), title: const Text('My character'), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, const LookScreen())),
              SwitchListTile(secondary: const Icon(Icons.volume_up_outlined), title: const Text('Workout sounds'), subtitle: const Text('Your music keeps playing'), value: s.sound, onChanged: (v) => s.update(() => s.sound = v)),
            ]),
            const Heading('Reminders'),
            _group([
              SwitchListTile(title: const Text('Time to train'), subtitle: Text('Every day at ${TimeOfDay(hour: r.trainAt ~/ 60, minute: r.trainAt % 60).format(context)}'), value: r.train, onChanged: (v) => remind(v, (x) => x.train = v)),
              if (r.train)
                ListTile(
                    title: const Text('Change the time'),
                    trailing: const Icon(Icons.schedule),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: r.trainAt ~/ 60, minute: r.trainAt % 60));
                      if (t != null) await s.setReminders((x) => x.trainAt = t.hour * 60 + t.minute);
                    }),
              SwitchListTile(title: const Text('Drink water'), value: r.water, onChanged: (v) => remind(v, (x) => x.water = v)),
              SwitchListTile(title: const Text('Stand up breaks'), subtitle: const Text('On weekdays, during the day'), value: r.breaks, onChanged: (v) => remind(v, (x) => x.breaks = v)),
              SwitchListTile(title: const Text('Weekly body report'), subtitle: const Text('Monday morning at 9'), value: r.report, onChanged: (v) => remind(v, (x) => x.report = v)),
            ]),
            const Heading('Help'),
            _group([
              ListTile(leading: const Icon(Icons.menu_book_outlined), title: const Text('Where our advice comes from'), trailing: const Icon(Icons.chevron_right), onTap: () => push(context, const SourcesScreen())),
              if (AppConfig.appStoreId.isNotEmpty) link(Icons.star_outline, 'Rate Limbry', AppConfig.reviewUrl),
              link(Icons.mail_outline, 'Contact support', 'mailto:${AppConfig.supportEmail}?subject=Limbry'),
              link(Icons.description_outlined, 'Terms of Use', AppConfig.termsUrl),
              if (AppConfig.privacyPolicyUrl.isNotEmpty) link(Icons.lock_outline, 'Privacy Policy', AppConfig.privacyPolicyUrl),
              ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Erase all my data'),
                  onTap: () async {
                    final life = context.read<LifeStore>(), nav = Navigator.of(context);
                    final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                              title: const Text('Erase everything?'),
                              content: const Text('Your profile, history, own workouts and Life Up game are removed from this phone. This cannot be undone. A PRO subscription is not affected.'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Erase')),
                              ],
                            ));
                    if (ok != true) return;
                    await life.reset();
                    nav.popUntil((x) => x.isFirst);
                    await s.erase();
                  }),
            ]),
            const Text('Everything stays on this phone. Nothing is uploaded.\nVersion ${AppConfig.appVersion}', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.5)),
          ]),
        ),
      ),
    );
  }

  /// Mỗi dòng là một vùng riêng cho VoiceOver.
  Widget _group(List<Widget> tiles) => Panel(padding: EdgeInsets.zero, child: Column(children: [for (final t in tiles) MergeSemantics(child: t)]));
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    void save() => s.update(() {
          if (s.profile.minor && s.profile.goal == Goal.lose) s.profile.goal = Goal.keep;
        });
    return Scaffold(
      appBar: AppBar(title: const Text('Body and goals')),
      body: SafeArea(child: Narrow(child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [BodyForm(s.profile, save), const SizedBox(height: 22), GoalForm(s.profile, save)]))),
    );
  }
}

class LookScreen extends StatelessWidget {
  const LookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LifeStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('My character')),
      body: SafeArea(
        child: Narrow(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
            Picture(scene: 'park', ratio: 1.2, child: FigureView(wave, look: l.look, mood: 1, label: 'Your character')),
            const SizedBox(height: 18),
            LookForm(l.baseLook, (v) => l.baseLook = v),
          ]),
        ),
      ),
    );
  }
}

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sources')),
        body: SafeArea(
          child: Narrow(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              const Panel(color: AppColors.goldTint, child: Bullet(safetyNote, icon: Icons.health_and_safety_outlined, color: AppColors.ink)),
              for (final (what, who, url) in AppConfig.sources)
                Tile(title: what, subtitle: who, trailing: const Icon(Icons.open_in_new), onTap: () => openLink(context, url)),
              const Text('Calories and portions are estimates. Real needs differ from person to person.', textAlign: TextAlign.center, style: mutedText),
            ]),
          ),
        ),
      );
}
