import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../services/history_store.dart';
import '../services/premium_service.dart';
import '../services/vault_store.dart';
import '../services/platform.dart';
import '../theme.dart';
import 'actions.dart';
import 'paywall_screen.dart';
import 'vault_tab.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PremiumService>(), v = context.watch<VaultStore>(), h = context.watch<HistoryStore>();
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
                    leading: const Icon(Icons.workspace_premium, color: AppColors.blue),
                    title: const Text('TidySafe PRO is on'),
                    subtitle: const Text('Manage subscription'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openLink(context, AppConfig.manageSubscriptionsUrl))
              else
                ListTile(
                    leading: const Icon(Icons.workspace_premium, color: AppColors.blue),
                    title: const Text('Get TidySafe PRO', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Unlimited cleaning, compression and vault'),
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
            if (v.hasPin)
              _group([
                SwitchListTile(
                    secondary: Icon(Phone.android ? Icons.fingerprint : Icons.face),
                    title: Text('Open vault with ${Phone.face}'),
                    subtitle: Text(Phone.android ? 'Or your screen lock' : 'Or Touch ID, or your device passcode'),
                    value: v.biometrics,
                    onChanged: v.setBiometrics),
                ListTile(
                    leading: const Icon(Icons.password),
                    title: const Text('Change vault passcode'),
                    subtitle: v.unlocked ? null : const Text('Open the vault first'),
                    enabled: v.unlocked,
                    onTap: () => push(
                        context,
                        Builder(
                            builder: (c) => Scaffold(
                                appBar: AppBar(title: const Text('New passcode')),
                                body: NewPin(onDone: (pin) async {
                                  await v.setPin(pin);
                                  if (c.mounted) Navigator.pop(c);
                                }))))),
              ]),
            _group([
              ListTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('Photos, contacts and calendar access'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openAppSettings(context)),
              ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Clear history'),
                  enabled: h.records.isNotEmpty,
                  onTap: () async {
                    if (await confirm(context, 'Clear history?', 'Only the list is cleared. Your files are not touched.', 'Clear')) {
                      await h.clear();
                    }
                  }),
            ]),
            _group([
              if (AppConfig.appStoreId.isNotEmpty) link(Icons.star_outline, 'Rate TidySafe', AppConfig.reviewUrl),
              link(Icons.mail_outline, 'Contact support', 'mailto:${AppConfig.supportEmail}?subject=TidySafe'),
              link(Icons.description_outlined, 'Terms of Use', AppConfig.termsUrl),
              if (AppConfig.privacyPolicyUrl.isNotEmpty)
                link(Icons.lock_outline, 'Privacy Policy', AppConfig.privacyPolicyUrl),
            ]),
            const Text(
                'Everything is checked on this device. Nothing is uploaded.\nVersion ${AppConfig.appVersion}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, height: 1.5)),
          ]),
        ),
      ),
    );
  }

  /// Mỗi dòng là một vùng riêng cho VoiceOver.
  Widget _group(List<Widget> tiles) =>
      Panel(padding: EdgeInsets.zero, child: Column(children: [for (final t in tiles) MergeSemantics(child: t)]));
}
