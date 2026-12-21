import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/engagement_service.dart';
import 'discover_tab.dart';
import 'match_tab.dart';
import 'settings_screen.dart';
import 'tarot_tab.dart';
import 'today_tab.dart';
import '../widgets/adaptive.dart';

/// Khung chính với 4 tab dưới cùng.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialIndex = 0});
  final int initialIndex;

  static const today = 0, tarot = 1, discover = 2, match = 3;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late int _index = widget.initialIndex;

  static const _titles = ['Horoscope', 'Tarot', 'Discover', 'Compatibility'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Mở lại app sang ngày mới: cập nhật chuỗi ngày và nội dung theo ngày.
    if (state == AppLifecycleState.resumed) {
      context.read<EngagementService>().recordVisit();
      setState(() {});
    }
  }

  static const _dest = [
    (Icons.wb_sunny_outlined, Icons.wb_sunny, 'Today'),
    (Icons.style_outlined, Icons.style, 'Tarot'),
    (Icons.explore_outlined, Icons.explore, 'Discover'),
    (Icons.favorite_border, Icons.favorite, 'Match'),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final pages = IndexedStack(
      index: _index,
      children: [
        TodayTab(onOpenTab: (i) => setState(() => _index = i)),
        const TarotTab(),
        const DiscoverTab(),
        const MatchTab(),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      // Màn lớn: thanh điều hướng dọc bên trái; điện thoại dọc: thanh dưới.
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  groupAlignment: -0.85,
                  minWidth: 96,
                  destinations: [
                    for (final d in _dest)
                      NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pages),
              ],
            )
          : pages,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final d in _dest) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
              ],
            ),
    );
  }
}
