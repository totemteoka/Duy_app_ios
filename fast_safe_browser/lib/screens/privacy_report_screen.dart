import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';

import '../services/app_state.dart';
import '../services/lock_service.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import 'paywall_screen.dart';

/// Báo cáo bảo mật: số quảng cáo / trình theo dõi bị chặn theo ngày, dữ liệu và
/// thời gian tiết kiệm được, tên miền theo dõi bị chặn nhiều nhất.
/// Mọi số liệu được tính và lưu trên máy.
class PrivacyReportScreen extends StatelessWidget {
  const PrivacyReportScreen({super.key});

  // Ước tính trung bình cho mỗi quảng cáo bị chặn.
  static const _kbPerAd = 45;
  static const _msPerAd = 120;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isPro = context.watch<PremiumService>().isPremium;
    final lock = context.watch<LockService>();
    final scheme = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
    final blocked = [for (final d in days) app.blockedOn(d)];
    final pages = [for (final d in days) app.pagesOn(d)];
    final week = blocked.fold<int>(0, (a, b) => a + b);
    final weekPages = pages.fold<int>(0, (a, b) => a + b);
    final recent = app.history.where((h) => today.difference(h.visitedAt).inDays < 7).toList();
    final https = recent.isEmpty
        ? 0
        : (recent.where((h) => h.url.startsWith('https://')).length * 100 / recent.length).round();
    final top = app.blockedHosts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return WideScaffold(
      appBar: AppBar(title: const Text('Privacy report')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.shieldGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Last 7 days',
                  style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Row(children: [
                _Big(value: '$week', label: 'Ads & trackers\nblocked'),
                _Big(value: formatKb(week * _kbPerAd), label: 'Data\nsaved'),
                _Big(value: _time(week * _msPerAd), label: 'Time\nsaved'),
              ]),
              const SizedBox(height: 16),
              SizedBox(height: 120, child: _Bars(days: days, values: blocked)),
            ]),
          ),
          if (!isPro) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.shield_outlined, color: AppColors.gold),
                title: const Text('Turn on the ad & tracker blocker'),
                subtitle: const Text('Available with Safe Browser PRO'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPaywall(context),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text('Browsing this week', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.public),
                title: const Text('Pages visited'),
                trailing: Text('$weekPages', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Secure connections (HTTPS)'),
                trailing: Text(recent.isEmpty ? '–' : '$https%',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(Icons.all_inclusive),
                title: const Text('Blocked since install'),
                trailing: Text('${app.blockedTotal}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Text('Most blocked trackers', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: top.isEmpty
                ? const ListTile(title: Text('Nothing blocked yet'))
                : Column(children: [
                    for (final e in top.take(6))
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.visibility_off_outlined),
                        title: Text(e.key),
                        trailing: Text('${e.value}'),
                      ),
                  ]),
          ),
          const SizedBox(height: 20),
          Text('Protection', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            child: Column(children: [
              _status('Ad & tracker blocker', isPro && app.adBlock),
              _status('Pattern lock', lock.enabled),
              _status('Private tab lock', isPro && app.lockPrivateTabs),
              _status('Clear data on exit', app.clearOnExit),
              _status('History saving off', !app.saveHistory),
            ]),
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset statistics'),
              onPressed: () => app.resetStats(),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'All statistics are calculated and stored on this device only. '
              'Data and time saved are estimates.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _status(String label, bool on) => ListTile(
        dense: true,
        leading: Icon(on ? Icons.check_circle : Icons.radio_button_unchecked,
            color: on ? Colors.green : Colors.grey),
        title: Text(label),
        trailing: Text(on ? 'On' : 'Off'),
      );

  static String formatKb(int kb) {
    if (kb < 1024) return '$kb KB';
    if (kb < 1024 * 1024) return '${(kb / 1024).toStringAsFixed(1)} MB';
    return '${(kb / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  static String _time(int ms) {
    final s = ms ~/ 1000;
    if (s < 60) return '${s}s';
    if (s < 3600) return '${s ~/ 60}m';
    return '${s ~/ 3600}h ${(s % 3600) ~/ 60}m';
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.2)),
        ]),
      );
}

/// Biểu đồ cột đơn giản cho 7 ngày.
class _Bars extends StatelessWidget {
  const _Bars({required this.days, required this.values});
  final List<DateTime> days;
  final List<int> values;

  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<int>(1, (a, b) => b > a ? b : a);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < days.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(values[i] == 0 ? '' : '${values[i]}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
                const SizedBox(height: 2),
                Flexible(
                  child: FractionallySizedBox(
                    heightFactor: values[i] == 0 ? 0.03 : values[i] / maxV,
                    child: Container(
                      decoration: BoxDecoration(
                        color: i == days.length - 1 ? AppColors.gold : Colors.white54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(_names[days[i].weekday - 1],
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ]),
            ),
          ),
      ],
    );
  }
}
