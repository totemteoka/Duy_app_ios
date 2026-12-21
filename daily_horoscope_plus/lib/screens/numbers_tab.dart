import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/numerology_data.dart';
import '../data/signs.dart';
import '../services/horoscope_engine.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'profile_editor.dart';

/// Tab "Numbers": số may mắn và thần số học từ ngày sinh.
class NumbersTab extends StatelessWidget {
  const NumbersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileService>();
    final birthday = profile.birthday;
    final sign = profile.sign;
    final today = DateTime.now();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          if (sign != null) ...[
            const SectionTitle('Lucky numbers today'),
            Panel(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final n in _todayNumbers(sign.index, today)) _Ball(n),
              ]),
            ),
          ],
          if (birthday == null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Discover your numbers',
                      style: TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text(
                      'Your life path number and personal day number are calculated from your date of birth.',
                      style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                    onPressed: () async {
                      final d = await pickBirthday(context, null);
                      if (d != null && context.mounted) {
                        await context.read<ProfileService>().saveProfile(name: profile.name, birthday: d);
                      }
                    },
                    child: const Text('Add my birthday'),
                  ),
                ]),
              ),
            )
          else
            ..._numerology(birthday, today),
        ]),
      ),
    );
  }

  /// 3 số may mắn trong ngày (khác nhau, theo cung và ngày).
  List<int> _todayNumbers(int sign, DateTime d) {
    final r = HoroscopeEngine.reading(zodiacSigns[sign], Period.today, now: d);
    final out = <int>{r.luckyNumber};
    var x = r.luckyNumber;
    while (out.length < 3) {
      x = (x * 37 + sign * 11 + d.day) % 99 + 1;
      out.add(x);
    }
    return out.toList()..sort();
  }

  List<Widget> _numerology(DateTime birthday, DateTime today) {
    final lp = lifePathNumber(birthday);
    final m = lifePathMeanings[lp]!;
    final pd = personalDayNumber(birthday, today);
    const body = TextStyle(color: AppColors.text, fontSize: 15.5, height: 1.55);
    return [
      const SectionTitle('Personal day number'),
      Panel(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Ball(pd, big: true),
          const SizedBox(width: 14),
          Expanded(child: Text(personalDayMeanings[pd]!, style: body)),
        ]),
      ),
      const SectionTitle('Life path number'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Ball(lp, big: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.title, style: const TextStyle(color: AppColors.gold, fontSize: 20, fontWeight: FontWeight.w700)),
                Text('Born ${formatBirthday(birthday)}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Text(m.summary, style: body),
        ]),
      ),
      const SizedBox(height: 12),
      ProGate(
        reason: 'Unlock your full life path reading',
        previewHeight: 300,
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.text, style: body),
            const SizedBox(height: 12),
            const Text('Strengths', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
            for (final s in m.strengths) Text('• $s', style: body),
            const SizedBox(height: 8),
            const Text('Challenges', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
            for (final s in m.challenges) Text('• $s', style: body),
          ]),
        ),
      ),
    ];
  }
}

class _Ball extends StatelessWidget {
  const _Ball(this.n, {this.big = false});
  final int n;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 62.0 : 56.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(colors: [AppColors.wine, Color(0xFF3A0E1C)]),
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: Text('$n', style: TextStyle(color: AppColors.gold, fontSize: size * 0.38, fontWeight: FontWeight.w800)),
    );
  }
}
