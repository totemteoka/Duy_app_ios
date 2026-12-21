import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/premium_service.dart';
import '../utils/url_utils.dart';
import 'paywall_screen.dart';

/// Bảng cài đặt riêng cho trang đang mở: chặn quảng cáo, bản máy tính, cỡ chữ.
/// Trả về true nếu có thay đổi (để tải lại trang).
Future<bool> showSiteSettings(BuildContext context, String url) async {
  final app = context.read<AppState>();
  final isPro = context.read<PremiumService>().isPremium;
  final s = app.siteFor(url);
  final edit = SiteSettings(adBlock: s.adBlock, desktop: s.desktop, textScale: s.textScale);
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.tune),
              title: Text(hostOf(url), style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Settings for this website'),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.block),
              title: const Text('Block ads on this site'),
              subtitle: Text(isPro
                  ? (app.adBlock ? 'Turn off if the site does not work correctly' : 'Ad blocker is off in Settings')
                  : 'Requires PRO'),
              value: isPro && edit.adBlock,
              onChanged: isPro ? (v) => setState(() => edit.adBlock = v) : null,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.desktop_windows_outlined),
              title: const Text('Always use desktop site'),
              value: edit.desktop,
              onChanged: (v) => setState(() => edit.desktop = v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.format_size),
              title: Text(edit.textScale == null
                  ? 'Custom text size'
                  : 'Text size: ${edit.textScale}%'),
              subtitle: edit.textScale == null ? Text('Using default (${app.textScale}%)') : null,
              value: edit.textScale != null,
              onChanged: (v) => setState(() => edit.textScale = v ? app.textScale : null),
            ),
            if (edit.textScale != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Slider(
                  min: 50,
                  max: 200,
                  divisions: 15,
                  value: edit.textScale!.toDouble(),
                  label: '${edit.textScale}%',
                  onChanged: (v) => setState(() => edit.textScale = v.round()),
                ),
              ),
            if (!isPro)
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx, false);
                  openPaywall(context, reason: 'Ad blocking is a PRO feature.');
                },
                child: const Text('Get PRO to block ads'),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: [
                TextButton(
                  onPressed: () {
                    edit
                      ..adBlock = true
                      ..desktop = false
                      ..textScale = null;
                    Navigator.pop(ctx, true);
                  },
                  child: const Text('Reset'),
                ),
                const Spacer(),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Done')),
              ]),
            ),
          ]),
        ),
      ),
    ),
  );
  if (changed != true) return false;
  final before = s.toJson().toString();
  await app.setSite(url, edit);
  return before != edit.toJson().toString();
}

/// Danh sách các trang đã chỉnh cài đặt riêng (mở từ Settings).
class SiteSettingsListScreen extends StatelessWidget {
  const SiteSettingsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final sites = app.siteSettings.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return WideScaffold(
      appBar: AppBar(
        title: const Text('Site settings'),
        actions: [
          if (sites.isNotEmpty)
            TextButton(
              onPressed: app.clearSites,
              child: const Text('Reset all', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: sites.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No custom site settings.\nOpen a website, tap ••• and choose "Site settings" '
                  'to change ad blocking, desktop mode or text size for that site only.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          : ListView(children: [
              for (final e in sites)
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(e.key),
                  subtitle: Text([
                    if (!e.value.adBlock) 'Ads allowed',
                    if (e.value.desktop) 'Desktop site',
                    if (e.value.textScale != null) 'Text ${e.value.textScale}%',
                  ].join(' · ')),
                  trailing: IconButton(
                    tooltip: 'Reset',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => app.setSite('https://${e.key}', SiteSettings()),
                  ),
                ),
            ]),
    );
  }
}
