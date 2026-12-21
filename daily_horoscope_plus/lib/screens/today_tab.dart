import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/horoscope_engine.dart';
import '../services/premium_service.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'paywall_screen.dart';
import 'profile_editor.dart';
import 'sign_screen.dart';
import 'today_extras.dart';
import '../widgets/adaptive.dart';

/// Tab "Today": tử vi hôm nay của người dùng và người thân.
class TodayTab extends StatelessWidget {
  const TodayTab({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  String _greeting(String name) {
    final h = DateTime.now().hour;
    final part = h < 12 ? 'Good morning' : (h < 18 ? 'Good afternoon' : 'Good evening');
    return name.isEmpty ? part : '$part, $name';
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileService>();
    final isPro = context.watch<PremiumService>().isPremium;
    final sign = profile.sign;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            TwoColumns(
              left: [
                Text(
                  _greeting(profile.name),
                  style: const TextStyle(color: AppColors.text, fontSize: 22, fontWeight: FontWeight.w600),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(formatDate(DateTime.now()), style: const TextStyle(color: AppColors.muted)),
                    ),
                    const StreakChip(),
                  ],
                ),
                const SizedBox(height: 14),
                if (sign == null) _ChooseSign() else _MyDay(sign: sign),
                const ReminderPrompt(),
                const SizedBox(height: 12),
              ],
              leftBottom: [
                SectionTitle(
                  'Loved ones',
                  trailing: TextButton.icon(
                    onPressed: () {
                      if (!isPro && profile.people.length >= ProfileService.freePeopleLimit) {
                        openPaywall(context, reason: 'Follow unlimited loved ones with PRO');
                      } else {
                        editPerson(context);
                      }
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ),
                if (profile.people.isEmpty)
                  Panel(
                    onTap: () => editPerson(context),
                    child: const Row(
                      children: [
                        Icon(Icons.favorite_outline, color: AppColors.goldDeep),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Add your partner, crush or best friend to see their horoscope and how well you match.',
                            style: TextStyle(color: AppColors.muted),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final p in profile.people) ...[_PersonTile(person: p, mySign: sign), const SizedBox(height: 8)],
              ],
              rightOffset: 78,
              right: [
                TodayHighlights(onOpenTab: onOpenTab),
                const ProUpsell(),
              ],
              rightBottom: [
                const SectionTitle('Explore'),
                ExploreGrid(onOpenTab: onOpenTab),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChooseSign extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Set up your profile',
          style: TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'Add your date of birth to get your personal daily horoscope and lucky numbers.',
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('My Profile')),
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [ProfileForm(submitLabel: 'Save', onSaved: () => Navigator.pop(context))],
                ),
              ),
            ),
          ),
          child: const Text('Add my birthday'),
        ),
      ],
    ),
  );
}

class _MyDay extends StatelessWidget {
  const _MyDay({required this.sign});
  final ZodiacSign sign;

  @override
  Widget build(BuildContext context) {
    final r = HoroscopeEngine.reading(sign, Period.today);
    final first = r.sections.first.body;
    return Panel(
      onTap: () => openSign(context, sign),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SignBadge(sign, size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sign.name,
                      style: const TextStyle(color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${sign.dates} · ${sign.element.label}',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  Text(
                    '${r.overall * 20}%',
                    style: const TextStyle(color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const Text('Today', style: TextStyle(color: AppColors.muted, fontSize: 11)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            first,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15),
          ),
          const SizedBox(height: 12),
          RatingRow('Love', r.love, icon: Icons.favorite_border),
          RatingRow('Career', r.career, icon: Icons.work_outline),
          RatingRow('Money', r.money, icon: Icons.savings_outlined),
          RatingRow('Health', r.health, icon: Icons.spa_outlined),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: LuckyChip(label: 'Lucky number', value: '${r.luckyNumber}', icon: Icons.tag),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: LuckyChip(label: 'Lucky color', value: r.luckyColor, icon: Icons.palette_outlined),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: LuckyChip(label: 'Mood', value: r.mood, icon: Icons.emoji_emotions_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Read full horoscope  ›',
              style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person, required this.mySign});
  final Person person;
  final ZodiacSign? mySign;

  @override
  Widget build(BuildContext context) {
    final s = person.sign;
    final r = HoroscopeEngine.reading(s, Period.today);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => openSign(context, s),
      child: Row(
        children: [
          SignBadge(s, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  style: const TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w600),
                ),
                Text(
                  '${person.relation} · ${s.name} · Mood: ${r.mood}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          Text(
            '${r.overall * 20}%',
            style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.more_horiz, color: AppColors.muted),
            onPressed: () => editPerson(context, person: person),
          ),
        ],
      ),
    );
  }
}
