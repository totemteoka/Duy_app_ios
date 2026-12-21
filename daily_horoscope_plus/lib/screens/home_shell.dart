import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/engagement_service.dart';
import 'discover_tab.dart';
import 'match_tab.dart';
import 'settings_screen.dart';
import 'tarot_tab.dart';
import 'today_tab.dart';

/// Khung chính với 4 tab dưới cùng.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  static const today = 0, tarot = 1, discover = 2, match = 3;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;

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

  @override
  Widget build(BuildContext context) {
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
      body: IndexedStack(
        index: _index,
        children: [
          TodayTab(onOpenTab: (i) => setState(() => _index = i)),
          const TarotTab(),
          const DiscoverTab(),
          const MatchTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: 'Tarot'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Match'),
        ],
      ),
    );
  }
}
