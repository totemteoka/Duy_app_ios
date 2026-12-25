import 'package:material_ui/material_ui.dart';

import '../models/profile.dart';
import '../theme.dart';
import 'figure.dart';

/// Thanh trượt có nút cộng trừ để chỉnh đúng từng đơn vị.
class NumberRow extends StatelessWidget {
  const NumberRow({super.key, required this.label, required this.text, required this.value, required this.min, required this.max, required this.step, required this.onChanged});
  final String label, text;
  final double value, min, max, step;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    void set(double v) => onChanged(((v / step).round() * step).clamp(min, max).toDouble());
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
          Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        ]),
        Row(children: [
          IconButton(tooltip: 'Less, $label', onPressed: value <= min ? null : () => set(value - step), icon: const Icon(Icons.remove_circle_outline)),
          Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, label: text, semanticFormatterCallback: (_) => '$label $text', onChanged: set)),
          IconButton(tooltip: 'More, $label', onPressed: value >= max ? null : () => set(value + step), icon: const Icon(Icons.add_circle_outline)),
        ]),
      ]),
    );
  }
}

/// Chọn một trong nhiều.
class Choices<T> extends StatelessWidget {
  const Choices({super.key, required this.items, required this.value, required this.label, required this.onChanged});
  final List<T> items;
  final T value;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final i in items) ChoiceChip(label: Text(label(i)), selected: i == value, onSelected: (_) => onChanged(i)),
      ]);
}

const _head = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);

class BodyForm extends StatelessWidget {
  const BodyForm(this.p, this.onChanged, {super.key});
  final Profile p;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    void set(VoidCallback f) {
      f();
      onChanged();
    }

    final inches = (p.cm / 2.54).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Choices(items: const [true, false], value: p.metric, label: (v) => v ? 'cm, kg' : 'ft, lb', onChanged: (v) => set(() => p.metric = v)),
      const SizedBox(height: 14),
      NumberRow(label: 'Age', text: '${p.age}', value: p.age.toDouble(), min: 13, max: 95, step: 1, onChanged: (v) => set(() => p.age = v.round())),
      NumberRow(
          label: 'Height', text: p.metric ? '${p.cm.round()} cm' : '${inches ~/ 12} ft ${inches % 12} in',
          value: p.cm, min: 130, max: 215, step: p.metric ? 1 : 2.54, onChanged: (v) => set(() => p.cm = v)),
      NumberRow(
          label: 'Weight', text: p.weight(p.kg),
          value: p.kg, min: 30, max: 200, step: p.metric ? .5 : .45359237, onChanged: (v) => set(() => p.kg = v)),
      const Text('Sex, used only for the energy formula', style: _head),
      const SizedBox(height: 8),
      Choices(items: Sex.values, value: p.sex, label: (s) => switch (s) { Sex.unset => 'Rather not say', Sex.female => 'Female', Sex.male => 'Male' }, onChanged: (v) => set(() => p.sex = v)),
    ]);
  }
}

class GoalForm extends StatelessWidget {
  const GoalForm(this.p, this.onChanged, {super.key});
  final Profile p;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    void set(VoidCallback f) {
      f();
      onChanged();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Main goal', style: _head),
      const SizedBox(height: 8),
      // Dưới 18 tuổi không gợi ý giảm cân.
      Choices(items: [for (final g in Goal.values) if (!p.minor || g != Goal.lose) g], value: p.goal, label: (g) => g.label, onChanged: (v) => set(() => p.goal = v)),
      const SizedBox(height: 18),
      const Text('A usual day', style: _head),
      const SizedBox(height: 8),
      Choices(items: Activity.values, value: p.activity, label: (a) => a.label, onChanged: (v) => set(() => p.activity = v)),
      const SizedBox(height: 18),
      const Text('Training days a week', style: _head),
      const SizedBox(height: 8),
      Choices(items: const [2, 3, 4, 5, 6], value: p.weekly, label: (n) => '$n', onChanged: (v) => set(() => p.weekly = v)),
      const SizedBox(height: 8),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Vegetarian meals only'), value: p.veg, onChanged: (v) => set(() => p.veg = v)),
    ]);
  }
}

/// Chọn ngoại hình nhân vật.
class LookForm extends StatelessWidget {
  const LookForm(this.look, this.onChanged, {super.key});
  final Look look;
  final ValueChanged<Look> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget dots(String name, List<Color> colors, int on, ValueChanged<int> pick) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Wrap(spacing: 1, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(width: 50, child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
            for (final (i, c) in colors.indexed)
              Semantics(
                button: true,
                selected: i == on,
                label: '$name ${i + 1}',
                child: InkResponse(
                  onTap: () => pick(i),
                  radius: 24,
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Container(
                      width: 34, height: 34,
                      decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: AppColors.ink, width: i == on ? 4 : 1.5)),
                      child: i == on ? Icon(Icons.check, size: 18, color: c.computeLuminance() > .4 ? AppColors.ink : Colors.white) : null,
                    ),
                  ),
                ),
              ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Choices(items: [for (var i = 0; i < Look.hairNames.length; i++) i], value: look.hair, label: (i) => Look.hairNames[i], onChanged: (i) => onChanged(look.copyWith(hair: i))),
      const SizedBox(height: 10),
      dots('Hair', Look.hairColors, look.hairColor, (i) => onChanged(look.copyWith(hairColor: i))),
      dots('Skin', Look.skins, look.skin, (i) => onChanged(look.copyWith(skin: i))),
      dots('Shirt', Look.shirts, look.shirt, (i) => onChanged(look.copyWith(shirt: i))),
    ]);
  }
}
