import 'package:material_ui/material_ui.dart';

class AppColors {
  static const teal = Color(0xFF00897B);
  static const tealDark = Color(0xFF00594F);
  static const pink = Color(0xFFF58CA6);
  static const gold = Color(0xFFFFC93C);
  static const ink = Color(0xFF17332F);
  static const muted = Color(0xFF5B7470);
  static const background = Color(0xFFF1F8F6);
  static const header = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF00796B), Color(0xFF26A69A)]);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.teal, primary: AppColors.teal, surface: Colors.white);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background, foregroundColor: AppColors.ink, centerTitle: true),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(64, 52),
            shape: shape,
            textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 52),
            shape: shape,
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Khung thẻ trắng bo góc dùng ở mọi màn.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// Giới hạn bề ngang để trên iPad nội dung không bị kéo giãn.
class Narrow extends StatelessWidget {
  const Narrow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child));
}

String dateText(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${m[d.month - 1]} ${d.day}, ${d.year}';
}

String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

String monthsText(int m) => m < 12
    ? plural(m, 'month')
    : [plural(m ~/ 12, 'year'), if (m % 12 > 0) plural(m % 12, 'month')].join(' ');
