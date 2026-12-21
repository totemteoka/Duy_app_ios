import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/lock_service.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../utils/url_utils.dart';
import 'paywall_screen.dart';
import 'privacy_report_screen.dart';
import 'settings_screen.dart';

/// Màn hình mở đầu của mỗi tab: ô tìm kiếm, lối tắt, thống kê bảo vệ, trang vừa xem.
class StartPage extends StatelessWidget {
  const StartPage({
    super.key,
    required this.incognito,
    required this.onOpen,
    required this.onSearchTap,
    required this.onScanQr,
    required this.onReadingList,
    required this.onDownloads,
  });

  final bool incognito;
  final ValueChanged<String> onOpen;
  final VoidCallback onSearchTap;
  final VoidCallback onScanQr;
  final VoidCallback onReadingList;
  final VoidCallback onDownloads;

  @override
  Widget build(BuildContext context) {
    return incognito ? _private(context) : _normal(context);
  }

  // ---------------- Tab thường ----------------

  Widget _normal(BuildContext context) {
    final app = context.watch<AppState>();
    final isPro = context.watch<PremiumService>().isPremium;
    final lockOn = context.watch<LockService>().enabled;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // 5 trang vừa xem, mỗi địa chỉ chỉ hiện một lần.
    final seen = <String>{};
    final recent = app.history.where((h) => seen.add(h.url)).take(5).toList();

    return Container(
      color: dark ? scheme.surface : const Color(0xFFF3F7FB),
      child: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _logo(context),
                      const SizedBox(height: 20),
                      _searchPill(context, app.searchEngine),
                      const SizedBox(height: 16),
                      _tools(context, app, isPro),
                      const SizedBox(height: 24),
                      _sectionTitle(context, 'Favorites'),
                      _quickLinks(context, app, box.maxWidth),
                      const SizedBox(height: 24),
                      _sectionTitle(context, 'Privacy & protection'),
                      _stats(context, app, isPro, lockOn),
                      if (recent.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        _sectionTitle(context, 'Recently visited'),
                        Card(
                          elevation: 0,
                          color: dark ? scheme.surfaceContainerHigh : scheme.surface,
                          child: Column(children: [
                            for (final h in recent)
                              ListTile(
                                dense: true,
                                leading: _Avatar(title: h.title, url: h.url, size: 32),
                                title: Text(h.title.isEmpty ? h.url : h.title,
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(hostOf(h.url),
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                onTap: () => onOpen(h.url),
                              ),
                          ]),
                        ),
                      ],
                      if (!isPro) ...[
                        const SizedBox(height: 24),
                        _proBanner(context),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logo(BuildContext context) => Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset('assets/images/app_icon.png', width: 72, height: 72),
          ),
          const SizedBox(height: 10),
          Text('Safe Browser',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _titleColor(context))),
          Text('Fast, private and protected',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      );

  static Color _titleColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Theme.of(context).colorScheme.onSurface
          : AppColors.deepBlue;

  static Color _cardColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Theme.of(context).colorScheme.surfaceContainerHigh
          : Colors.white;

  Widget _searchPill(BuildContext context, SearchEngine engine) => Material(
        color: _cardColor(context),
        elevation: 2,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onSearchTap,
          child: Padding(
            padding: const EdgeInsets.only(left: 18, right: 6),
            child: Row(children: [
              Icon(Icons.search, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Search ${engine.label} or type a URL',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16)),
              ),
              IconButton(
                tooltip: 'Scan QR code',
                icon: Icon(Icons.qr_code_scanner, color: Theme.of(context).colorScheme.primary),
                onPressed: onScanQr,
              ),
            ]),
          ),
        ),
      );

  Widget _sectionTitle(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 10),
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.w600, fontSize: 15, color: _titleColor(context))),
      );

  /// Hàng lối tắt tới các công cụ của app.
  Widget _tools(BuildContext context, AppState app, bool isPro) {
    Widget chip(IconData icon, String label, VoidCallback onTap, {bool pro = false}) =>
        ActionChip(
          avatar: Icon(icon, size: 18),
          label: Text(pro ? '$label · PRO' : label),
          onPressed: onTap,
        );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(Icons.qr_code_scanner, 'Scan QR', onScanQr),
        chip(Icons.auto_stories_outlined,
            app.readingList.isEmpty ? 'Reading list' : 'Reading list (${app.readingList.length})',
            onReadingList,
            pro: !isPro),
        chip(Icons.download_outlined, 'Downloads', onDownloads, pro: !isPro),
        chip(Icons.insights_outlined, 'Privacy report', () {
          Navigator.push(
              context, MaterialPageRoute(builder: (_) => const PrivacyReportScreen()));
        }),
      ],
    );
  }

  Widget _quickLinks(BuildContext context, AppState app, double width) {
    final perRow = width > 600 ? 8 : 4;
    final tiles = <Widget>[
      for (final b in app.quickLinks)
        _QuickTile(
          title: b.title,
          url: b.url,
          onTap: () => onOpen(b.url),
          onLongPress: () => _quickLinkMenu(context, app, b),
        ),
      _QuickTile(
        title: 'Add',
        url: '',
        icon: Icons.add,
        onTap: () => _addQuickLink(context, app),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth / perRow).floorToDouble();
        return Wrap(
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }

  void _quickLinkMenu(BuildContext context, AppState app, Bookmark b) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(b.title), subtitle: Text(b.url)),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Remove from Favorites'),
            onTap: () {
              app.removeQuickLink(b);
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _addQuickLink(BuildContext context, AppState app) async {
    final title = TextEditingController();
    final url = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add to Favorites'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Name')),
          TextField(
            controller: url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Address', hintText: 'example.com'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    final u = url.text.trim();
    if (ok != true || u.isEmpty) return;
    final full = u.contains('://') ? u : 'https://$u';
    await app.addQuickLink(title.text.trim().isEmpty ? hostOf(full) : title.text.trim(), full);
  }

  Widget _stats(BuildContext context, AppState app, bool isPro, bool lockOn) {
    void settings() =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
    void report() =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyReportScreen()));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: AppColors.shieldGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [
        Expanded(
          child: _Stat(
            icon: Icons.shield,
            value: isPro ? (app.adBlock ? _short(app.blockedTotal) : 'Off') : 'PRO',
            label: 'Ads & trackers\nblocked',
            onTap: isPro ? report : () => openPaywall(context),
          ),
        ),
        Expanded(
          child: _Stat(
            icon: lockOn ? Icons.lock : Icons.lock_open,
            value: lockOn ? 'On' : 'Off',
            label: 'Pattern\nlock',
            onTap: settings,
          ),
        ),
        Expanded(
          child: _Stat(
            icon: Icons.public,
            value: '${app.pagesToday}',
            label: 'Pages\ntoday',
            onTap: report,
          ),
        ),
      ]),
    );
  }

  static String _short(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  Widget _proBanner(BuildContext context) => Material(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => openPaywall(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const Icon(Icons.workspace_premium, color: AppColors.gold, size: 36),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Get Safe Browser PRO',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text('Block ads, private tabs, downloads, read aloud and more'),
                ]),
              ),
              FilledButton(onPressed: () => openPaywall(context), child: const Text('Try')),
            ]),
          ),
        ),
      );

  // ---------------- Tab riêng tư ----------------

  Widget _private(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2B2E45), Color(0xFF15172A)],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(children: [
                const SizedBox(height: 24),
                const Icon(Icons.privacy_tip, size: 72, color: Color(0xFFB9A7FF)),
                const SizedBox(height: 16),
                const Text('Private tab',
                    style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text(
                  'Pages you open in this tab are not saved to your history. '
                  'Close private tabs when you are done.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.4),
                ),
                const SizedBox(height: 28),
                Material(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(28),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: onSearchTap,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                      child: Row(children: [
                        Icon(Icons.search, color: Colors.white70),
                        SizedBox(width: 12),
                        Text('Search privately', style: TextStyle(color: Colors.white60, fontSize: 16)),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label, this.onTap});
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            Icon(icon, color: AppColors.gold, size: 26),
            const SizedBox(height: 6),
            Text(value,
                style: const TextStyle(
                    color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.2)),
          ]),
        ),
      );
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.title,
    required this.url,
    required this.onTap,
    this.onLongPress,
    this.icon,
  });

  final String title;
  final String url;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(children: [
            icon == null
                ? _Avatar(title: title, url: url, size: 52)
                : Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: StartPage._cardColor(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Icon(icon, color: Theme.of(context).colorScheme.primary),
                  ),
            const SizedBox(height: 6),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5)),
          ]),
        ),
      );
}

/// Ô chữ cái đầu tên trang, màu cố định theo tên miền (không tải favicon để giữ riêng tư).
class _Avatar extends StatelessWidget {
  const _Avatar({required this.title, required this.url, required this.size});
  final String title;
  final String url;
  final double size;

  static const _colors = [
    Color(0xFF4285F4), Color(0xFFEA4335), Color(0xFF1AB7EA), Color(0xFF34A853),
    Color(0xFF1877F2), Color(0xFFFF9900), Color(0xFFFF4500), Color(0xFF7E57C2),
    Color(0xFF00897B), Color(0xFFD81B60),
  ];

  @override
  Widget build(BuildContext context) {
    final host = hostOf(url).replaceFirst(RegExp(r'^(www|m)\.'), '');
    final name = title.trim().isNotEmpty ? title.trim() : host;
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final color = _colors[host.codeUnits.fold<int>(0, (a, b) => a + b) % _colors.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.27)),
      child: Text(letter,
          style: TextStyle(color: Colors.white, fontSize: size * 0.45, fontWeight: FontWeight.bold)),
    );
  }
}
