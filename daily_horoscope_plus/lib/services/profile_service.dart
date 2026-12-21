import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/signs.dart';

/// Một người thân/người yêu mà người dùng muốn xem tử vi cùng.
class Person {
  const Person({required this.id, required this.name, required this.birthday, this.relation = 'Friend'});

  final String id;
  final String name;
  final DateTime birthday;
  final String relation;

  ZodiacSign get sign => signForDate(birthday);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'birthday': birthday.toIso8601String(), 'relation': relation};

  static Person? fromJson(Map<String, dynamic> j) {
    final b = DateTime.tryParse('${j['birthday']}');
    if (b == null) return null;
    return Person(
      id: '${j['id']}',
      name: '${j['name']}',
      birthday: b,
      relation: '${j['relation'] ?? 'Friend'}',
    );
  }
}

const relations = ['Partner', 'Crush', 'Friend', 'Family', 'Colleague'];

/// Hồ sơ người dùng: tên, ngày sinh, danh sách người thân. Lưu trên máy.
class ProfileService extends ChangeNotifier {
  static const freePeopleLimit = 1;

  bool onboarded = false;
  String name = '';
  DateTime? birthday;

  /// Giờ sinh tính bằng phút từ 0:00 (không bắt buộc, dùng cho cung Mặt trăng).
  int? birthMinutes;

  /// Cung người dùng chọn tay khi chưa nhập ngày sinh.
  int? manualSign;
  List<Person> people = [];

  ZodiacSign? get sign {
    if (birthday != null) return signForDate(birthday!);
    if (manualSign != null) return zodiacSigns[manualSign!];
    return null;
  }

  late SharedPreferences _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    onboarded = _prefs.getBool('onboarded') ?? false;
    name = _prefs.getString('name') ?? '';
    birthday = DateTime.tryParse(_prefs.getString('birthday') ?? '');
    manualSign = _prefs.getInt('manualSign');
    birthMinutes = _prefs.getInt('birthMinutes');
    try {
      final raw = jsonDecode(_prefs.getString('people') ?? '[]') as List;
      people = [
        for (final e in raw)
          if (Person.fromJson(Map<String, dynamic>.from(e as Map)) case final p?) p,
      ];
    } catch (_) {
      people = [];
    }
  }

  Future<void> saveProfile({required String name, DateTime? birthday, int? manualSign, int? birthMinutes}) async {
    this.birthMinutes = birthday == null ? null : birthMinutes;
    if (this.birthMinutes == null) {
      await _prefs.remove('birthMinutes');
    } else {
      await _prefs.setInt('birthMinutes', this.birthMinutes!);
    }
    this.name = name.trim();
    this.birthday = birthday;
    this.manualSign = birthday == null ? manualSign : null;
    onboarded = true;
    await _prefs.setBool('onboarded', true);
    await _prefs.setString('name', this.name);
    if (birthday == null) {
      await _prefs.remove('birthday');
    } else {
      await _prefs.setString('birthday', birthday.toIso8601String());
    }
    if (this.manualSign == null) {
      await _prefs.remove('manualSign');
    } else {
      await _prefs.setInt('manualSign', this.manualSign!);
    }
    notifyListeners();
  }

  Future<void> upsertPerson(Person p) async {
    final i = people.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      people[i] = p;
    } else {
      people.add(p);
    }
    await _savePeople();
  }

  Future<void> removePerson(String id) async {
    people.removeWhere((e) => e.id == id);
    await _savePeople();
  }

  Future<void> _savePeople() async {
    await _prefs.setString('people', jsonEncode([for (final p in people) p.toJson()]));
    notifyListeners();
  }

  /// Xóa toàn bộ dữ liệu trên máy (Settings › Reset).
  Future<void> reset() async {
    await _prefs.clear();
    onboarded = false;
    name = '';
    birthday = null;
    birthMinutes = null;
    manualSign = null;
    people = [];
    notifyListeners();
  }
}
