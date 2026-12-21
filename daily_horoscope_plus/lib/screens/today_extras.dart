import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/astro.dart';
import '../services/engagement_service.dart';
import '../services/notification_service.dart';
import '../services/premium_service.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tarot_card_view.dart';
import 'discover_tab.dart';
import 'home_shell.dart';
import 'moon_screen.dart';
import 'paywall_screen.dart';
import 'tarot_tab.dart';

class StreakChip extends StatelessWidget {
  const StreakChip({super.key});

  @override
  Widget build(BuildContext context) {
    final e = context.watch<EngagementService>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.wine.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.local_fire_department, color: AppColors.gold, size: 17),
        const SizedBox(width: 4),
        Text('${e.streak}-day streak',
            style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]),
    );
  }
}

/// Bật/tắt nhắc hằng ngày, có hỏi quyền. Trả về true nếu đã bật.
Future<bool> enableReminder(BuildContext context, {TimeOfDay? time}) async {
  final eng = context.read<EngagementService>();
  final sign = context.read<ProfileService>().sign;
  final granted = await NotificationService.instance.requestPermission();
  if (!granted) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Notifications are turned off. You can allow them in your device settings.')));
    }
    return false;
  }
  final t = time ?? TimeOfDay(hour: eng.reminderHour, minute: eng.reminderMinute);
  await NotificationService.instance.scheduleDaily(hour: t.hour, minute: t.minute, signName: sign?.name ?? '');
  await eng.setReminder(on: true, hour: t.hour, minute: t.minute);
  return true;
}

Future<void> disableReminder(BuildContext context) async {
  final eng = context.read<EngagementService>();
  await NotificationService.instance.cancelDaily();
  await eng.setReminder(on: false);
}

class ReminderPrompt extends StatelessWidget {
  const ReminderPrompt({super.key});

  @override
  Widget build(BuildContext context) {
    final e = context.watch<EngagementService>();
    if (e.reminderOn || e.reminderPromptDismissed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        child: Row(children: [
          const Icon(Icons.notifications_active_outlined, color: AppColors.gold, size: 30),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Get your horoscope every morning at 8:00',
                style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
          ),
          TextButton(onPressed: e.dismissReminderPrompt, child: const Text('Not now')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
            onPressed: () => enableReminder(context),
            child: const Text('Turn on'),
          ),
        ]),
      ),
    );
  }
}

/// Lá bài hôm nay + Mặt trăng hôm nay, cạnh nhau.
class TodayHighlights extends StatelessWidget {
  const TodayHighlights({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileService>();
    final eng = context.watch<EngagementService>();
    final drawn = dailyCard(profile, DateTime.now());
    final now = DateTime.now();
    final phase = Astro.phaseIndex(now);
    final moonSign = zodiacSigns[Astro.moonSign(now)];

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Panel(
            onTap: () => onOpenTab(HomeShell.tarot),
            child: Column(children: [
              const Text('Card of the day', style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (drawn != null)
                eng.tarotRevealedToday
                    ? TarotFace(drawn.card, reversed: drawn.reversed, width: 70)
                    : const TarotBack(width: 70),
              const SizedBox(height: 8),
              Text(
                  drawn == null
                      ? ''
                      : (eng.tarotRevealedToday
                          ? '${drawn.card.name}${drawn.reversed ? ' (R)' : ''}'
                          : 'Tap to reveal'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.text, fontSize: 13)),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Panel(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MoonScreen())),
            child: Column(children: [
              const Text('Moon today', style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              MoonDisc(elongation: Astro.elongation(now), size: 80),
              const SizedBox(height: 14),
              Text('${moonPhaseNames[phase]}\nin ${moonSign.name}',
                  textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text, fontSize: 13)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ProUpsell extends StatelessWidget {
  const ProUpsell({super.key});

  @override
  Widget build(BuildContext context) {
    if (context.watch<PremiumService>().isPremium) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.premium),
          child: InkWell(
            onTap: () => openPaywall(context),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(children: [
                Icon(Icons.auto_awesome, color: AppColors.gold, size: 32),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Try PRO free for 3 days',
                        style: TextStyle(color: AppColors.gold, fontSize: 17, fontWeight: FontWeight.w700)),
                    SizedBox(height: 2),
                    Text('Tarot readings, moon sign, lucky days, weekly & yearly horoscopes and more.',
                        style: TextStyle(color: AppColors.text, fontSize: 13)),
                  ]),
                ),
                Icon(Icons.chevron_right, color: AppColors.gold),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class ExploreGrid extends StatelessWidget {
  const ExploreGrid({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.grid_view_rounded, 'All signs', () => feature('signs').open(context)),
      (Icons.favorite, 'Compatibility', () => onOpenTab(HomeShell.match)),
      (Icons.event_available, 'Lucky days', () => feature('lucky_days').open(context)),
      (Icons.pets, 'Chinese zodiac', () => feature('chinese').open(context)),
      (Icons.tag, 'Numerology', () => feature('numerology').open(context)),
      (Icons.explore, 'More', () => onOpenTab(HomeShell.discover)),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.5,
      children: [
        for (final (icon, label, onTap) in items)
          Panel(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: AppColors.gold),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text, fontSize: 13)),
            ]),
          ),
      ],
    );
  }
}
