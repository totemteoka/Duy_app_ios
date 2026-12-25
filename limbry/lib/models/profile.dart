import 'dart:math' as math;

enum Goal {
  lose('Lose fat', 'A gentle 15% below what you burn'),
  keep('Stay healthy', 'Eat about what you burn'),
  build('Build muscle', 'A small 10% extra');

  const Goal(this.label, this.about);
  final String label, about;
}

enum Activity {
  desk('Mostly sitting', 1.2), light('On my feet a bit', 1.375), active('Active most days', 1.55), hard('Hard training or physical job', 1.725);

  const Activity(this.label, this.factor);
  final String label;
  final double factor;
}

enum Sex { unset, female, male }

/// Các nhóm phần ăn, đo bằng bàn tay của chính người dùng.
enum Portion {
  protein('Protein', 'palms', 'Fish, chicken, eggs, tofu, beans'),
  veg('Vegetables', 'fists', 'Fresh, steamed, in soup'),
  carbs('Grains & starch', 'cupped hands', 'Rice, noodles, bread, potato, oats'),
  fruit('Fruit', 'fists', 'Whole fruit rather than juice'),
  fat('Healthy fat', 'thumbs', 'Nuts, olive oil, avocado');

  const Portion(this.label, this.unit, this.examples);
  final String label, unit, examples;
}

class Targets {
  const Targets(this.kcal, this.proteinG, this.cups, this.portions, this.note);
  final int kcal, proteinG, cups;
  final Map<Portion, int> portions;
  final String? note;
}

class Profile {
  Profile({this.sex = Sex.unset, this.age = 30, this.cm = 168, this.kg = 65, this.goal = Goal.keep, this.activity = Activity.light, this.metric = true, this.veg = false, this.weekly = 3, this.job});
  Sex sex;
  int age;
  double cm, kg;
  Goal goal;
  Activity activity;
  bool metric, veg;

  /// Số buổi tập mỗi tuần muốn đạt.
  int weekly;

  /// Mã nghề trong jobs.dart, null là chưa chọn.
  String? job;

  bool get minor => age < 18;
  double get bmi => kg / math.pow(cm / 100, 2);

  /// Mifflin-St Jeor. Không chọn giới tính thì lấy giá trị ở giữa.
  double get bmr => 10 * kg + 6.25 * cm - 5 * age + switch (sex) { Sex.male => 5, Sex.female => -161, Sex.unset => -78 };

  /// Dưới 18 tuổi thì không đưa con số calo, chỉ gợi ý phần ăn cân bằng.
  Targets? targets() {
    if (minor) return null;
    final thin = bmi < 18.5;
    final aim = thin && goal == Goal.lose ? Goal.keep : goal;
    final burn = bmr * activity.factor;
    final floor = switch (sex) { Sex.male => 1500.0, Sex.female => 1200.0, Sex.unset => 1350.0 };
    final raw = burn * switch (aim) { Goal.lose => .85, Goal.keep => 1.0, Goal.build => 1.1 };
    final kcal = math.max(floor, raw);
    // Đạm tính theo cân nặng, nhưng không tăng mãi khi thừa cân.
    final ref = math.min(kg, 27 * math.pow(cm / 100, 2).toDouble());
    final protein = ref * (aim == Goal.keep ? 1.2 : 1.6);
    final palms = (protein * .8 / 22).round().clamp(2, 8);
    final carbs = (kcal * .4 / 120).round().clamp(3, 12);
    final fat = (kcal * .15 / 95).round().clamp(2, 6);
    return Targets(
      (kcal / 50).round() * 50,
      protein.round(),
      (kg * 32 / 250).round().clamp(6, 12),
      {Portion.protein: palms, Portion.veg: 4, Portion.carbs: carbs, Portion.fruit: 2, Portion.fat: fat},
      thin && goal == Goal.lose
          ? 'Your weight is already low for your height, so we suggest staying where you are. A doctor can tell you more.'
          : raw < floor
              ? 'We do not go lower than this. Eating less than that needs a doctor\'s guidance.'
              : null,
    );
  }

  String weight(double kg) => metric ? '${_trim(kg)} kg' : '${_trim(kg * 2.20462)} lb';
  static String _trim(double v) => v.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');

  Map<String, dynamic> toJson() => {
        'sex': sex.name, 'age': age, 'cm': cm, 'kg': kg, 'goal': goal.name, 'act': activity.name, 'metric': metric, 'veg': veg, 'weekly': weekly, 'job': job,
      };

  static Profile fromJson(Map<String, dynamic> j) => Profile(
        sex: Sex.values.asNameMap()[j['sex']] ?? Sex.unset,
        age: (j['age'] as num?)?.toInt() ?? 30,
        cm: (j['cm'] as num?)?.toDouble() ?? 168,
        kg: (j['kg'] as num?)?.toDouble() ?? 65,
        goal: Goal.values.asNameMap()[j['goal']] ?? Goal.keep,
        activity: Activity.values.asNameMap()[j['act']] ?? Activity.light,
        metric: j['metric'] != false,
        veg: j['veg'] == true,
        weekly: ((j['weekly'] as num?)?.toInt() ?? 3).clamp(1, 7),
        job: j['job'] as String?,
      );
}
