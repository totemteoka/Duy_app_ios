import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Màu lấy từ chính chiếc máy quay (tool/art/draw.py).
class Tint {
  static const line = Color(0xFF2B1D26), paper = Color(0xFFFFF4D6), shade = Color(0xFFE5D3B0);
  static const teal = Color(0xFF1C6B67), sun = Color(0xFFFFC13D), orange = Color(0xFFF28A35), red = Color(0xFFE63A2E);
}

ThemeData buildTheme() => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Tint.teal, surface: Tint.paper),
      scaffoldBackgroundColor: Tint.paper,
    );

/// Nhãn giấy viền mực, dùng cho mọi nút nằm ngoài máy quay.
class PaperTag extends StatelessWidget {
  const PaperTag({super.key, required this.child, this.onTap, this.color = Tint.paper, this.tilt = 0, this.label});
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double tilt;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Transform.rotate(
              angle: tilt,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                    color: color,
                    border: Border.all(color: Tint.line, width: 2.5),
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: const [BoxShadow(color: Tint.line, offset: Offset(2.5, 3))]),
                child: DefaultTextStyle.merge(
                    style: const TextStyle(color: Tint.line, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: 15),
                    child: IconTheme.merge(
                        data: const IconThemeData(color: Tint.line, size: 20), child: Center(widthFactor: 1, heightFactor: 1, child: child))),
              ),
            ),
          ),
        ),
      );
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, width: min(380, MediaQuery.sizeOf(context).width - 32), backgroundColor: Tint.line,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: const BorderSide(color: Tint.sun, width: 2))));
