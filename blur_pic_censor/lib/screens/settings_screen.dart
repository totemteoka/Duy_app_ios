import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import 'paywall_screen.dart';

Future<void> openLink(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Mở trang chính sách đã đăng, hoặc bản có sẵn trong app nếu chưa có link.
void openPrivacy(BuildContext context) => AppConfig.privacyPolicyUrl.isEmpty
    ? Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyScreen()))
    : openLink(AppConfig.privacyPolicyUrl);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PremiumService>();
    Widget row(IconData icon, String title, VoidCallback? onTap, {String? subtitle}) => ListTile(
        leading: Icon(icon), title: Text(title), subtitle: subtitle == null ? null : Text(subtitle), onTap: onTap);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(children: [
            if (p.isPremium)
              row(Icons.workspace_premium, 'Blur Pic PRO is active', () => openLink(AppConfig.manageSubscriptionsUrl),
                  subtitle: 'Manage subscription')
            else
              row(Icons.workspace_premium_outlined, 'Upgrade to PRO', () => openPaywall(context),
                  subtitle: 'Text & plates, long videos, many photos, all effects'),
            row(Icons.restore, 'Restore Purchases', p.busy ? null : () async {
              final msg = await p.restore();
              if (context.mounted) toast(context, msg);
            }),
            const Divider(),
            row(Icons.star_outline, 'Rate the App', () => openLink(AppConfig.reviewUrl)),
            row(
                Icons.mail_outline,
                'Contact Us',
                () => openLink(
                    'mailto:${AppConfig.supportEmail}?subject=${Uri.encodeComponent('Blur Pic Censor ${AppConfig.appVersion}')}'),
                subtitle: AppConfig.supportEmail),
            const Divider(),
            row(Icons.privacy_tip_outlined, 'Privacy Policy', () => openPrivacy(context)),
            row(Icons.description_outlined, 'Terms of Use', () => openLink(AppConfig.termsUrl)),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Version ${AppConfig.appVersion}',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Bản rút gọn của docs/LEGAL_PAGES.md, đọc được cả khi không có mạng.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _text = [
    ('Your photos and videos stay on your device',
        'Photos and videos are opened and edited on your device only. Finding faces, text, codes and people is done by your device. Privacy Check reads the location, date and camera details of the photo you check, only to show them to you. We have no servers and no accounts, and we never receive your photos, your videos or anything found in them.'),
    ('Saved copies',
        'A saved copy is written to your photo library only when you tap Save. Location, date and camera details are removed from it. Your original photo or video is not changed.'),
    ('Permissions',
        'The camera is used only when you tap Take a Photo. Photos access is used to open what you choose and to save your results.'),
    ('Purchases',
        'Subscriptions are handled by Apple. We never see your payment details. The app asks the App Store on your device whether a subscription is active.'),
    ('No ads, no tracking', 'The app contains no ads, no analytics and no tracking.'),
    ('Contact', AppConfig.supportEmail),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Privacy Policy')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              for (final (t, b) in _text) ...[
                Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(b, style: const TextStyle(color: AppColors.muted, height: 1.45)),
                const SizedBox(height: 20),
              ],
            ]),
          ),
        ),
      );
}
