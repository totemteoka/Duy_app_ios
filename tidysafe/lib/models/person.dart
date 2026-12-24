/// Một liên hệ trong danh bạ.
class Person {
  const Person({
    required this.id,
    this.name = '',
    this.org = '',
    this.phones = const [],
    this.emails = const [],
    this.hasPhoto = false,
  });

  factory Person.fromMap(Map<Object?, Object?> m) => Person(
        id: m['id']! as String,
        name: (m['name'] as String? ?? '').trim(),
        org: (m['org'] as String? ?? '').trim(),
        phones: (m['phones'] as List? ?? []).cast<String>(),
        emails: (m['emails'] as List? ?? []).cast<String>(),
        hasPhoto: m['photo'] as bool? ?? false,
      );

  final String id, name, org;
  final List<String> phones, emails;
  final bool hasPhoto;

  String get title => [name, org, ...phones, ...emails].firstWhere((s) => s.isNotEmpty, orElse: () => 'No name');
  String get detail => [...phones, ...emails].where((s) => s != title).join(' · ');
  bool get noName => name.isEmpty && org.isEmpty;
  bool get noReach => phones.isEmpty && emails.isEmpty;
  int get weight => phones.length + emails.length + (hasPhoto ? 1 : 0) + (org.isEmpty ? 0 : 1) + (name.isEmpty ? 0 : 2);
}

/// 9 số cuối, để +84 912 345 678 và 0912 345 678 là một. Số ngắn (tổng đài) phải khớp hẳn.
String phoneKey(String s) {
  final d = s.replaceAll(RegExp(r'\D'), '');
  return d.length > 9 ? d.substring(d.length - 9) : d;
}

String _nameKey(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

class PersonGroup {
  PersonGroup(List<Person> all, this.reason) : people = [...all]..sort((a, b) => b.weight.compareTo(a.weight));
  final List<Person> people;
  final String reason;

  Person get keep => people.first;

  /// Cùng tên (hoặc một bên chưa có tên) thì gộp hàng loạt được. Khác tên có thể là hai người
  /// dùng chung số, nên chỉ gộp khi người dùng bấm từng nhóm.
  bool get sameName => {for (final p in people) if (p.name.isNotEmpty) _nameKey(p.name)}.length <= 1;

  List<String> get phones {
    final seen = <String>{};
    return [for (final p in people) for (final t in p.phones) if (seen.add(phoneKey(t))) t];
  }

  List<String> get emails {
    final seen = <String>{};
    return [for (final p in people) for (final t in p.emails) if (seen.add(t.toLowerCase())) t];
  }
}

/// Nhóm trùng số hoặc email trước, rồi tới trùng cả họ tên.
List<PersonGroup> findSamePeople(List<Person> all) {
  final up = List.generate(all.length, (i) => i);
  int root(int i) {
    while (up[i] != i) {
      i = up[i] = up[up[i]];
    }
    return i;
  }

  final first = <String, int>{};
  void link(String key, int i) => up[root(i)] = root(first.putIfAbsent(key, () => i));
  for (final (i, p) in all.indexed) {
    for (final t in p.phones) {
      final k = phoneKey(t);
      if (k.length >= 5) link('p$k', i);
    }
    for (final e in p.emails) {
      if (e.trim().isNotEmpty) link('e${e.trim().toLowerCase()}', i);
    }
  }
  List<List<Person>> collect() {
    final by = <int, List<Person>>{};
    for (var i = 0; i < all.length; i++) {
      (by[root(i)] ??= []).add(all[i]);
    }
    return [for (final g in by.values) if (g.length > 1) g];
  }

  final out = [for (final g in collect()) PersonGroup(g, 'Same phone or email')];
  final used = {for (final g in out) for (final p in g.people) p.id};
  final names = <String, List<Person>>{};
  for (final p in all) {
    if (!used.contains(p.id) && p.name.isNotEmpty) (names[_nameKey(p.name)] ??= []).add(p);
  }
  return [...out, for (final g in names.values) if (g.length > 1) PersonGroup(g, 'Same name')];
}
