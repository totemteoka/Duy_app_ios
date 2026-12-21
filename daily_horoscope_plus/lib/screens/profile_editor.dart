import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

String formatBirthday(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${m[d.month - 1]} ${d.day}, ${d.year}';
}

Future<DateTime?> pickBirthday(BuildContext context, DateTime? initial) => showDatePicker(
      context: context,
      initialDate: initial ?? DateTime(1995, 6, 15),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Your date of birth',
    );

InputDecoration _field(String label, IconData icon) => InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.goldDeep),
      filled: true,
      fillColor: Colors.black.withValues(alpha: 0.25),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );

/// Biểu mẫu tên + ngày sinh của người dùng (màn chào và Settings).
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.submitLabel, this.onSaved});
  final String submitLabel;
  final VoidCallback? onSaved;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late final TextEditingController _name;
  DateTime? _birthday;
  int? _manualSign;
  int? _birthMinutes;

  @override
  void initState() {
    super.initState();
    final p = context.read<ProfileService>();
    _name = TextEditingController(text: p.name);
    _birthday = p.birthday;
    _manualSign = p.manualSign;
    _birthMinutes = p.birthMinutes;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  ZodiacSign? get _sign =>
      _birthday != null ? signForDate(_birthday!) : (_manualSign == null ? null : zodiacSigns[_manualSign!]);

  @override
  Widget build(BuildContext context) {
    final sign = _sign;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: _field('Your name (optional)', Icons.person_outline),
      ),
      const SizedBox(height: 12),
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final d = await pickBirthday(context, _birthday);
          if (d != null) setState(() => _birthday = d);
        },
        child: InputDecorator(
          decoration: _field('Date of birth', Icons.cake_outlined),
          child: Text(_birthday == null ? 'Tap to choose' : formatBirthday(_birthday!),
              style: TextStyle(color: _birthday == null ? AppColors.muted : AppColors.text, fontSize: 16)),
        ),
      ),
      if (_birthday != null) ...[
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final m = _birthMinutes ?? 12 * 60;
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
              helpText: 'Your birth time',
            );
            if (t != null) setState(() => _birthMinutes = t.hour * 60 + t.minute);
          },
          child: InputDecorator(
            decoration: _field('Birth time (optional)', Icons.schedule).copyWith(
              suffixIcon: _birthMinutes == null
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _birthMinutes = null),
                    ),
            ),
            child: Text(
                _birthMinutes == null
                    ? 'For your Moon sign'
                    : TimeOfDay(hour: _birthMinutes! ~/ 60, minute: _birthMinutes! % 60).format(context),
                style: TextStyle(color: _birthMinutes == null ? AppColors.muted : AppColors.text, fontSize: 16)),
          ),
        ),
      ],
      if (_birthday == null) ...[
        const SizedBox(height: 14),
        const Text('Or pick your sign:', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in zodiacSigns)
            ChoiceChip(
              label: Text(s.name),
              selected: _manualSign == s.index,
              onSelected: (_) => setState(() => _manualSign = s.index),
            ),
        ]),
      ],
      if (sign != null) ...[
        const SizedBox(height: 16),
        Panel(
          child: Row(children: [
            SignBadge(sign, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('You are ${sign.name}',
                    style: const TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w700)),
                Text('${sign.dates} · ${sign.element.label} sign · ${sign.planet}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ]),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 20),
      SizedBox(
        height: 52,
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
          onPressed: () async {
            await context
                .read<ProfileService>()
                .saveProfile(
                    name: _name.text, birthday: _birthday, manualSign: _manualSign, birthMinutes: _birthMinutes);
            widget.onSaved?.call();
          },
          child: Text(widget.submitLabel, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ),
      ),
    ]);
  }
}

/// Thêm/sửa một người thân. Trả về true nếu đã lưu.
Future<bool?> editPerson(BuildContext context, {Person? person}) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgTop,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _PersonSheet(person: person),
    );

class _PersonSheet extends StatefulWidget {
  const _PersonSheet({this.person});
  final Person? person;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.person?.name ?? '');
  late DateTime? _birthday = widget.person?.birthday;
  late String _relation = widget.person?.relation ?? 'Partner';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _name.text.trim().isNotEmpty && _birthday != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.person == null ? 'Add a loved one' : 'Edit',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.gold, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          autofocus: widget.person == null,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: _field('Name', Icons.person_outline),
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final d = await pickBirthday(context, _birthday);
            if (d != null) setState(() => _birthday = d);
          },
          child: InputDecorator(
            decoration: _field('Date of birth', Icons.cake_outlined),
            child: Text(
                _birthday == null
                    ? 'Tap to choose'
                    : '${formatBirthday(_birthday!)} · ${signForDate(_birthday!).name}',
                style: TextStyle(color: _birthday == null ? AppColors.muted : AppColors.text, fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in relations)
            ChoiceChip(label: Text(r), selected: _relation == r, onSelected: (_) => setState(() => _relation = r)),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          if (widget.person != null)
            TextButton.icon(
              onPressed: () async {
                await context.read<ProfileService>().removePerson(widget.person!.id);
                if (context.mounted) Navigator.pop(context, true);
              },
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              label: const Text('Remove', style: TextStyle(color: Colors.redAccent)),
            ),
          const Spacer(),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
            onPressed: !valid
                ? null
                : () async {
                    await context.read<ProfileService>().upsertPerson(Person(
                          id: widget.person?.id ?? '${DateTime.now().microsecondsSinceEpoch}',
                          name: _name.text.trim(),
                          birthday: _birthday!,
                          relation: _relation,
                        ));
                    if (context.mounted) Navigator.pop(context, true);
                  },
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ]),
      ]),
    );
  }
}
