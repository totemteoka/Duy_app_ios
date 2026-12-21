import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../services/content_repository.dart';
import '../theme.dart';

IconData tarotIcon(TarotCard c) => switch (c.suit) {
      'wands' => Icons.local_fire_department,
      'cups' => Icons.wine_bar,
      'swords' => Icons.navigation,
      'pentacles' => Icons.brightness_7,
      _ => Icons.auto_awesome,
    };

List<Color> _suitColors(TarotCard c) => switch (c.suit) {
      'wands' => const [Color(0xFF8E2F1F), Color(0xFF3A120C)],
      'cups' => const [Color(0xFF1F5E6E), Color(0xFF0C2A33)],
      'swords' => const [Color(0xFF4A5A78), Color(0xFF1A2030)],
      'pentacles' => const [Color(0xFF6B5A2A), Color(0xFF2A220E)],
      _ => const [Color(0xFF5A1830), Color(0xFF1E0A12)],
    };

/// Mặt trước một lá bài (vẽ bằng code, không cần ảnh).
class TarotFace extends StatelessWidget {
  const TarotFace(this.card, {super.key, this.reversed = false, this.width = 150});
  final TarotCard card;
  final bool reversed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final h = width * 1.65;
    final face = Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.08),
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _suitColors(card)),
        border: Border.all(color: AppColors.gold, width: width > 100 ? 2 : 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      padding: EdgeInsets.all(width * 0.06),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width * 0.05),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        ),
        child: Column(children: [
          SizedBox(height: width * 0.06),
          Text(card.numeral,
              style: TextStyle(color: AppColors.gold, fontSize: width * 0.11, fontWeight: FontWeight.w700, letterSpacing: 1)),
          const Spacer(),
          Container(
            width: width * 0.5,
            height: width * 0.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
              color: Colors.black.withValues(alpha: 0.2),
            ),
            child: Icon(tarotIcon(card), color: AppColors.gold, size: width * 0.28),
          ),
          const Spacer(),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: width * 0.05),
            child: Text(card.name.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                    color: AppColors.gold, fontSize: width * 0.075, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
          ),
          SizedBox(height: width * 0.07),
        ]),
      ),
    );
    return reversed ? Transform.rotate(angle: math.pi, child: face) : face;
  }
}

/// Mặt sau lá bài.
class TarotBack extends StatelessWidget {
  const TarotBack({super.key, this.width = 150});
  final double width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: width * 1.65,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width * 0.08),
          gradient: AppColors.premium,
          border: Border.all(color: AppColors.gold, width: width > 100 ? 2 : 1.2),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        padding: EdgeInsets.all(width * 0.06),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(width * 0.05),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
          ),
          child: Stack(alignment: Alignment.center, children: [
            Icon(Icons.brightness_2_outlined, color: AppColors.gold.withValues(alpha: 0.85), size: width * 0.42),
            for (final (dx, dy) in const [(-0.3, -0.62), (0.3, -0.62), (-0.3, 0.62), (0.3, 0.62), (0.0, -0.8), (0.0, 0.8)])
              Align(
                alignment: Alignment(dx, dy),
                child: Icon(Icons.star_rounded, color: AppColors.gold.withValues(alpha: 0.6), size: width * 0.09),
              ),
          ]),
        ),
      );
}

/// Lá bài lật được: [revealed] = true thì quay sang mặt trước.
class FlipTarotCard extends StatelessWidget {
  const FlipTarotCard({
    super.key,
    required this.card,
    required this.reversed,
    required this.revealed,
    this.width = 150,
    this.onTap,
  });
  final TarotCard card;
  final bool reversed;
  final bool revealed;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: revealed ? 1 : 0),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeInOutCubic,
          builder: (context, t, _) {
            final angle = t * math.pi;
            final showFront = t >= 0.5;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(angle),
              child: showFront
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(math.pi),
                      child: TarotFace(card, reversed: reversed, width: width),
                    )
                  : TarotBack(width: width),
            );
          },
        ),
      );
}
