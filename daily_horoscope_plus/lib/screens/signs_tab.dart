import 'package:material_ui/material_ui.dart';

import '../data/signs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'sign_screen.dart';

/// Lưới 12 cung hoàng đạo, giống màn chính của bản cũ.
class SignsTab extends StatelessWidget {
  const SignsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 900 ? 6 : (c.maxWidth >= 600 ? 4 : 3);
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          childAspectRatio: 0.78,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: zodiacSigns.length,
        itemBuilder: (context, i) {
          final s = zodiacSigns[i];
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => openSign(context, s),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(s.name, style: const TextStyle(color: AppColors.gold, fontSize: 16, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              SignBadge(s, size: 72),
              const SizedBox(height: 8),
              Text(s.dates, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          );
        },
      );
    });
  }
}
