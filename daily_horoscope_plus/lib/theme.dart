import 'package:material_ui/material_ui.dart';

import 'data/signs.dart';

/// Màu theo bản cũ: nền nâu - đen, chữ vàng kem, điểm nhấn đỏ rượu vang (icon).
class AppColors {
  static const bgTop = Color(0xFF2B241F);
  static const bgBottom = Color(0xFF121010);
  static const card = Color(0xFF3A3029);
  static const cardLight = Color(0xFF4A3E35);
  static const paper = Color(0xFF7C6D5C);
  static const gold = Color(0xFFF3D19C);
  static const goldDeep = Color(0xFFD9A85B);
  static const wine = Color(0xFF7A1E3A);
  static const text = Color(0xFFF5EDE3);
  static const muted = Color(0xFFBFB2A3);

  static const background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bgTop, bgBottom],
  );

  static const premium = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1A1214), Color(0xFF4A1426), Color(0xFF7A1E3A)],
  );

  static List<Color> element(ZElement e) => switch (e) {
        ZElement.fire => const [Color(0xFFE0583A), Color(0xFF8E1F1A)],
        ZElement.earth => const [Color(0xFFA88A5E), Color(0xFF4F3B22)],
        ZElement.air => const [Color(0xFF7EA6C9), Color(0xFF2F4A6B)],
        ZElement.water => const [Color(0xFF4FB3B0), Color(0xFF1C4F5E)],
      };
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.goldDeep,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.gold,
    onPrimary: Colors.black,
    surface: AppColors.bgBottom,
    secondary: AppColors.goldDeep,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.gold,
      centerTitle: true,
      elevation: 0,
      titleTextStyle: TextStyle(
          color: AppColors.gold, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 0.5),
    ),
    cardTheme: const CardThemeData(color: AppColors.card, margin: EdgeInsets.zero),
    dividerColor: Colors.white12,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF1A1614),
      indicatorColor: AppColors.wine,
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, color: AppColors.muted)),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.gold,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.goldDeep,
      tabAlignment: TabAlignment.start,
      dividerColor: Colors.white12,
    ),
  );
}

/// Nền chung cho mọi màn hình.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.background),
        child: child,
      );
}
