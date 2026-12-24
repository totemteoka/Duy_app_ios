import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'screens/actions.dart';
import 'screens/home_tab.dart';
import 'screens/paywall_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tools_tab.dart';
import 'screens/vault_tab.dart';
import 'screens/videos_tab.dart';
import 'services/cleaner_store.dart';
import 'services/device.dart';
import 'services/history_store.dart';
import 'services/platform.dart';
import 'services/premium_service.dart';
import 'services/reminder_service.dart';
import 'services/vault_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  final device = PhoneDevice();
  if (Platform.isAndroid) {
    Phone.android = true;
    Phone.sdk = await PhoneDevice.androidSdk();
  }
  // Lần chia sẻ trước có thể còn để lại bản chép không khóa của giấy tờ trong két.
  final tmp = (await getTemporaryDirectory()).path;
  for (final d in ['share', 'share_plus']) {
    Directory('$tmp/$d').delete(recursive: true).ignore();
  }
  final history = HistoryStore();
  await history.load();
  final vault = VaultStore(device, Directory('${dir.path}/vault'));
  await vault.load();
  if (Phone.android && kReleaseMode) {
    var secure = false;
    vault.addListener(() {
      if (secure == vault.unlocked) return;
      secure = vault.unlocked;
      PhoneDevice.secure(secure).ignore();
    });
  }
  final reminder = ReminderService();
  await reminder.load();
  final cleaner = CleanerStore(device, history, cacheFile: File('${dir.path}/looks.json'));
  final premium = PremiumService();
  premium.init(); // không chờ: mạng chậm không làm treo màn hình mở app
  runApp(TidyApp(
      device: device, history: history, vault: vault, reminder: reminder, cleaner: cleaner, premium: premium));
}

class TidyApp extends StatefulWidget {
  const TidyApp(
      {super.key,
      required this.device,
      required this.history,
      required this.vault,
      required this.reminder,
      required this.cleaner,
      required this.premium,
      this.confirmOwner});
  final Device device;
  final HistoryStore history;
  final VaultStore vault;
  final ReminderService reminder;
  final CleanerStore cleaner;
  final PremiumService premium;
  final ConfirmOwner? confirmOwner;

  @override
  State<TidyApp> createState() => _TidyAppState();
}

class _TidyAppState extends State<TidyApp> {
  final _nav = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _life;
  bool _cover = false;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      // Che két ngay khi rời app để ảnh trong danh sách app đang mở không lộ gì.
      // Android đã có chế độ cấm chụp (device.secure) lo việc này.
      onInactive: () => _set(widget.vault.unlocked && !Phone.android),
      onHide: () {
        if (widget.vault.leave()) _home();
      },
      onResume: () {
        _set(false);
        if (widget.vault.back()) _home();
        widget.cleaner.onResume().catchError((Object e) => debugPrint('Resume: $e'));
      },
    );
    widget.cleaner.init();
  }

  void _home() => _nav.currentState?.popUntil((r) => r.isFirst);

  void _set(bool on) {
    if (mounted && on != _cover) setState(() => _cover = on);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          Provider.value(value: widget.device),
          ChangeNotifierProvider.value(value: widget.history),
          ChangeNotifierProvider.value(value: widget.vault),
          ChangeNotifierProvider.value(value: widget.reminder),
          ChangeNotifierProvider.value(value: widget.cleaner),
          ChangeNotifierProvider.value(value: widget.premium),
        ],
        child: MaterialApp(
          title: 'TidySafe',
          navigatorKey: _nav,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (_, child) => Stack(children: [
            child!,
            if (_cover)
              Positioned.fill(
                child: DecoratedBox(
                    decoration: const BoxDecoration(gradient: AppColors.header),
                    child: Center(child: Image.asset('assets/images/logo.png', width: 140))),
              ),
          ]),
          home: MainScreen(confirmOwner: widget.confirmOwner),
        ),
      );
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, required this.confirmOwner});
  final ConfirmOwner? confirmOwner;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _tab = 0;
  static const _titles = ['TidySafe', 'Videos', 'Private vault', 'Tools'];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: Text(_titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 25)),
          actions: [
            if (!context.watch<PremiumService>().isPremium)
              Semantics(
                button: true,
                label: 'Get PRO',
                excludeSemantics: true,
                onTap: () => openPaywall(context),
                child: InkWell(
                    onTap: () => openPaywall(context),
                    child: const SizedBox(width: 48, height: 48, child: Center(child: ProBadge()))),
              ),
            IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => push(context, const SettingsScreen())),
          ],
        ),
        body: IndexedStack(index: _tab, children: [
          const HomeTab(),
          const VideosTab(),
          VaultTab(confirm: widget.confirmOwner ?? confirmOwner),
          const ToolsTab(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: 'Clean'),
            NavigationDestination(icon: Icon(Icons.videocam_outlined), selectedIcon: Icon(Icons.videocam), label: 'Videos'),
            NavigationDestination(icon: Icon(Icons.lock_outline), selectedIcon: Icon(Icons.lock), label: 'Vault'),
            NavigationDestination(icon: Icon(Icons.handyman_outlined), selectedIcon: Icon(Icons.handyman), label: 'Tools'),
          ],
        ),
      );
}
