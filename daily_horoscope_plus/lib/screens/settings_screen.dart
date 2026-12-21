import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/engagement_service.dart';
import '../services/notification_service.dart';
import '../services/premium_service.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'paywall_screen.dart';
import 'profile_editor.dart';
import 'today_extras.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _tile(IconData icon, String title, {String? subtitle, VoidCallback? onTap, Widget? trailing}) => ListTile(
        leading: Icon(icon, color: AppColors.goldDeep),
        title: Text(title, style: const TextStyle(color: AppColors.text)),
        subtitle: subtitle == null ? null : Text(subtitle, style: const TextStyle(color: AppColors.muted)),
        trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right, color: AppColors.muted)),
        onTap: onTap,
      );

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileService>();
    final premium = context.watch<PremiumService>();
    final sign = profile.sign;
    final eng = context.watch<EngagementService>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            Panel(
              color: premium.isPremium ? AppColors.card : AppColors.wine,
              onTap: premium.isPremium ? null : () => openPaywall(context),
              child: Row(children: [
                const Icon(Icons.auto_awesome, color: AppColors.gold, size: 32),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(premium.isPremium ? 'You are PRO' : 'Upgrade to PRO',
                        style: const TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(
                        premium.isPremium
                            ? 'All horoscopes, reports and readings are unlocked.'
                            : 'Tarot readings, moon sign, lucky days, weekly & yearly horoscopes and more.',
                        style: const TextStyle(color: AppColors.text, fontSize: 13)),
                  ]),
                ),
                if (!premium.isPremium) const Icon(Icons.chevron_right, color: AppColors.gold),
              ]),
            ),
            const SectionTitle('Profile'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                _tile(Icons.person_outline, profile.name.isEmpty ? 'My profile' : profile.name,
                    subtitle: [
                      if (profile.birthday != null) formatBirthday(profile.birthday!),
                      if (sign != null) sign.name,
                    ].join(' · ').ifEmpty('Add your name and birthday'),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => Scaffold(
                                  appBar: AppBar(title: const Text('My Profile')),
                                  body: ListView(padding: const EdgeInsets.all(20), children: [
                                    ProfileForm(submitLabel: 'Save', onSaved: () => Navigator.pop(context)),
                                  ]),
                                )))),
                _tile(Icons.group_outlined, 'Loved ones',
                    subtitle: '${profile.people.length} saved',
                    trailing: TextButton(
                      onPressed: () {
                        if (!premium.isPremium && profile.people.length >= ProfileService.freePeopleLimit) {
                          openPaywall(context, reason: 'Follow unlimited loved ones with PRO');
                        } else {
                          editPerson(context);
                        }
                      },
                      child: const Text('Add'),
                    )),
              ]),
            ),
            const SectionTitle('Notifications'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined, color: AppColors.goldDeep),
                  title: const Text('Daily horoscope reminder', style: TextStyle(color: AppColors.text)),
                  value: eng.reminderOn,
                  onChanged: (v) => v ? enableReminder(context) : disableReminder(context),
                ),
                if (eng.reminderOn)
                  _tile(Icons.schedule, 'Reminder time',
                      subtitle: TimeOfDay(hour: eng.reminderHour, minute: eng.reminderMinute).format(context),
                      onTap: () async {
                    final t = await showTimePicker(
                        context: context, initialTime: TimeOfDay(hour: eng.reminderHour, minute: eng.reminderMinute));
                    if (t != null && context.mounted) await enableReminder(context, time: t);
                  }),
              ]),
            ),
            const SectionTitle('Subscription'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                _tile(Icons.restore, 'Restore Purchases', onTap: () async {
                  final msg = await premium.restore();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                  }
                }),
                _tile(Icons.manage_accounts_outlined, 'Manage Subscription',
                    onTap: () => _open(AppConfig.manageSubscriptionsUrl)),
              ]),
            ),
            const SectionTitle('About'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                _tile(Icons.star_outline, 'Rate Daily Horoscope Plus', onTap: () => _open(AppConfig.reviewUrl)),
                _tile(Icons.ios_share, 'Share with friends',
                    onTap: () => SharePlus.instance.share(ShareParams(
                        text: 'Check your daily horoscope with Daily Horoscope Plus: ${AppConfig.appUrl}'))),
                _tile(Icons.mail_outline, 'Contact support',
                    onTap: () => _open('mailto:${AppConfig.supportEmail}?subject=Daily%20Horoscope%20Plus')),
                _tile(Icons.privacy_tip_outlined, 'Privacy Policy', onTap: () => _open(AppConfig.privacyPolicyUrl)),
                _tile(Icons.tune, 'Privacy Choices', onTap: () => _open(AppConfig.privacyChoicesUrl)),
                _tile(Icons.description_outlined, 'Terms of Use', onTap: () => _open(AppConfig.termsUrl)),
                _tile(Icons.delete_outline, 'Erase my data', onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Erase my data?'),
                      content: const Text('Your profile and loved ones will be removed from this device.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Erase')),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    await context.read<ProfileService>().reset();
                    await NotificationService.instance.cancelDaily();
                    if (context.mounted) await context.read<EngagementService>().load();
                    if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
                  }
                }),
              ]),
            ),
            const SizedBox(height: 18),
            const Text('Daily Horoscope Plus ${AppConfig.appVersion}\nFor entertainment purposes only.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
