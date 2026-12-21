import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/browser_screen.dart';
import 'screens/lock_screen.dart';
import 'services/app_state.dart';
import 'services/download_service.dart';
import 'services/lock_service.dart';
import 'services/premium_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final appState = AppState();
  final lock = LockService();
  final premium = PremiumService();
  await Future.wait([appState.load(), lock.load()]);
  if (appState.clearOnExit) {
    // "Clear data on exit": xóa dữ liệu của lần dùng trước ngay khi mở app.
    await appState.clearSessionData();
    await clearWebsiteData();
  }
  premium.init(); // không chờ: mạng chậm không làm treo màn hình mở app

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: appState),
      ChangeNotifierProvider.value(value: lock),
      ChangeNotifierProvider.value(value: premium),
      ChangeNotifierProvider(create: (_) => DownloadService()),
    ],
    child: const SafeBrowserApp(),
  ));
}

class SafeBrowserApp extends StatelessWidget {
  const SafeBrowserApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isPro = context.watch<PremiumService>().isPremium;
    final accent = isPro ? app.accentIndex : 0;
    return MaterialApp(
      title: 'Safe Browser',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, accent: accent),
      darkTheme: buildTheme(Brightness.dark, accent: accent),
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][app.themeMode.clamp(0, 2)],
      home: const LockGate(child: BrowserScreen()),
    );
  }
}

/// Phủ màn khóa lên trình duyệt và khóa lại mỗi khi app ra nền.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  /// Che nội dung khi app hiện trong trình chuyển app của hệ thống.
  bool _obscured = false;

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
    final lock = context.read<LockService>();
    switch (state) {
      case AppLifecycleState.inactive:
        if (lock.enabled) setState(() => _obscured = true);
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        lock.lockNow();
      case AppLifecycleState.resumed:
        setState(() => _obscured = false);
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = context.select<LockService, bool>((l) => l.locked);
    return Stack(
      children: [
        widget.child,
        if (locked) const Positioned.fill(child: LockScreen()),
        if (_obscured && !locked)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.shieldGradient),
              child: Center(
                child: Icon(Icons.shield, size: 96, color: Colors.white70),
              ),
            ),
          ),
      ],
    );
  }
}
