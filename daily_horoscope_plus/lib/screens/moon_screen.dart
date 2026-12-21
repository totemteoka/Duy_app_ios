import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/astro.dart';
import '../services/content_repository.dart';
import '../services/horoscope_engine.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/common.dart';

String _dayMonth(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${m[d.month - 1]} ${d.day}';
}

/// Vẽ hình Mặt trăng theo pha (góc Mặt trăng - Mặt trời).
class MoonDisc extends StatelessWidget {
  const MoonDisc({super.key, required this.elongation, this.size = 120});
  final double elongation;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MoonPainter(elongation));
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.elong);
  final double elong;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r * 1.08, Paint()..color = AppColors.gold.withValues(alpha: 0.08));
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF2A2420));

    // Phần sáng: nửa đĩa + một elip có bề rộng r*cos(góc).
    final phase = elong * math.pi / 180;
    final waxing = elong < 180;
    final k = math.cos(phase); // 1 = trăng non, -1 = trăng tròn
    final lit = Path();
    final rect = Rect.fromCircle(center: c, radius: r);
    // Nửa sáng: bên phải khi trăng đầu tháng, bên trái khi cuối tháng (bắc bán cầu).
    lit
      ..addArc(rect, waxing ? -math.pi / 2 : math.pi / 2, math.pi)
      ..close();
    final ellipse = Rect.fromCenter(center: c, width: 2 * r * k.abs(), height: 2 * r);
    final term = Path()..addOval(ellipse);
    final shape = k > 0
        ? Path.combine(PathOperation.difference, lit, term)
        : Path.combine(PathOperation.union, lit, term);
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    canvas.drawPath(
      shape,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFFFFF4DA), Color(0xFFE9CF98)], center: Alignment(-0.2, -0.3))
            .createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.elong != elong;
}

class MoonScreen extends StatelessWidget {
  const MoonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final content = Content.instance;
    final elong = Astro.elongation(now);
    final phase = Astro.phaseIndex(now);
    final illum = (Astro.illumination(now) * 100).round();
    final sign = zodiacSigns[Astro.moonSign(now)];
    final nextFull = Astro.nextFullMoon(now).toLocal();
    final nextNew = Astro.nextNewMoon(now).toLocal();
    final info = content.moonPhases.length == 8 ? content.moonPhases[phase] : null;
    final transit = content.moonTransits.length == 12 ? content.moonTransits[sign.index] : null;
    final profile = context.watch<ProfileService>();

    return Scaffold(
      appBar: AppBar(title: const Text('Moon')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: adaptiveMaxWidth(context)),
          child: AdaptiveListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            Panel(
              child: Column(children: [
                MoonDisc(elongation: elong, size: 130),
                const SizedBox(height: 12),
                Text(moonPhaseNames[phase],
                    style: const TextStyle(color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.w700)),
                Text('$illum% illuminated · Moon in ${sign.name}', style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: LuckyChip(label: 'Next full moon', value: _dayMonth(nextFull), icon: Icons.circle)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: LuckyChip(label: 'Next new moon', value: _dayMonth(nextNew), icon: Icons.circle_outlined)),
                ]),
              ]),
            ),
            if (info != null) ...[
              const SectionTitle('Energy of this phase'),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(info.meaning, style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
                  const SizedBox(height: 12),
                  _List('Good time to', info.todo, Icons.check_circle_outline),
                  const SizedBox(height: 8),
                  _List('Better to avoid', info.avoid, Icons.do_not_disturb_on_outlined),
                ]),
              ),
            ],
            if (transit != null) ...[
              SectionTitle('Moon in ${sign.name} today'),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(transit.text, style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
                  const SizedBox(height: 10),
                  _List('Good for', transit.goodFor, Icons.auto_awesome),
                ]),
              ),
            ],
            const ColumnBreak(),
            const SectionTitle('Your moon sign', trailing: ProBadge()),
            ProGate(
              reason: 'Discover your Moon sign with PRO',
              child: _MyMoonSign(birthday: profile.birthday, birthMinutes: profile.birthMinutes),
            ),
            if (info != null) ...[
              const SectionTitle('Moon ritual', trailing: ProBadge()),
              ProGate(
                reason: 'Unlock moon rituals with PRO',
                previewHeight: 180,
                child: Panel(
                  child: Text(info.ritual, style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
                ),
              ),
            ],
            const SectionTitle('Moon calendar · next 30 days', trailing: ProBadge()),
            ProGate(reason: 'See the 30-day moon calendar with PRO', child: _MoonCalendar(from: now)),
          ]),
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List(this.title, this.items, this.icon);
  final String title;
  final List<String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 17, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(i, style: const TextStyle(color: AppColors.text))),
            ]),
          ),
      ]);
}

class _MyMoonSign extends StatelessWidget {
  const _MyMoonSign({required this.birthday, required this.birthMinutes});
  final DateTime? birthday;
  final int? birthMinutes;

  @override
  Widget build(BuildContext context) {
    final b = birthday;
    if (b == null) {
      return const Panel(
        child: Text('Add your date of birth in Settings › My profile to find your Moon sign.',
            style: TextStyle(color: AppColors.muted)),
      );
    }
    final minutes = birthMinutes ?? 12 * 60;
    final at = DateTime(b.year, b.month, b.day, minutes ~/ 60, minutes % 60);
    final idx = Astro.moonSign(at);
    // Trăng đi ~13°/ngày: nếu không biết giờ sinh, cung có thể khác khi gần ranh giới.
    final early = Astro.moonSign(DateTime(b.year, b.month, b.day, 0, 1));
    final late = Astro.moonSign(DateTime(b.year, b.month, b.day, 23, 59));
    final unsure = birthMinutes == null && (early != idx || late != idx);
    final s = zodiacSigns[idx];
    final info = Content.instance.moonSigns.length == 12 ? Content.instance.moonSigns[idx] : null;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SignBadge(s, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Text('Moon in ${s.name}',
                style: const TextStyle(color: AppColors.gold, fontSize: 20, fontWeight: FontWeight.w700)),
          ),
        ]),
        if (unsure)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                'The Moon changed signs on your birthday. Add your birth time in My profile for an exact result '
                '(it could also be ${zodiacSigns[early == idx ? late : early].name}).',
                style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
        if (info != null) ...[
          const SizedBox(height: 12),
          Text(info.summary, style: const TextStyle(color: AppColors.text, height: 1.45, fontSize: 15)),
          const SizedBox(height: 10),
          Text('What you need', style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
          Text(info.needs, style: const TextStyle(color: AppColors.text, height: 1.45)),
          const SizedBox(height: 10),
          Text('In love', style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
          Text(info.love, style: const TextStyle(color: AppColors.text, height: 1.45)),
          const SizedBox(height: 10),
          Text('Self-care', style: const TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700)),
          Text(info.selfCare, style: const TextStyle(color: AppColors.text, height: 1.45)),
        ],
      ]),
    );
  }
}

class _MoonCalendar extends StatelessWidget {
  const _MoonCalendar({required this.from});
  final DateTime from;

  @override
  Widget build(BuildContext context) {
    final start = DateTime(from.year, from.month, from.day, 12);
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Column(children: [
        for (var i = 0; i < 30; i++)
          Builder(builder: (_) {
            final d = start.add(Duration(days: i));
            final ph = Astro.phaseIndex(d);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 92, child: Text('${formatDate(d).split(',').first.substring(0, 3)}, ${_dayMonth(d)}',
                    style: const TextStyle(color: AppColors.text))),
                MoonDisc(elongation: Astro.elongation(d), size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(moonPhaseNames[ph], style: const TextStyle(color: AppColors.muted))),
                Text('in ${zodiacSigns[Astro.moonSign(d)].name}', style: const TextStyle(color: AppColors.goldDeep)),
              ]),
            );
          }),
      ]),
    );
  }
}
