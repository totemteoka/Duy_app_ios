import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'services/goal_store.dart';
import 'services/photo_store.dart';
import 'services/premium_service.dart';
import 'theme.dart';
import 'widgets/lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PhotoStore.init();
  final store = GoalStore();
  await store.load();
  final premium = PremiumService();
  premium.init(); // không chờ: mạng chậm không làm treo màn hình mở app
  runApp(PiggyApp(store: store, premium: premium));
}

class PiggyApp extends StatefulWidget {
  const PiggyApp({super.key, required this.store, required this.premium});
  final GoalStore store;
  final PremiumService premium;

  @override
  State<PiggyApp> createState() => _PiggyAppState();
}

class _PiggyAppState extends State<PiggyApp> {
  late final AppLifecycleListener _life;
  Timer? _midnight;
  int _day = 0;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () {
      widget.store.refreshReminders();
      _newDay();
    });
    _armMidnight();
  }

  /// Qua ngày mới thì số tiền hôm nay phải tính lại, kể cả khi app vẫn đang mở.
  void _newDay() {
    widget.store.applyRecurring();
    if (mounted) setState(() => _day++);
    _armMidnight();
  }

  void _armMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now) + const Duration(seconds: 1), _newDay);
  }

  @override
  void dispose() {
    _life.dispose();
    _midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: widget.store),
          ChangeNotifierProvider.value(value: widget.store.spend),
          ChangeNotifierProvider.value(value: widget.store.world),
          ChangeNotifierProvider.value(value: widget.premium),
        ],
        child: MaterialApp(
          title: 'iPig',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (_, child) => LockGate(child: child!),
          home: AnnotatedRegion(value: SystemUiOverlayStyle.light, child: HomeScreen(day: _day)),
        ),
      );
}
