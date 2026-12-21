import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'compatibility_screen.dart';

/// Tab "Match": chọn hai cung để xem độ hợp nhau.
class MatchTab extends StatefulWidget {
  const MatchTab({super.key});

  @override
  State<MatchTab> createState() => _MatchTabState();
}

class _MatchTabState extends State<MatchTab> {
  int? _a;
  int? _b;

  Future<void> _pick(bool first) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.bgTop,
      showDragHandle: true,
      builder: (_) => GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        childAspectRatio: 0.85,
        children: [
          for (final s in zodiacSigns)
            InkWell(
              onTap: () => Navigator.pop(context, s.index),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                SignBadge(s, size: 48),
                const SizedBox(height: 4),
                Text(s.name, style: const TextStyle(color: AppColors.text, fontSize: 12.5)),
              ]),
            ),
        ],
      ),
    );
    if (picked != null) setState(() => first ? _a = picked : _b = picked);
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileService>();
    final a = zodiacSigns[_a ?? profile.sign?.index ?? 0];
    final b = zodiacSigns[_b ?? (profile.people.isNotEmpty ? profile.people.first.sign.index : a.bestMatches.first)];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          const Text('Choose two signs to see how well they match in love, friendship and work.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _Picker(label: 'You', sign: a, onTap: () => _pick(true))),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Icon(Icons.favorite, color: AppColors.wine, size: 34),
            ),
            Expanded(child: _Picker(label: 'Partner', sign: b, onTap: () => _pick(false))),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
              onPressed: () => openCompatibility(context, a, b),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Check Compatibility', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          if (profile.people.isNotEmpty && profile.sign != null) ...[
            const SectionTitle('You and your loved ones'),
            for (final p in profile.people)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => openCompatibility(context, profile.sign!, p.sign),
                  child: Row(children: [
                    SignBadge(p.sign, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text('${p.name} (${p.sign.name})',
                            style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600))),
                    Text('${compatibilityScore(profile.sign!, p.sign)}%',
                        style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ]),
                ),
              ),
          ],
          SectionTitle('Best matches for ${a.name}'),
          for (final i in a.bestMatches)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onTap: () => openCompatibility(context, a, zodiacSigns[i]),
                child: Row(children: [
                  SignBadge(zodiacSigns[i], size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(zodiacSigns[i].name,
                          style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600))),
                  Text('${compatibilityScore(a, zodiacSigns[i])}%',
                      style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
                  const Icon(Icons.chevron_right, color: AppColors.muted),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({required this.label, required this.sign, required this.onTap});
  final String label;
  final ZodiacSign sign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
        onTap: onTap,
        child: Column(children: [
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 8),
          SignBadge(sign, size: 72),
          const SizedBox(height: 8),
          Text(sign.name, style: const TextStyle(color: AppColors.gold, fontSize: 17, fontWeight: FontWeight.w700)),
          const Text('Tap to change', style: TextStyle(color: AppColors.muted, fontSize: 11)),
        ]),
      );
}
