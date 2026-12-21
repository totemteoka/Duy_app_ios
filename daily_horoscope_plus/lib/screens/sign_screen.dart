import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/compatibility_data.dart';
import '../data/signs.dart';
import '../services/horoscope_engine.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'compatibility_screen.dart';

Future<void> openSign(BuildContext context, ZodiacSign sign, {Period initial = Period.today}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => SignScreen(sign: sign, initial: initial)));

/// Các tab của một cung. Today, Yesterday, Relation+ và About miễn phí; còn lại là PRO.
const _tabs = <(String, Period?)>[
  ('Today', Period.today),
  ('Tomorrow', Period.tomorrow),
  ('Yesterday', Period.yesterday),
  ('Weekly', Period.weekly),
  ('Monthly', Period.monthly),
  ('Yearly', Period.yearly),
  ('Love+', Period.love),
  ('Career+', Period.career),
  ('Relation+', null),
  ('About', null),
];

const _proPeriods = {Period.tomorrow, Period.weekly, Period.monthly, Period.yearly, Period.love, Period.career};

class SignScreen extends StatelessWidget {
  const SignScreen({super.key, required this.sign, this.initial = Period.today});
  final ZodiacSign sign;
  final Period initial;

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<PremiumService>().isPremium;
    return DefaultTabController(
      length: _tabs.length,
      initialIndex: _tabs.indexWhere((t) => t.$2 == initial).clamp(0, _tabs.length - 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Horoscopes'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(150),
            child: Column(children: [
              Text(sign.name, style: const TextStyle(color: AppColors.gold, fontSize: 15)),
              const SizedBox(height: 6),
              SignBadge(sign, size: 64),
              const SizedBox(height: 4),
              Text(sign.dates, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              TabBar(
                isScrollable: true,
                tabs: [
                  for (final t in _tabs)
                    Tab(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(t.$1),
                        if (!isPro && _proPeriods.contains(t.$2)) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.lock_rounded, size: 13, color: AppColors.goldDeep),
                        ],
                      ]),
                    ),
                ],
              ),
            ]),
          ),
        ),
        body: TabBarView(children: [
          for (final t in _tabs)
            if (t.$2 != null)
              _ReadingView(sign: sign, period: t.$2!)
            else if (t.$1 == 'Relation+')
              _RelationView(sign: sign)
            else
              _AboutView(sign: sign),
        ]),
      ),
    );
  }
}

/// Khung giữ nội dung ở giữa trên màn rộng (iPad).
class _Page extends StatelessWidget {
  const _Page({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: children),
        ),
      );
}

class _ReadingView extends StatelessWidget {
  const _ReadingView({required this.sign, required this.period});
  final ZodiacSign sign;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final r = HoroscopeEngine.reading(sign, period);
    final content = _ReadingBody(reading: r);
    return _Page(children: [
      if (_proPeriods.contains(period))
        ProGate(
          reason: 'Unlock ${period.label} horoscopes for all signs',
          previewHeight: 420,
          child: content,
        )
      else
        content,
    ]);
  }
}

class _ReadingBody extends StatelessWidget {
  const _ReadingBody({required this.reading});
  final Reading reading;

  @override
  Widget build(BuildContext context) {
    final r = reading;
    final match = zodiacSigns[r.matchSign];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title,
                style: const TextStyle(
                    color: AppColors.text, fontSize: 26, fontWeight: FontWeight.w700, fontFamily: 'serif')),
            const SizedBox(height: 2),
            Text(r.subtitle, style: const TextStyle(color: AppColors.goldDeep, fontSize: 14)),
          ]),
        ),
        IconButton(
          tooltip: 'Share',
          icon: const Icon(Icons.ios_share, color: AppColors.gold),
          onPressed: () => SharePlus.instance.share(ShareParams(text: r.shareText)),
        ),
      ]),
      const SizedBox(height: 12),
      for (final s in r.sections) ...[
        if (s.heading != null)
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text(s.heading!,
                style: const TextStyle(color: AppColors.gold, fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        Text(s.body,
            style: const TextStyle(color: AppColors.text, fontSize: 16, height: 1.55, fontFamily: 'serif')),
        const SizedBox(height: 6),
      ],
      const SizedBox(height: 14),
      Panel(
        child: Column(children: [
          RatingRow('Love', r.love, icon: Icons.favorite_border),
          RatingRow('Career', r.career, icon: Icons.work_outline),
          RatingRow('Money', r.money, icon: Icons.savings_outlined),
          RatingRow('Health', r.health, icon: Icons.spa_outlined),
        ]),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: LuckyChip(label: 'Lucky number', value: '${r.luckyNumber}', icon: Icons.tag)),
        const SizedBox(width: 8),
        Expanded(child: LuckyChip(label: 'Lucky color', value: r.luckyColor, icon: Icons.palette_outlined)),
        const SizedBox(width: 8),
        Expanded(child: LuckyChip(label: 'Lucky time', value: r.luckyTime, icon: Icons.schedule)),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: LuckyChip(label: 'Mood', value: r.mood, icon: Icons.emoji_emotions_outlined)),
        const SizedBox(width: 8),
        Expanded(child: LuckyChip(label: 'Best match', value: match.name, icon: Icons.favorite)),
      ]),
    ]);
  }
}

class _RelationView extends StatelessWidget {
  const _RelationView({required this.sign});
  final ZodiacSign sign;

  @override
  Widget build(BuildContext context) {
    return _Page(children: [
      Text('How ${sign.name} gets along with every sign',
          style: const TextStyle(color: AppColors.muted)),
      for (final e in ZElement.values) ...[
        SectionTitle('${e.label} signs'),
        for (final o in zodiacSigns.where((s) => s.element == e))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: () => openCompatibility(context, sign, o),
              child: Row(children: [
                SignBadge(o, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.name, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
                    Text(pairTitle(sign.index, o.index),
                        style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  ]),
                ),
                Text('${compatibilityScore(sign, o)}%',
                    style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, fontSize: 16)),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ]),
            ),
          ),
      ],
    ]);
  }
}

class _AboutView extends StatelessWidget {
  const _AboutView({required this.sign});
  final ZodiacSign sign;

  Widget _facts(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 120, child: Text(label, style: const TextStyle(color: AppColors.muted))),
          Expanded(child: Text(value, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _chips(List<String> items) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final s in items)
          Chip(
            label: Text(s, style: const TextStyle(fontSize: 13)),
            backgroundColor: AppColors.cardLight,
            side: BorderSide.none,
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(color: AppColors.text, fontSize: 15.5, height: 1.55);
    return _Page(children: [
      Text('${sign.name} · ${sign.symbolName}',
          style: const TextStyle(color: AppColors.gold, fontSize: 24, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Panel(
        child: Column(children: [
          _facts('Dates', sign.dates),
          _facts('Element', sign.element.label),
          _facts('Quality', sign.modality),
          _facts('Ruling planet', sign.planet),
          _facts('Lucky day', sign.luckyDay),
          _facts('Lucky colors', sign.luckyColors.join(', ')),
          _facts('Lucky numbers', sign.luckyNumbers.join(', ')),
          _facts('Best matches', sign.bestMatches.map((i) => zodiacSigns[i].name).join(', ')),
        ]),
      ),
      const SectionTitle('Personality'),
      Text(sign.overview, style: body),
      const SectionTitle('Strengths'),
      _chips(sign.strengths),
      const SectionTitle('Weaknesses'),
      _chips(sign.weaknesses),
      const SectionTitle('Likes'),
      _chips(sign.likes),
      const SectionTitle('Dislikes'),
      _chips(sign.dislikes),
      const SectionTitle('In love'),
      Text(sign.inLove, style: body),
      const SectionTitle('At work'),
      Text(sign.atWork, style: body),
    ]);
  }
}
