import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/content_repository.dart';
import '../services/engagement_service.dart';
import '../services/horoscope_engine.dart';
import '../services/premium_service.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tarot_card_view.dart';
import 'paywall_screen.dart';

/// Một lá đã rút: lá bài và chiều (xuôi/ngược).
class Drawn {
  const Drawn(this.card, this.reversed);
  final TarotCard card;
  final bool reversed;
}

/// Lá bài của ngày: cố định theo ngày và người dùng, giống nhau mỗi lần mở app.
Drawn? dailyCard(ProfileService p, DateTime day) {
  final deck = Content.instance.tarot;
  if (deck.isEmpty) return null;
  final r = SeededRng('tarot|${day.year}-${day.month}-${day.day}|${p.name}|${p.birthday?.toIso8601String()}');
  final card = deck[r.nextInt(deck.length)];
  return Drawn(card, r.nextInt(5) == 0);
}

/// Các kiểu trải bài. Thêm kiểu mới chỉ cần thêm vào danh sách này.
class TarotSpread {
  const TarotSpread(this.id, this.title, this.subtitle, this.icon, this.positions, {this.questionHint});
  final String id, title, subtitle;
  final IconData icon;
  final List<String> positions;
  final String? questionHint;
}

const tarotSpreads = [
  TarotSpread('ppf', 'Past · Present · Future', 'A classic 3-card reading for any situation', Icons.timeline,
      ['Past', 'Present', 'Future'],
      questionHint: 'What would you like guidance on?'),
  TarotSpread('love', 'Love Reading', 'You, them and where the relationship is heading', Icons.favorite,
      ['You', 'Them', 'The Relationship'],
      questionHint: 'Who or what is on your heart?'),
  TarotSpread('career', 'Career & Money', 'Your situation, the obstacle and the outcome', Icons.work,
      ['Situation', 'Obstacle', 'Outcome'],
      questionHint: 'What is happening at work or with money?'),
  TarotSpread('yesno', 'Yes or No', 'Ask a clear question and draw one card', Icons.help_outline, ['Answer'],
      questionHint: 'Ask a yes-or-no question'),
];

class TarotTab extends StatelessWidget {
  const TarotTab({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileService>();
    final eng = context.watch<EngagementService>();
    final isPro = context.watch<PremiumService>().isPremium;
    final drawn = dailyCard(profile, DateTime.now());

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          const SectionTitle('Card of the day'),
          if (drawn == null)
            const Panel(child: Text('Tarot cards are not available.', style: TextStyle(color: AppColors.muted)))
          else
            Panel(
              child: Column(children: [
                const SizedBox(height: 6),
                FlipTarotCard(
                  card: drawn.card,
                  reversed: drawn.reversed,
                  revealed: eng.tarotRevealedToday,
                  width: 150,
                  onTap: eng.tarotRevealedToday ? () => openTarotCard(context, drawn) : eng.revealTarot,
                ),
                const SizedBox(height: 14),
                if (!eng.tarotRevealedToday) ...[
                  const Text('Take a breath, focus on your day, then tap to reveal your card.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                    onPressed: eng.revealTarot,
                    icon: const Icon(Icons.touch_app),
                    label: const Text('Reveal my card', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ] else
                  CardMeaning(drawn: drawn, compact: true),
              ]),
            ),
          const SectionTitle('Tarot readings'),
          for (final s in tarotSpreads) ...[
            Panel(
              onTap: () => openSpread(context, s),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.wine.withValues(alpha: 0.8)),
                  child: Icon(s.icon, color: AppColors.gold),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(s.title,
                            style: const TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                      if (!isPro) ...[const SizedBox(width: 8), const ProBadge()],
                    ]),
                    const SizedBox(height: 2),
                    Text(s.subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          if (!isPro && eng.hasFreeSpread)
            const Padding(
              padding: EdgeInsets.only(top: 2, left: 4),
              child: Text('Your first reading is on us – try any spread for free.',
                  style: TextStyle(color: AppColors.goldDeep, fontSize: 13)),
            ),
          const SectionTitle('Learn'),
          Panel(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TarotLibraryScreen())),
            child: Row(children: [
              const Icon(Icons.menu_book, color: AppColors.gold),
              const SizedBox(width: 14),
              Expanded(
                child: Text('Card meanings · all ${Content.instance.tarot.length} cards',
                    style: const TextStyle(color: AppColors.text, fontSize: 16)),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ]),
          ),
        ]),
      ),
    );
  }
}

void openSpread(BuildContext context, TarotSpread s) {
  final isPro = context.read<PremiumService>().isPremium;
  final eng = context.read<EngagementService>();
  if (!isPro && !eng.hasFreeSpread) {
    openPaywall(context, reason: 'Unlimited tarot readings with PRO');
    return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => TarotReadingScreen(spread: s)));
}

void openTarotCard(BuildContext context, Drawn d) => Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => Scaffold(
              appBar: AppBar(title: Text(d.card.name)),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Center(child: TarotFace(d.card, reversed: d.reversed, width: 170)),
                    const SizedBox(height: 16),
                    CardMeaning(drawn: d),
                  ]),
                ),
              ),
            )));

/// Ý nghĩa một lá bài.
class CardMeaning extends StatelessWidget {
  const CardMeaning({super.key, required this.drawn, this.compact = false, this.position});
  final Drawn drawn;
  final bool compact;
  final String? position;

  @override
  Widget build(BuildContext context) {
    final c = drawn.card;
    final kw = drawn.reversed ? c.reversedKeywords : c.keywords;
    Widget para(String title, String body) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(body, style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (position != null)
        Text(position!.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.goldDeep, letterSpacing: 1.4, fontSize: 12, fontWeight: FontWeight.w700)),
      Text('${c.name}${drawn.reversed ? ' (Reversed)' : ''}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.gold, fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
        for (final k in kw)
          Chip(
            label: Text(k, style: const TextStyle(fontSize: 12)),
            visualDensity: VisualDensity.compact,
            backgroundColor: Colors.black.withValues(alpha: 0.25),
            side: const BorderSide(color: Colors.white12),
          ),
      ]),
      para('Meaning', drawn.reversed ? c.reversed : c.upright),
      if (!compact) ...[
        para('Love', c.love),
        para('Career & Money', c.career),
      ],
      para('Advice', c.advice),
    ]);
  }
}

// ------------------------------------------------------------------ reading

class TarotReadingScreen extends StatefulWidget {
  const TarotReadingScreen({super.key, required this.spread, this.preset, this.presetQuestion});
  final TarotSpread spread;

  /// Lá bài đặt sẵn, đã lật (chỉ dùng khi chụp ảnh store).
  final List<String>? preset;
  final String? presetQuestion;

  @override
  State<TarotReadingScreen> createState() => _TarotReadingScreenState();
}

class _TarotReadingScreenState extends State<TarotReadingScreen> {
  final _question = TextEditingController();
  List<Drawn>? _cards;
  late List<bool> _open;

  @override
  void initState() {
    super.initState();
    final ids = widget.preset;
    if (ids != null) {
      _question.text = widget.presetQuestion ?? '';
      _cards = [for (final id in ids) Drawn(Content.instance.tarot.firstWhere((c) => c.id == id), false)];
      _open = List.filled(_cards!.length, true);
    }
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _draw() async {
    final isPro = context.read<PremiumService>().isPremium;
    final eng = context.read<EngagementService>();
    if (!isPro) {
      if (!eng.hasFreeSpread) {
        openPaywall(context, reason: 'Unlimited tarot readings with PRO');
        return;
      }
      await eng.useFreeSpread();
    }
    final rnd = math.Random();
    final deck = [...Content.instance.tarot]..shuffle(rnd);
    setState(() {
      _cards = [for (var i = 0; i < widget.spread.positions.length; i++) Drawn(deck[i], rnd.nextInt(4) == 0)];
      _open = List.filled(_cards!.length, false);
    });
  }

  String _yesNo(Drawn d) {
    final base = d.card.yesNo;
    if (!d.reversed) return base;
    return base == 'yes' ? 'maybe' : 'no';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.spread;
    final cards = _cards;
    final allOpen = cards != null && _open.every((e) => e);
    final width = MediaQuery.sizeOf(context).width;
    final cardW = math.min(130.0, (math.min(width, 720) - 64) / math.max(s.positions.length, 1));

    return Scaffold(
      appBar: AppBar(title: Text(s.title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (cards == null) ...[
              Text(s.subtitle, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              TextField(
                controller: _question,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: s.questionHint,
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.25),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: SizedBox(
                  height: 190,
                  width: 260,
                  child: Stack(alignment: Alignment.center, children: [
                    for (var i = 0; i < 5; i++)
                      Transform.rotate(angle: (i - 2) * 0.09, child: const TarotBack(width: 105)),
                  ]),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                  onPressed: _draw,
                  icon: const Icon(Icons.style),
                  label: const Text('Shuffle & draw', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                ),
              ),
            ] else ...[
              if (_question.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('“${_question.text.trim()}”',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
                ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (var i = 0; i < cards.length; i++)
                  Column(children: [
                    FlipTarotCard(
                      card: cards[i].card,
                      reversed: cards[i].reversed,
                      revealed: _open[i],
                      width: cardW,
                      onTap: () => setState(() => _open[i] = true),
                    ),
                    const SizedBox(height: 6),
                    Text(s.positions[i], style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w600)),
                  ]),
              ]),
              const SizedBox(height: 12),
              if (!allOpen)
                const Text('Tap each card to turn it over.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
              if (s.id == 'yesno' && allOpen)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_yesNo(cards.first).toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.gold, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 3)),
                ),
              for (var i = 0; i < cards.length; i++)
                if (_open[i]) ...[
                  const SizedBox(height: 12),
                  Panel(child: CardMeaning(drawn: cards[i], position: s.positions[i])),
                ],
              if (allOpen) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _cards = null),
                  icon: const Icon(Icons.refresh),
                  label: const Text('New reading'),
                ),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ library

class TarotLibraryScreen extends StatelessWidget {
  const TarotLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deck = Content.instance.tarot;
    const groups = [
      ('Major Arcana', null),
      ('Wands', 'wands'),
      ('Cups', 'cups'),
      ('Swords', 'swords'),
      ('Pentacles', 'pentacles'),
    ];
    return DefaultTabController(
      length: groups.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Card Meanings'),
          bottom: TabBar(isScrollable: true, tabs: [for (final g in groups) Tab(text: g.$1)]),
        ),
        body: TabBarView(children: [
          for (final g in groups)
            LayoutBuilder(builder: (context, c) {
              final cards = [for (final t in deck) if (t.suit == g.$2) t];
              final cols = c.maxWidth >= 900 ? 7 : (c.maxWidth >= 600 ? 5 : 3);
              final w = (c.maxWidth - 24 - (cols - 1) * 10) / cols;
              return GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols, childAspectRatio: 1 / 1.65, mainAxisSpacing: 10, crossAxisSpacing: 10),
                itemCount: cards.length,
                itemBuilder: (context, i) => GestureDetector(
                  onTap: () => openTarotCard(context, Drawn(cards[i], false)),
                  child: TarotFace(cards[i], width: w),
                ),
              );
            }),
        ]),
      ),
    );
  }
}
