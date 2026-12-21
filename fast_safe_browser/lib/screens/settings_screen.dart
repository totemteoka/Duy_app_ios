import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models.dart';
import '../services/app_state.dart';
import '../services/lock_service.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/pattern_lock.dart';
import 'bookmarks_screen.dart';
import 'lock_screen.dart';
import 'paywall_screen.dart';
import 'privacy_report_screen.dart';
import 'site_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lock = context.watch<LockService>();
    final premium = context.watch<PremiumService>();
    final isPro = premium.isPremium;

    return WideScaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _premiumCard(context, premium),

          const _Header('Security'),
          SwitchListTile(
            secondary: const Icon(Icons.pattern),
            title: const Text('Pattern lock'),
            subtitle: const Text('Ask for your pattern every time you return to the app'),
            value: lock.enabled,
            onChanged: (on) => on ? _setPattern(context) : _disableLock(context),
          ),
          if (lock.enabled)
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Change pattern'),
              onTap: () async {
                if (await _verifyCurrent(context) && context.mounted) _setPattern(context);
              },
            ),
          if (lock.enabled && lock.biometricAvailable)
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: Row(children: [
                const Text('Face ID / Touch ID'),
                if (!isPro) ...[const SizedBox(width: 8), const _Pro()],
              ]),
              value: isPro && lock.biometricEnabled,
              onChanged: (v) => isPro ? lock.setBiometric(v) : openPaywall(context),
            ),
          SwitchListTile(
            secondary: const Icon(Icons.enhanced_encryption_outlined),
            title: Row(children: [
              const Flexible(child: Text('Lock private tabs')),
              if (!isPro) ...[const SizedBox(width: 8), const _Pro()],
            ]),
            subtitle: Text(lock.deviceAuthAvailable
                ? 'Use Face ID, Touch ID or your passcode to open private tabs'
                : 'Set up a screen lock on this device to use this option'),
            value: isPro && app.lockPrivateTabs,
            onChanged: !isPro
                ? (_) => openPaywall(context)
                : lock.deviceAuthAvailable
                    ? (v) async {
                        // Xác thực trước khi bật để chắc chắn người dùng mở lại được.
                        if (!v || await lock.authenticate('Confirm to lock private tabs')) {
                          await app.setLockPrivateTabs(v);
                        }
                      }
                    : null,
          ),

          const _Header('Appearance'),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: const Text('App theme'),
            trailing: DropdownButton<int>(
              value: app.themeMode,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 0, child: Text('System')),
                DropdownMenuItem(value: 1, child: Text('Light')),
                DropdownMenuItem(value: 2, child: Text('Dark')),
              ],
              onChanged: (v) => v == null ? null : app.setThemeMode(v),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Row(children: [
              const Text('Accent color'),
              if (!isPro) ...[const SizedBox(width: 8), const _Pro()],
            ]),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < accentColors.length; i++)
                  Tooltip(
                    message: accentNames[i],
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          i == 0 || isPro ? app.setAccent(i) : openPaywall(context),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: accentColors[i],
                        child: (isPro ? app.accentIndex : 0) == i
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : (!isPro && i > 0
                                ? const Icon(Icons.lock, color: Colors.white70, size: 14)
                                : null),
                      ),
                    ),
                  ),
              ]),
            ),
          ),

          const _Header('Browsing'),
          ListTile(
            leading: const Icon(Icons.home_outlined),
            title: const Text('Homepage'),
            subtitle: Text(app.homepage.isEmpty ? 'Start page' : app.homepage),
            onTap: () => _editHomepage(context, app),
          ),
          ListTile(
            leading: const Icon(Icons.search),
            title: const Text('Search engine'),
            trailing: DropdownButton<SearchEngine>(
              value: app.searchEngine,
              underline: const SizedBox(),
              items: [
                for (final e in SearchEngine.values)
                  DropdownMenuItem(value: e, child: Text(e.label)),
              ],
              onChanged: (e) => e == null ? null : app.setSearchEngine(e),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.format_size),
            title: Text('Text size: ${app.textScale}%'),
            subtitle: Slider(
              min: 50,
              max: 200,
              divisions: 15,
              value: app.textScale.toDouble(),
              label: '${app.textScale}%',
              onChanged: (v) => app.setTextScale(v.round()),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.block),
            title: Row(children: [
              const Text('Block ads'),
              if (!isPro) ...[const SizedBox(width: 8), const _Pro()],
            ]),
            value: isPro && app.adBlock,
            onChanged: (v) => isPro ? app.setAdBlock(v) : openPaywall(context),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: Row(children: [
              const Text('Dark web pages'),
              if (!isPro) ...[const SizedBox(width: 8), const _Pro()],
            ]),
            subtitle: const Text('Show websites with a dark background'),
            value: isPro && app.webDarkMode,
            onChanged: (v) => isPro ? app.setWebDarkMode(v) : openPaywall(context),
          ),
          if (isPro && app.adBlock)
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Ads & trackers blocked'),
              trailing: Text('${app.blockedTotal}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          SwitchListTile(
            secondary: const Icon(Icons.history),
            title: const Text('Save browsing history'),
            value: app.saveHistory,
            onChanged: app.setSaveHistory,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.manage_search),
            title: const Text('Search suggestions'),
            subtitle: Text('Show suggestions from ${app.searchEngine.label} as you type'),
            value: app.searchSuggestions,
            onChanged: app.setSearchSuggestions,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.tab_outlined),
            title: const Text('Reopen tabs on launch'),
            subtitle: const Text('Private tabs are never reopened'),
            value: app.restoreTabs,
            onChanged: app.setRestoreTabs,
          ),
          if (Platform.isAndroid)
            SwitchListTile(
              secondary: const Icon(Icons.swipe_outlined),
              title: const Text('Swipe to go back'),
              subtitle: const Text('Swipe from the screen edge to go back or forward'),
              value: app.swipeNav,
              onChanged: app.setSwipeNav,
            ),
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('Site settings'),
            subtitle: Text(app.siteSettings.isEmpty
                ? 'Per-website ad blocking, desktop mode and text size'
                : '${app.siteSettings.length} websites customized'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SiteSettingsListScreen())),
          ),

          const _Header('Privacy'),
          ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: const Text('Privacy report'),
            subtitle: const Text('Trackers blocked, data saved and more'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const PrivacyReportScreen())),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.auto_delete_outlined),
            title: const Text('Clear data on exit'),
            subtitle: const Text(
                'Erase history, cookies, cache and open tabs every time you close the app'),
            value: app.clearOnExit,
            onChanged: app.setClearOnExit,
          ),

          const _Header('Data'),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Import bookmarks'),
            subtitle: const Text('From an HTML file exported by Safari, Chrome or Firefox'),
            onTap: () => importBookmarksFromFile(context),
          ),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('Export bookmarks'),
            subtitle: const Text('Save as an HTML file that any browser can import'),
            onTap: () => exportBookmarks(context),
          ),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Clear cache & cookies'),
            onTap: () => _confirm(
              context,
              'Clear cache & cookies?',
              'You will be signed out of websites.',
              () async {
                await clearWebsiteData();
                if (context.mounted) _toast(context, 'Cache and cookies cleared');
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Clear history'),
            onTap: () => _confirm(context, 'Clear all history?', null, () async {
              await app.clearHistory();
              if (context.mounted) _toast(context, 'History cleared');
            }),
          ),

          const _Header('About'),
          ListTile(
            leading: const Icon(Icons.manage_accounts_outlined),
            title: const Text('Manage subscription'),
            subtitle: const Text('Change plan or cancel'),
            onTap: () => launchUrl(
              Uri.parse(Platform.isAndroid
                  ? 'https://play.google.com/store/account/subscriptions'
                  : 'https://apps.apple.com/account/subscriptions'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Restore purchases'),
            onTap: () async {
              final msg = await premium.restore();
              if (context.mounted) _toast(context, msg);
            },
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy Policy'),
            onTap: () => launchUrl(Uri.parse(AppConfig.privacyPolicyUrl)),
          ),
          ListTile(
            leading: const Icon(Icons.manage_accounts_outlined),
            title: const Text('Your Privacy Choices'),
            onTap: () => launchUrl(Uri.parse(AppConfig.privacyChoicesUrl)),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Terms of Use'),
            onTap: () => launchUrl(Uri.parse(AppConfig.termsUrl)),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Version'),
            trailing: Text(AppConfig.appVersion),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _premiumCard(BuildContext context, PremiumService p) {
    final exp = p.expiresAt;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: p.isPremium ? null : () => openPaywall(context),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: AppColors.shieldGradient,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.workspace_premium, color: AppColors.gold, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.isPremium ? 'PRO active' : 'Upgrade to PRO',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      p.isPremium
                          ? (exp == null
                              ? 'Subscription active'
                              : 'Renews or expires on ${exp.toLocal().toString().split(' ').first}')
                          : 'Ad blocker, downloads, read aloud, reading list, private tab lock',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              if (!p.isPremium) const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _setPattern(BuildContext context) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SetPatternScreen()),
    );
  }

  Future<void> _disableLock(BuildContext context) async {
    if (await _verifyCurrent(context) && context.mounted) {
      await context.read<LockService>().disable();
    }
  }

  /// Yêu cầu vẽ mẫu hiện tại trước khi tắt hoặc đổi khóa.
  Future<bool> _verifyCurrent(BuildContext context) async {
    final lock = context.read<LockService>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.deepBlue,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Draw your current pattern',
                  style: TextStyle(color: Colors.white, fontSize: 16)),
              const SizedBox(height: 16),
              SizedBox(
                width: 240,
                child: PatternLock(onCompleted: (p) => Navigator.pop(ctx, lock.verify(p))),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == false && context.mounted) _toast(context, 'Wrong pattern');
    return ok == true;
  }

  Future<void> _editHomepage(BuildContext context, AppState app) async {
    final c = TextEditingController(text: app.homepage);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Homepage'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(hintText: 'https:// (empty = Start page)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, AppState.startPage),
            child: const Text('Use Start page'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (v == null) return;
    if (v.isEmpty) return app.setHomepage(AppState.startPage);
    await app.setHomepage(v.contains('://') ? v : 'https://$v');
  }

  Future<void> _confirm(
      BuildContext context, String title, String? body, Future<void> Function() action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true) await action();
  }

  void _toast(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(text.toUpperCase(),
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class _Pro extends StatelessWidget {
  const _Pro();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4)),
        child: const Text('PRO',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
      );
}
