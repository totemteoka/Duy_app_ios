import 'package:material_ui/material_ui.dart';

/// Màu xanh ngọc của thanh công cụ bản cũ (1.0).
class AppColors {
  static const barTop = Color(0xFF5ED3F0);
  static const barBottom = Color(0xFF22A9D8);
  static const accent = Color(0xFF1E9BD7);
  static const deepBlue = Color(0xFF0B2A6B);
  static const gold = Color(0xFFF2C94C);

  static const barGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [barTop, barBottom],
  );

  /// Nền xanh đậm giống icon khiên, dùng cho màn khóa và Premium.
  static const shieldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A1A4A), Color(0xFF123C8C), Color(0xFF1E6FD0)],
  );
}

/// Màu chủ đạo người dùng chọn được (màu đầu là màu gốc của app, miễn phí).
const accentColors = <Color>[
  AppColors.accent,
  Color(0xFF2E9E5B),
  Color(0xFF6A4BD8),
  Color(0xFFE0603F),
  Color(0xFFD6457F),
  Color(0xFF37474F),
];
const accentNames = ['Ocean', 'Forest', 'Violet', 'Sunset', 'Rose', 'Graphite'];

/// Nền thanh công cụ theo màu chủ đạo.
LinearGradient barGradientFor(int accent) {
  if (accent <= 0 || accent >= accentColors.length) return AppColors.barGradient;
  final c = accentColors[accent];
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.lerp(c, Colors.white, 0.28)!, c],
  );
}

Color barColorFor(int accent) =>
    accent <= 0 || accent >= accentColors.length ? AppColors.barBottom : accentColors[accent];

ThemeData buildTheme(Brightness brightness, {int accent = 0}) {
  final seed = accentColors[accent.clamp(0, accentColors.length - 1)];
  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: brightness == Brightness.dark ? scheme.surfaceContainer : barColorFor(accent),
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
  );
}
