import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'game/life.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'services/app_store.dart';
import 'services/beeper.dart';
import 'services/notification_service.dart';
import 'services/premium_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(schedule: NotificationService.instance.apply), life = LifeStore();
  await Future.wait([store.load(), life.load()]);
  final premium = PremiumService();
  premium.init(); // không chờ: mạng chậm không làm treo màn hình mở app
  runApp(LimbryApp(store: store, life: life, premium: premium));
}

class LimbryApp extends StatefulWidget {
  const LimbryApp({super.key, required this.store, required this.life, required this.premium, this.home});
  final AppStore store;
  final LifeStore life;
  final PremiumService premium;
  final Widget? home;

  @override
  State<LimbryApp> createState() => _LimbryAppState();
}

class _LimbryAppState extends State<LimbryApp> {
  late final AppLifecycleListener _life;
  final _beeper = Beeper();
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _newDay);
    _newDay();
  }

  /// Qua ngày mới thì các ô của hôm nay phải về trống, kể cả khi app vẫn đang mở.
  void _newDay() {
    if (mounted) setState(() {});
    _midnight?.cancel();
    final now = DateTime.now();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now) + const Duration(seconds: 1), _newDay);
  }

  @override
  void dispose() {
    _life.dispose();
    _midnight?.cancel();
    _beeper.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: widget.store),
          ChangeNotifierProvider.value(value: widget.life),
          ChangeNotifierProvider.value(value: widget.premium),
          Provider.value(value: _beeper),
        ],
        child: MaterialApp(
          title: 'Limbry',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: widget.home ??
              // Khóa theo ngày để dựng lại khi sang ngày mới.
              Selector<AppStore, bool>(
                  selector: (_, s) => s.onboarded,
                  builder: (_, on, _) => on ? Shell(key: ValueKey(dayKey(widget.store.now))) : const OnboardingScreen()),
        ),
      );
}
