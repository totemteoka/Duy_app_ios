import 'package:material_ui/material_ui.dart';

import '../game/life_tab.dart';
import 'form_tab.dart';
import 'fuel_tab.dart';
import 'today_tab.dart';
import 'train_tab.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  // Nhớ tab ở ngoài State để sang ngày mới không bị đá về trang đầu.
  static int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        // Chỉ dựng tab đang mở, nên hình động ở tab khác không chạy ngầm.
        body: SafeArea(
          bottom: false,
          child: switch (_tab) {
            0 => TodayTab(onTab: (i) => setState(() => _tab = i)),
            1 => const TrainTab(),
            2 => const FormTab(),
            3 => const FuelTab(),
            _ => const LifeTab(),
          },
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF1B2440), width: 2))),
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Today'),
              NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Train'),
              NavigationDestination(icon: Icon(Icons.accessibility_new), label: 'Form'),
              NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Fuel'),
              NavigationDestination(icon: Icon(Icons.sports_esports_outlined), selectedIcon: Icon(Icons.sports_esports), label: 'Play'),
            ],
          ),
        ),
      );
}
