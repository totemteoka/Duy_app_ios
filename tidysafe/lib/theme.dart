import 'package:material_ui/material_ui.dart';

class AppColors {
  static const blue = Color(0xFF2563EB);
  static const navy = Color(0xFF14286B);
  static const mint = Color(0xFF2DD4BF);
  static const gold = Color(0xFFFFC93C);
  static const ink = Color(0xFF14213D);
  static const muted = Color(0xFF5B6785);
  static const danger = Color(0xFFC62828);
  static const background = Color(0xFFF2F5FC);
  static const header =
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, Color(0xFF1D5FC4)]);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.blue, primary: AppColors.blue, surface: Colors.white);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme:
        const AppBarTheme(backgroundColor: AppColors.background, foregroundColor: AppColors.ink, centerTitle: true),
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
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Khung thẻ trắng bo góc dùng ở mọi màn.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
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
  const Narrow({super.key, required this.child, this.width = 600});
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width), child: child));
}

/// Chỗ đặt nút chính dưới đáy màn. Chỉ cao vừa bằng nút, trên iPad không kéo giãn.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560), child: SizedBox(width: double.infinity, child: child)),
        ),
      );
}

/// Nút xóa nằm dưới đáy màn.
class DangerBar extends StatelessWidget {
  const DangerBar({super.key, required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => BottomBar(
        child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_outline),
            label: Text(label),
            onPressed: onPressed),
      );
}

/// Một dòng trong danh sách công cụ: biểu tượng màu, tên, mô tả.
class ToolRow extends StatelessWidget {
  const ToolRow(
      {super.key, required this.icon, required this.color, required this.title, required this.subtitle, this.trailing, this.onTap});
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: color)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppColors.muted)),
          trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right, color: AppColors.muted)),
          onTap: onTap,
        ),
      );
}

/// Màn trống: chưa có gì, chưa cho quyền, hoặc lỗi.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.icon, required this.title, required this.text, this.action, this.onAction});
  final IconData icon;
  final String title, text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 60, color: AppColors.blue),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.45, fontSize: 15)),
              if (action != null) ...[
                const SizedBox(height: 22),
                FilledButton(onPressed: onAction, child: Text(action!)),
              ],
            ]),
          ),
        ),
      );
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirm(BuildContext context, String title, String text, String yes, {bool danger = true}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(yes, style: TextStyle(color: danger ? AppColors.danger : null, fontWeight: FontWeight.w700))),
        ],
      ),
    ) ??
    false;

String dateText(DateTime d) => '${monthNames[d.month - 1].substring(0, 3)} ${d.day}, ${d.year}';
const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
