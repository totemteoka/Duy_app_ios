import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class Pill extends StatelessWidget {
  const Pill(this.icon, this.label, {super.key, this.color});
  final IconData icon;
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(24)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 13)),
        ]),
      );
}

/// Ô chọn có hình: phong cách hoặc bộ lọc.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({super.key, required this.label, required this.selected, required this.onTap, required this.child,
      this.locked = false, this.onLongPress});
  final String label;
  final bool selected, locked;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: SizedBox(
              width: 76,
              child: Column(children: [
                Container(
                  width: 76,
                  height: 82,
                  clipBehavior: Clip.antiAlias,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: selected ? AppColors.accent : Colors.transparent, width: 2.5),
                  ),
                  decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                  child: Stack(fit: StackFit.expand, children: [
                    child,
                    if (locked) const Positioned(right: 5, top: 5, child: ProBadge()),
                  ]),
                ),
                const SizedBox(height: 5),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.muted)),
              ]),
            ),
          ),
        ),
      );
}

/// Ô công cụ có vòng cho biết đang kéo tới đâu.
class DialTile extends StatelessWidget {
  const DialTile({super.key, required this.label, required this.value, required this.selected, required this.locked, required this.onTap});
  final String label;
  final double value;
  final bool selected, locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 74),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: CircularProgressIndicator(
                      value: value.abs(), strokeWidth: 3, backgroundColor: selected ? Colors.white30 : AppColors.card),
                ),
                Text('${(value * 100).round()}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600,
                        color: selected ? AppColors.accent : value == 0 ? AppColors.muted : Colors.white)),
                if (locked) const Positioned(right: -14, top: -3, child: ProBadge()),
              ]),
              const SizedBox(height: 6),
              Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.muted)),
            ]),
          ),
        ),
      );
}
