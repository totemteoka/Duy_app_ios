import 'package:material_ui/material_ui.dart';

import '../models/exercises.dart';
import '../models/pose.dart';
import '../theme.dart';
import 'figure.dart';

/// Nhãn giấy nhỏ viền mực, dùng làm chú thích và câu reo.
class PaperLabel extends StatelessWidget {
  const PaperLabel(this.text, {super.key, this.color = AppColors.paper, this.ink = AppColors.ink, this.size = 14, this.tilt = 0, this.icon});
  final String text;
  final Color color, ink;
  final double size, tilt;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: tilt,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: size * .7, vertical: size * .32),
          decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(size * .4),
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: const [BoxShadow(color: AppColors.ink, offset: Offset(1.5, 2.5))]),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: size * 1.2, color: ink), SizedBox(width: size * .35)],
            Flexible(child: Text(text, style: TextStyle(color: ink, fontSize: size, fontWeight: FontWeight.w800, height: 1.15))),
          ]),
        ),
      );
}

/// Khung tranh: cảnh nền, viền mực, nội dung và nhãn đè lên trên.
class Picture extends StatelessWidget {
  const Picture({super.key, required this.child, this.ratio = 1.5, this.scene, this.border = AppColors.ink, this.labels = const [], this.room});
  final Widget child;
  final double ratio;
  final String? scene;
  final Color border;
  final List<Widget> labels;

  /// Chỗ chừa cho nhãn ở phía trên, để nhãn không che mặt nhân vật.
  final double? room;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: ratio,
        child: Container(
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: border, width: 2.4)),
          decoration: BoxDecoration(
              color: const Color(0xFFBFD8A0),
              borderRadius: BorderRadius.circular(16),
              image: scene == null
                  ? null
                  : DecorationImage(image: AssetImage('assets/images/$scene.webp'), fit: BoxFit.cover, alignment: Alignment.bottomCenter)),
          child: Stack(fit: StackFit.expand, children: [Padding(padding: EdgeInsets.only(top: room ?? (labels.isEmpty ? 0 : 38)), child: child), ...labels]),
        ),
      );
}

/// Bài cần thảm, ghế, tường thì ở trong nhà, còn lại ra công viên.
String sceneFor(Move m) => switch (m.prop) {
      Prop.mat || Prop.wall || Prop.chair || Prop.stool || Prop.desk || Prop.box || Prop.counter => 'home',
      _ => 'park',
    };

/// Hình động tác nhỏ trong danh sách.
class MoveThumb extends StatelessWidget {
  const MoveThumb(this.exercise, {super.key, this.look = const Look(), this.size = 64});
  final Exercise exercise;
  final Look look;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ExcludeSemantics(
            child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                    color: const Color(0xFFCFE3AE),
                    child: FigureView(exercise.move, look: look, playing: false, still: true)))),
      );
}

/// Dòng danh sách trong thẻ giấy.
class Tile extends StatelessWidget {
  const Tile({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.color = AppColors.paper});
  final String title;
  final String? subtitle;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Panel(
        color: color,
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle!, style: mutedText)),
          ])),
          if (trailing != null) Padding(padding: const EdgeInsets.only(left: 8), child: trailing),
        ]),
      );
}

class IconBox extends StatelessWidget {
  const IconBox(this.icon, {super.key, this.color = AppColors.tealTint, this.ink = AppColors.teal, this.size = 48});
  final IconData icon;
  final Color color, ink;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(13)),
      child: Icon(icon, color: ink, size: size * .54));
}

/// Dòng gạch đầu dòng có biểu tượng.
class Bullet extends StatelessWidget {
  const Bullet(this.text, {super.key, this.icon = Icons.circle, this.color = AppColors.teal});
  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: EdgeInsets.only(top: icon == Icons.circle ? 7 : 1), child: Icon(icon, size: icon == Icons.circle ? 8 : 20, color: color)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 18, height: 1.35))),
        ]),
      );
}

/// Nút cộng trừ.
class PlusMinus extends StatelessWidget {
  const PlusMinus({super.key, required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String label, value;
  final VoidCallback? onMinus, onPlus;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton.outlined(tooltip: 'Less $label', onPressed: onMinus, icon: const Icon(Icons.remove)),
        ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 54),
            child: Text(value, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        IconButton.filled(tooltip: 'More $label', onPressed: onPlus, icon: const Icon(Icons.add)),
      ]);
}

/// Phần chữ dài gập lại, chạm tiêu đề mới mở. Lời khuyên đi khám thì không bao giờ để trong này.
class Fold extends StatelessWidget {
  const Fold(this.title, {super.key, this.icon, this.open = false, this.badge, required this.children});
  final String title;
  final IconData? icon;
  final bool open;
  final String? badge;
  final List<Widget> children;

  /// Một danh sách gạch đầu dòng gập lại.
  Fold.list(this.title, List<String> lines, {super.key, this.icon, this.open = false, IconData mark = Icons.circle, Color color = AppColors.teal})
      : badge = null, children = [for (final x in lines) Bullet(x, icon: mark, color: color)];

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('fold $title'),
            initiallyExpanded: open,
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            leading: icon == null ? null : Icon(icon, color: AppColors.teal),
            title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.ink)),
            subtitle: badge == null ? null : Text(badge!, style: mutedText),
            children: children,
          ),
        ),
      );
}

typedef Shortcut = ({IconData icon, String label, Color color, Color ink, VoidCallback onTap});

/// Lưới biểu tượng to, mỗi ô chỉ một hai chữ.
class IconGrid extends StatelessWidget {
  const IconGrid(this.items, {super.key});
  final List<Shortcut> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = MediaQuery.textScalerOf(context).scale(10) > 14 ? 2 : 3, w = (box.maxWidth - 10 * (n - 1)) / n;
        return Wrap(spacing: 10, children: [
          for (final x in items)
            SizedBox(
              width: w,
              child: Panel(
                onTap: x.onTap,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                child: Center(
                  child: Column(children: [
                    IconBox(x.icon, color: x.color, ink: x.ink),
                    const SizedBox(height: 8),
                    Text(x.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
        ]);
      });
}

/// Hàng hình động tác, chạm vào hình để xem.
class MoveStrip extends StatelessWidget {
  const MoveStrip(this.ids, {super.key, required this.look, required this.onTap});
  final Iterable<String> ids;
  final Look look;
  final ValueChanged<Exercise> onTap;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final id in ids)
          Semantics(
            button: true,
            label: exerciseOf(id).name,
            child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => onTap(exerciseOf(id)), child: MoveThumb(exerciseOf(id), look: look, size: 68)),
          ),
      ]);
}
