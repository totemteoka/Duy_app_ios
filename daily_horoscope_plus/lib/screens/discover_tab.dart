import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'chinese_zodiac_screen.dart';
import 'lucky_days_screen.dart';
import 'moon_screen.dart';
import 'numbers_tab.dart';
import 'signs_tab.dart';
import 'tarot_tab.dart';

/// Một tính năng trong tab Discover. Thêm tính năng mới = thêm một dòng vào [discoverFeatures].
class Feature {
  const Feature(this.id, this.title, this.subtitle, this.icon, this.builder, {this.pro = false});
  final String id, title, subtitle;
  final IconData icon;
  final WidgetBuilder builder;

  /// Có nội dung PRO (chỉ để hiện nhãn; khóa nằm trong màn hình).
  final bool pro;

  void open(BuildContext context) => Navigator.push(context, MaterialPageRoute(builder: builder));
}

Widget _wrap(String title, Widget body) => Scaffold(appBar: AppBar(title: Text(title)), body: body);

final discoverFeatures = <Feature>[
  Feature('signs', 'Zodiac Signs', 'Horoscopes & traits of all 12 signs', Icons.grid_view_rounded,
      (_) => _wrap('Zodiac Signs', const SignsTab())),
  Feature('moon', 'Moon Phases', 'Today\'s moon, your moon sign & rituals', Icons.brightness_3,
      (_) => const MoonScreen(), pro: true),
  Feature('chinese', 'Chinese Zodiac', 'Your animal, 2027 forecast & matches', Icons.pets,
      (_) => const ChineseZodiacScreen(), pro: true),
  Feature('lucky_days', 'Lucky Days', 'Best days this month for love, work & money', Icons.event_available,
      (_) => const LuckyDaysScreen(), pro: true),
  Feature('numerology', 'Numerology', 'Life path, personal day & lucky numbers', Icons.tag,
      (_) => _wrap('Numerology', const NumbersTab()), pro: true),
  Feature('tarot_library', 'Tarot Meanings', 'Learn all 78 tarot cards', Icons.menu_book,
      (_) => const TarotLibraryScreen()),
];

Feature feature(String id) => discoverFeatures.firstWhere((f) => f.id == id);

class DiscoverTab extends StatelessWidget {
  const DiscoverTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<PremiumService>().isPremium;
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 900 ? 3 : 2;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 170,
            ),
            itemCount: discoverFeatures.length,
            itemBuilder: (context, i) {
              final f = discoverFeatures[i];
              return Panel(
                onTap: () => f.open(context),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.wine.withValues(alpha: 0.85)),
                      child: Icon(f.icon, color: AppColors.gold),
                    ),
                    const Spacer(),
                    if (f.pro && !isPro) const ProBadge(),
                  ]),
                  const Spacer(),
                  Text(f.title, style: const TextStyle(color: AppColors.gold, fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(f.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ]),
              );
            },
          ),
        ),
      );
    });
  }
}
