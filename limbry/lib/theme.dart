import 'package:material_ui/material_ui.dart';

class AppColors {
  static const ink = Color(0xFF1B2440);
  static const gold = Color(0xFFFFC72E);
  static const muted = Color(0xFF434A61);
  static const background = Color(0xFFF7EED9);
  static const paper = Color(0xFFFFFBF0);
  static const line = Color(0xFFE0D3B8);

  /// Hai màu này chỉ dùng cho động tác đúng và sai.
  static const right = Color(0xFF17804F);
  static const wrong = Color(0xFFCC2F3C);
  static const rightTint = Color(0xFFE0F2E7);
  static const wrongTint = Color(0xFFFBE4E4);

  static const teal = Color(0xFF1F7F79);
  static const tealTint = Color(0xFFDDF0EC);
  static const goldTint = Color(0xFFFFF0C2);
  static const rose = Color(0xFFB43F6A);
  static const roseTint = Color(0xFFFBE3EB);
  static const header = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2440), Color(0xFF33406B)]);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.ink,
      primary: AppColors.ink,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      secondaryContainer: AppColors.gold,
      onSecondaryContainer: AppColors.ink,
      surfaceTint: Colors.transparent);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    colorScheme: scheme,
    // Chữ thường to và đậm hơn mặc định của Material, để đọc được cả khi đang tập, máy đặt xa.
    textTheme: const TextTheme(
        bodyLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: AppColors.ink),
        bodyMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.ink),
        bodySmall: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.muted),
        labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        labelMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        labelSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        centerTitle: false,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 22)),
    navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: AppColors.paper, indicatorColor: AppColors.gold, labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink))),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(64, 52),
            shape: shape,
            textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 50),
            shape: shape,
            side: const BorderSide(color: AppColors.ink, width: 1.4),
            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
    inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: AppColors.paper, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
    chipTheme: const ChipThemeData(
        labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink), selectedColor: AppColors.gold, backgroundColor: AppColors.paper, side: BorderSide(color: AppColors.ink, width: 1.4)),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.background, modalBackgroundColor: AppColors.background),
    dialogTheme: DialogThemeData(
        backgroundColor: AppColors.paper, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.ink, width: 2))),
    timePickerTheme: const TimePickerThemeData(
        backgroundColor: AppColors.paper, dialBackgroundColor: AppColors.background, hourMinuteColor: AppColors.goldTint, hourMinuteTextColor: AppColors.ink, dayPeriodColor: AppColors.gold, dayPeriodTextColor: AppColors.ink),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Khung thẻ giấy viền mực, cùng nét với nhân vật.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.color = AppColors.paper});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(16)),
          child: Transform.translate(
            offset: const Offset(0, -3),
            child: Material(
          color: color,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.ink, width: 2)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
            ),
          ),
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
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600), child: child));
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true, child: Text(text, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)))),
          ?trailing,
        ]),
      );
}

const mutedText = TextStyle(color: AppColors.muted, fontSize: 16, height: 1.35, fontWeight: FontWeight.w500);

String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
