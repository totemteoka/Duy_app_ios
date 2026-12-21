import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/astro.dart';
import '../services/content_repository.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/common.dart';

const _hanzi = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class AnimalBadge extends StatelessWidget {
  const AnimalBadge(this.index, {super.key, this.size = 64});
  final int index;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(colors: [Color(0xFFB0303A), Color(0xFF4A0E16)], center: Alignment(-0.3, -0.4)),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: size > 50 ? 2 : 1.2),
        ),
        alignment: Alignment.center,
        child: Text(_hanzi[index], style: TextStyle(color: AppColors.gold, fontSize: size * 0.45, height: 1.1)),
      );
}

class ChineseZodiacScreen extends StatefulWidget {
  const ChineseZodiacScreen({super.key});

  @override
  State<ChineseZodiacScreen> createState() => _ChineseZodiacScreenState();
}

class _ChineseZodiacScreenState extends State<ChineseZodiacScreen> {
  int? _picked;
  int _a = 0, _b = 1;
  bool _initPair = false;

  @override
  Widget build(BuildContext context) {
    final content = Content.instance;
    final profile = context.watch<ProfileService>();
    final b = profile.birthday;
    final mine = b == null ? null : Astro.chineseAnimal(b);
    final idx = _picked ?? mine ?? Astro.animalOfYear(DateTime.now().year);
    if (!_initPair) {
      _a = mine ?? idx;
      final partner = profile.people.isEmpty ? null : Astro.chineseAnimal(profile.people.first.birthday);
      _b = partner ?? (_a + 4) % 12;
      _initPair = true;
    }
    if (content.animals.length != 12) {
      return Scaffold(appBar: AppBar(title: const Text('Chinese Zodiac')), body: const SizedBox());
    }
    final a = content.animals[idx];
    final year = DateTime.now().month >= 2 ? DateTime.now().year + 1 : DateTime.now().year;
    final forecastYear = a.yearForecast.containsKey(year)
        ? year
        : (a.yearForecast.keys.isEmpty ? null : (a.yearForecast.keys.toList()..sort()).last);

    return Scaffold(
      appBar: AppBar(title: const Text('Chinese Zodiac')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: adaptiveMaxWidth(context)),
          child: AdaptiveListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 12,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => setState(() => _picked = i),
                  child: Column(children: [
                    Opacity(opacity: i == idx ? 1 : 0.55, child: AnimalBadge(i, size: 56)),
                    const SizedBox(height: 4),
                    Text(content.animals[i].name,
                        style: TextStyle(color: i == idx ? AppColors.gold : AppColors.muted, fontSize: 12)),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  AnimalBadge(idx, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                          idx == mine && b != null
                              ? 'You are a ${_cap(Astro.chineseElement(b))} ${a.name}'
                              : 'Year of the ${a.name}',
                          style: const TextStyle(color: AppColors.gold, fontSize: 20, fontWeight: FontWeight.w700)),
                      Text('${a.yinYang} · Fixed element: ${a.fixedElement}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                    ]),
                  ),
                ]),
                if (b == null && _picked == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Add your date of birth in Settings to see your own animal.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in a.traits)
                    Chip(
                      label: Text(t, style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.black.withValues(alpha: 0.25),
                      side: const BorderSide(color: Colors.white12),
                    ),
                ]),
                const SizedBox(height: 10),
                Text(a.summary, style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
                if (idx == mine && b != null && content.chineseElements[Astro.chineseElement(b)] != null) ...[
                  const SizedBox(height: 10),
                  Text(content.chineseElements[Astro.chineseElement(b)]!,
                      style: const TextStyle(color: AppColors.muted, height: 1.45)),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: LuckyChip(label: 'Lucky numbers', value: a.luckyNumbers.join(', '), icon: Icons.tag)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: LuckyChip(
                          label: 'Lucky colors', value: a.luckyColors.join(', '), icon: Icons.palette_outlined)),
                ]),
              ]),
            ),
            const ColumnBreak(),
            const SectionTitle('Strengths & challenges'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final s in a.strengths) _bullet(s, Icons.add_circle_outline),
                const SizedBox(height: 6),
                for (final s in a.challenges) _bullet(s, Icons.remove_circle_outline),
              ]),
            ),
            if (forecastYear != null) ...[
              SectionTitle('${a.name} in $forecastYear', trailing: const ProBadge()),
              ProGate(
                reason: 'Unlock your $forecastYear forecast with PRO',
                previewHeight: 200,
                child: Panel(
                  child: Text(a.yearForecast[forecastYear]!,
                      style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
                ),
              ),
            ],
            const SectionTitle('Love & career', trailing: ProBadge()),
            ProGate(
              reason: 'Unlock love & career insights with PRO',
              child: Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Love', style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
                  Text(a.love, style: const TextStyle(color: AppColors.text, height: 1.45)),
                  const SizedBox(height: 10),
                  const Text('Career', style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
                  Text(a.career, style: const TextStyle(color: AppColors.text, height: 1.45)),
                  const SizedBox(height: 10),
                  Text('Best matches: ${a.bestMatches.map(_cap).join(', ')}',
                      style: const TextStyle(color: AppColors.text)),
                  Text('Challenging: ${a.challengingMatches.map(_cap).join(', ')}',
                      style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            ),
            const SectionTitle('Compatibility', trailing: ProBadge()),
            Panel(
              child: Row(children: [
                Expanded(child: _AnimalPicker(value: _a, onChanged: (v) => setState(() => _a = v))),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.favorite, color: AppColors.wine),
                ),
                Expanded(child: _AnimalPicker(value: _b, onChanged: (v) => setState(() => _b = v))),
              ]),
            ),
            const SizedBox(height: 8),
            ProGate(
              reason: 'See Chinese zodiac compatibility with PRO',
              previewHeight: 200,
              child: _PairView(a: _a, b: _b),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _bullet(String s, IconData icon) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.goldDeep),
          const SizedBox(width: 8),
          Expanded(child: Text(s, style: const TextStyle(color: AppColors.text))),
        ]),
      );
}

class _AnimalPicker extends StatelessWidget {
  const _AnimalPicker({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(border: InputBorder.none),
        items: [
          for (var i = 0; i < 12; i++)
            DropdownMenuItem(
              value: i,
              child: Row(children: [
                AnimalBadge(i, size: 28),
                const SizedBox(width: 8),
                Flexible(child: Text(Content.instance.animals[i].name, overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
        onChanged: (v) => v == null ? null : onChanged(v),
      );
}

class _PairView extends StatelessWidget {
  const _PairView({required this.a, required this.b});
  final int a, b;

  @override
  Widget build(BuildContext context) {
    final p = Content.instance.pair(a, b);
    if (p == null) return const SizedBox();
    return Panel(
      child: Column(children: [
        Text('${p.score}%', style: const TextStyle(color: AppColors.gold, fontSize: 40, fontWeight: FontWeight.w800)),
        Text(p.title, style: const TextStyle(color: AppColors.text, fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Text(p.text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text, height: 1.45)),
      ]),
    );
  }
}
