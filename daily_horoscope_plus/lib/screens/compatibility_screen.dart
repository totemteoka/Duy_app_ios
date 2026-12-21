import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/compatibility_data.dart';
import '../data/signs.dart';
import '../theme.dart';
import '../widgets/common.dart';

int _pairHash(int a, int b) {
  final lo = a < b ? a : b, hi = a < b ? b : a;
  return (lo * 31 + hi * 17 + lo * hi * 7) % 97;
}

/// Điểm hợp nhau 0..100: theo nguyên tố, cộng thêm điểm riêng của từng cặp và cặp "hợp nhất".
int compatibilityScore(ZodiacSign a, ZodiacSign b) {
  var s = elementBaseScore(a.element, b.element) + (_pairHash(a.index, b.index) % 13) - 6;
  if (a.bestMatches.contains(b.index) || b.bestMatches.contains(a.index)) s += 8;
  return s.clamp(35, 98);
}

/// Điểm chi tiết (Love, Friendship, Work, Trust).
List<(String, int)> compatibilityBreakdown(ZodiacSign a, ZodiacSign b) {
  final base = compatibilityScore(a, b);
  final h = _pairHash(a.index, b.index);
  int v(int k) => (base + ((h * (k + 3)) % 21) - 10).clamp(30, 99);
  return [('Love', v(1)), ('Friendship', v(2)), ('Work', v(3)), ('Trust', v(4))];
}

Future<void> openCompatibility(BuildContext context, ZodiacSign a, ZodiacSign b) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => CompatibilityScreen(a: a, b: b)));

class CompatibilityScreen extends StatelessWidget {
  const CompatibilityScreen({super.key, required this.a, required this.b});
  final ZodiacSign a, b;

  @override
  Widget build(BuildContext context) {
    final score = compatibilityScore(a, b);
    final title = pairTitle(a.index, b.index);
    final detail = pairText(a.index, b.index);
    const body = TextStyle(color: AppColors.text, fontSize: 16, height: 1.55, fontFamily: 'serif');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Relation+'),
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.ios_share),
            onPressed: () => SharePlus.instance.share(ShareParams(
                text: '${a.name} & ${b.name}: $score% compatible – "$title"\n\n'
                    '${elementPairText(a.element, b.element)}\n\n— Daily Horoscope Plus')),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Side(a),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(children: [
                  const Icon(Icons.favorite, color: AppColors.wine, size: 30),
                  Text('$score%',
                      style: const TextStyle(color: AppColors.gold, fontSize: 30, fontWeight: FontWeight.w800)),
                ]),
              ),
              _Side(b),
            ]),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.text, fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Panel(
              child: Column(children: [
                for (final (label, v) in compatibilityBreakdown(a, b))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      SizedBox(width: 92, child: Text(label, style: const TextStyle(color: AppColors.muted))),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: v / 100,
                            minHeight: 9,
                            backgroundColor: Colors.white10,
                            color: AppColors.goldDeep,
                          ),
                        ),
                      ),
                      SizedBox(
                          width: 46,
                          child: Text('$v%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600))),
                    ]),
                  ),
              ]),
            ),
            SectionTitle('${a.element.label} + ${b.element.label}'),
            Text(elementPairText(a.element, b.element), style: body),
            SectionTitle('${a.name} relationship with ${b.name}'),
            ProGate(
              reason: 'Read the full ${a.name} & ${b.name} report',
              previewHeight: 240,
              child: Text(detail, style: body),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side(this.sign);
  final ZodiacSign sign;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(sign.name, style: const TextStyle(color: AppColors.gold)),
        const SizedBox(height: 6),
        SignBadge(sign, size: 70),
        const SizedBox(height: 4),
        Text(sign.dates, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
      ]);
}
