import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/signs.dart';
import 'screens/chinese_zodiac_screen.dart';
import 'screens/compatibility_screen.dart';
import 'screens/home_shell.dart';
import 'screens/lucky_days_screen.dart';
import 'screens/moon_screen.dart';
import 'screens/paywall_screen.dart';
import 'screens/sign_screen.dart';
import 'screens/tarot_tab.dart';
import 'services/horoscope_engine.dart';
import 'services/premium_service.dart';

/// Chế độ chụp ảnh App Store, chỉ có trong bản debug build với --dart-define=SHOT=true.
/// Mở thẳng một màn hình: adb shell am start ... --es route /moon
class ShotMode {
  static const enabled = bool.fromEnvironment('SHOT') && !kReleaseMode;

  static String get route => PlatformDispatcher.instance.defaultRouteName;

  static void prepare() {
    // Màn paywall cần trạng thái chưa mua để hiện nút đăng ký.
    if (!enabled) return;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky); // ẩn thanh trạng thái Android
    if (route.startsWith('/paywall')) PremiumService.fakeOverride = false;
  }

  static ZodiacSign _sign(String name) => zodiacSigns.firstWhere((z) => z.name == name);

  static Widget home() {
    final r = route;
    if (r.startsWith('/paywall')) {
      final plan = r.split('/').length > 2 ? r.split('/')[2] : null;
      return PaywallScreen(initialPlan: plan);
    }
    return switch (r) {
      '/tarot' => TarotReadingScreen(
          spread: tarotSpreads.firstWhere((s) => s.id == 'love'),
          preset: const ['major_06', 'cups_02', 'cups_10'],
          presetQuestion: 'Where is my relationship heading?'),
      '/tarottab' => const HomeShell(initialIndex: HomeShell.tarot),
      '/discover' => const HomeShell(initialIndex: HomeShell.discover),
      '/moon' => const MoonScreen(),
      '/chinese' => const ChineseZodiacScreen(),
      '/lucky' => const LuckyDaysScreen(),
      '/sign' => SignScreen(sign: _sign('Gemini'), initial: Period.weekly),
      '/match' => CompatibilityScreen(a: _sign('Gemini'), b: _sign('Libra')),
      _ => const HomeShell(),
    };
  }
}
