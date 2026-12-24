import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/edit_state.dart';
import '../screens/paywall_screen.dart';
import '../services/premium_service.dart';
import '../theme.dart';

const effectIcons = {
  EffectKind.blur: Icons.blur_on,
  EffectKind.pixel: Icons.grid_on,
  EffectKind.solid: Icons.square_rounded,
  EffectKind.crystal: Icons.diamond_outlined,
  EffectKind.hex: Icons.hexagon_outlined,
  EffectKind.dots: Icons.apps,
  EffectKind.motion: Icons.air,
  EffectKind.glass: Icons.view_column_outlined,
  EffectKind.noise: Icons.grain,
};

const swatches = [
  Color(0xFF000000), Color(0xFFFFFFFF), Color(0xFFE53950), Color(0xFFFF9F1C),
  Color(0xFFFFD93D), Color(0xFF2EC27E), Color(0xFF3584E4), Color(0xFF9141AC),
];

/// Chọn kiểu che, độ mạnh hoặc màu. Dùng ở màn sửa ảnh và màn làm nhiều ảnh.
class EffectPanel extends StatelessWidget {
  const EffectPanel({super.key, required this.value, required this.onChanged, this.onChangeEnd});
  final EffectSpec value;
  final void Function(EffectSpec v, bool live) onChanged;
  final VoidCallback? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ScrollRow([
        for (final k in EffectKind.values)
          PickTile(
            icon: effectIcons[k]!,
            label: k.label,
            selected: value.kind == k,
            locked: k.isPro && !pro,
            onTap: () => k.isPro && !pro
                ? openPaywall(context, reason: '${k.label} is a PRO effect.')
                : onChanged(value.copyWith(kind: k), false),
          ),
      ]),
      const SizedBox(height: 4),
      if (value.kind == EffectKind.solid)
        ColorRow(value: value.color, onChanged: (c) => onChanged(value.copyWith(color: c), false))
      else
        LabeledSlider(
          label: 'Strength',
          value: value.level.toDouble(),
          min: EffectSpec.minLevel.toDouble(),
          max: EffectSpec.maxLevel.toDouble(),
          divisions: EffectSpec.maxLevel - EffectSpec.minLevel,
          onChanged: (v) => onChanged(value.copyWith(level: v.round()), true),
          onChangeEnd: onChangeEnd,
        ),
    ]);
  }
}

class ScrollRow extends StatelessWidget {
  const ScrollRow(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: children),
      );
}

class PickTile extends StatelessWidget {
  const PickTile(
      {super.key, required this.icon, required this.label, required this.onTap, this.selected = false, this.locked = false});
  final IconData icon;
  final String label;
  final bool selected, locked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: 72),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? AppColors.accent.withValues(alpha: 0.18) : AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: selected ? AppColors.accent : Colors.transparent, width: 1.5),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 22, color: selected ? AppColors.accent : Colors.white),
                const SizedBox(height: 4),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.muted)),
                  if (locked) ...[const SizedBox(width: 4), const ProBadge()],
                ]),
              ]),
            ),
          ),
        ),
      );
}

class ColorRow extends StatelessWidget {
  const ColorRow({super.key, required this.value, required this.onChanged});
  final Color value;
  final ValueChanged<Color> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: ScrollRow([
          for (final c in swatches)
            GestureDetector(
              onTap: () => onChanged(c),
              child: Container(
                width: 32,
                height: 32,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: c == value ? AppColors.accent : Colors.white30, width: c == value ? 3 : 1),
                ),
              ),
            ),
        ]),
      );
}

class LabeledSlider extends StatelessWidget {
  const LabeledSlider(
      {super.key, required this.label, required this.value, required this.onChanged,
      this.min = 0, this.max = 1, this.divisions, this.onChangeEnd});
  final String label;
  final double value, min, max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final VoidCallback? onChangeEnd;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: Row(children: [
          const SizedBox(width: 18),
          SizedBox(width: 92, child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted))),
          Expanded(
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
              onChangeEnd: (_) => onChangeEnd?.call(),
            ),
          ),
        ]),
      );
}
