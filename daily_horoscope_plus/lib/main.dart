import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/content_repository.dart';
import 'services/engagement_service.dart';
import 'services/notification_service.dart';
import 'services/premium_service.dart';
import 'services/profile_service.dart';
import 'shot_mode.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

  final profile = ProfileService();
  ShotMode.prepare();
  final premium = PremiumService();
  final engagement = EngagementService();
  await Future.wait([profile.load(), engagement.load(), Content.instance.load()]);
  if (engagement.reminderOn) {
    // Đặt lại lịch nhắc (giữ đúng giờ khi đổi múi giờ / cập nhật app).
    NotificationService.instance
        .scheduleDaily(
            hour: engagement.reminderHour, minute: engagement.reminderMinute, signName: profile.sign?.name ?? '')
        .catchError((_) {});
  }
  premium.init(); // không chờ: mạng chậm không làm treo màn hình mở app

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: profile),
      ChangeNotifierProvider.value(value: premium),
      ChangeNotifierProvider.value(value: engagement),
    ],
    child: const HoroscopeApp(),
  ));
}

class HoroscopeApp extends StatelessWidget {
  const HoroscopeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final onboarded = context.select<ProfileService, bool>((p) => p.onboarded);
    return MaterialApp(
      title: 'Daily Horoscope Plus',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (context, child) => AppBackground(child: child!),
      initialRoute: '/',
      home: ShotMode.enabled ? ShotMode.home() : (onboarded ? const HomeShell() : const OnboardingScreen()),
    );
  }
}
