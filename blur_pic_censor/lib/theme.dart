import 'package:material_ui/material_ui.dart';

/// Tông đỏ mận của icon bản 1.0.
class AppColors {
  static const bg = Color(0xFF150E17);
  static const panel = Color(0xFF221726);
  static const card = Color(0xFF302136);
  static const accent = Color(0xFFFF6B8F);
  static const muted = Color(0xFFB9A8BE);

  static const brand = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [Color(0xFF5B2154), Color(0xFFC4425C)],
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.accent, brightness: Brightness.dark).copyWith(
    primary: AppColors.accent,
    onPrimary: const Color(0xFF2A0A16),
    surface: AppColors.bg,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.panel, surfaceTintColor: Colors.transparent, showDragHandle: true),
    cardTheme: const CardThemeData(color: AppColors.card, margin: EdgeInsets.zero),
    snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.card,
        contentTextStyle: TextStyle(color: Colors.white)),
    dividerColor: Colors.white12,
  );
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

class ProBadge extends StatelessWidget {
  const ProBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(4)),
        child: const Text('PRO',
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF2A0A16))),
      );
}
