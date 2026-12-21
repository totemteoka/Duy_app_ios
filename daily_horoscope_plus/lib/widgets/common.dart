import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../screens/paywall_screen.dart';
import '../services/premium_service.dart';
import '../theme.dart';

/// Huy hiệu tròn của một cung (giống icon tròn của bản cũ).
class SignBadge extends StatelessWidget {
  const SignBadge(this.sign, {super.key, this.size = 64});
  final ZodiacSign sign;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.element(sign.element);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: c, center: const Alignment(-0.3, -0.4), radius: 0.9),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55), width: size > 50 ? 2 : 1.2),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: size / 6, offset: Offset(0, size / 14)),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        sign.glyph,
        style: TextStyle(
          fontSize: size * 0.5,
          height: 1.1,
          color: AppColors.gold,
          fontFamily: 'Zodiac',
        ),
      ),
    );
  }
}

/// Khung bo góc dùng chung.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? AppColors.card.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: const TextStyle(
                    color: AppColors.goldDeep, fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
          ),
          ?trailing,
        ]),
      );
}

/// Một dòng điểm 1..5 sao.
class RatingRow extends StatelessWidget {
  const RatingRow(this.label, this.value, {super.key, this.icon});
  final String label;
  final int value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 17, color: AppColors.muted), const SizedBox(width: 8)],
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.text))),
          for (var i = 1; i <= 5; i++)
            Icon(i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 19, color: i <= value ? AppColors.gold : Colors.white24),
        ]),
      );
}

/// Ô nhỏ hiện một giá trị may mắn.
class LuckyChip extends StatelessWidget {
  const LuckyChip({super.key, required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(children: [
          Icon(icon, color: AppColors.goldDeep, size: 20),
          const SizedBox(height: 4),
          Text(value,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w700, fontSize: 13.5)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
        ]),
      );
}

/// Nhãn PRO; tự ẩn khi người dùng đã là PRO.
class ProBadge extends StatelessWidget {
  const ProBadge({super.key});
  @override
  Widget build(BuildContext context) => context.watch<PremiumService>().isPremium
      ? const SizedBox.shrink()
      : Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(5)),
        child: const Text('PRO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.black)),
      );
}

/// Nội dung PRO: người dùng thường chỉ thấy bản làm mờ kèm nút mở khóa.
class ProGate extends StatelessWidget {
  const ProGate({super.key, required this.child, required this.reason, this.previewHeight = 260});
  final Widget child;
  final String reason;
  final double previewHeight;

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<PremiumService>().isPremium;
    if (isPro) return child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: previewHeight,
        child: Stack(children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: child),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.15), Colors.black.withValues(alpha: 0.75)],
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.lock_rounded, color: AppColors.gold, size: 34),
                const SizedBox(height: 8),
                Text(reason,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                  onPressed: () => openPaywall(context, reason: reason),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Unlock with PRO', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
