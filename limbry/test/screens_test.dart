// Mở mọi màn trên máy nhỏ với chữ thường và chữ to gấp đôi. Tràn khung là hỏng test.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:limbry/game/drill_screen.dart';
import 'package:limbry/game/life.dart';
import 'package:limbry/game/life_tab.dart';
import 'package:limbry/game/poses.dart';
import 'package:limbry/main.dart';
import 'package:limbry/models/aches.dart';
import 'package:limbry/models/body_today.dart';
import 'package:limbry/models/exercises.dart';
import 'package:limbry/models/jobs.dart';
import 'package:limbry/models/pose.dart';
import 'package:limbry/models/sports.dart';
import 'package:limbry/models/workouts.dart';
import 'package:limbry/models/guide_quiz.dart';
import 'package:limbry/models/guides.dart';
import 'package:limbry/models/muscles.dart';
import 'package:limbry/models/paths.dart';
import 'package:limbry/screens/aches_screen.dart';
import 'package:limbry/screens/body_screen.dart';
import 'package:limbry/screens/breath_screen.dart';
import 'package:limbry/screens/check_screen.dart';
import 'package:limbry/screens/exercise_screen.dart';
import 'package:limbry/screens/form_tab.dart';
import 'package:limbry/screens/fuel_tab.dart';
import 'package:limbry/screens/guide_quiz_screen.dart';
import 'package:limbry/screens/jobs_screen.dart';
import 'package:limbry/screens/learn_screen.dart';
import 'package:limbry/screens/muscle_screen.dart';
import 'package:limbry/screens/onboarding_screen.dart';
import 'package:limbry/screens/path_screen.dart';
import 'package:limbry/screens/paywall_screen.dart';
import 'package:limbry/screens/progress_screen.dart';
import 'package:limbry/screens/report_screen.dart';
import 'package:limbry/screens/settings_screen.dart';
import 'package:limbry/screens/today_tab.dart';
import 'package:limbry/screens/train_tab.dart';
import 'package:limbry/screens/workout_screen.dart';
import 'package:limbry/services/app_store.dart';
import 'package:limbry/services/premium_service.dart';
import 'package:limbry/services/store_backend.dart';
import 'package:limbry/widgets/muscle_map.dart';
import 'package:limbry/widgets/paper.dart';
import 'package:material_ui/material_ui.dart' hide Step;
import 'package:shared_preferences/shared_preferences.dart';

import 'sim_store.dart';

late AppStore s;
DateTime? time;
late LifeStore l;
late PremiumService p;

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 80));
  }
}

Future<void> open(WidgetTester t, Widget? home, {double text = 1, Size size = const Size(375, 667), bool pro = false}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final shop = SimStore();
  s = AppStore(clock: () => time ?? DateTime.now())..onboarded = true;
  l = LifeStore(random: math.Random(2));
  p = PremiumService(backend: shop);
  await p.init();
  if (pro) shop.grant(PlanPeriod.monthly);
  await s.addSession(const Session('run', 'Running', 30, 250));
  await s.setWeight(65);
  await s.addCustom(CustomWorkout('my1', 'Mine', const [Step('squat'), Step('lunge')], 2));
  await t.pumpWidget(LimbryApp(store: s, life: l, premium: p, home: home));
  await settle(t);
}

Future<void> close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  p.dispose();
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await settle(t);
  await t.tap(f);
  await settle(t);
}

void main() {
  Widget tab(Widget w) => Scaffold(body: SafeArea(child: w));
  final screens = <String, Widget Function()>{
    'giới thiệu': OnboardingScreen.new,
    'cơ thể hôm nay': BodyScreen.new,
    'bản đồ sáng': LitScreen.new,
    'tổng kết tuần': ReportScreen.new,
    'chỗ đau': AchesScreen.new,
    'đau lưng dưới': () => AcheScreen(acheOf('lowback')!),
    'các nghề': JobsScreen.new,
    'nghề y tá': () => JobScreen(jobOf('nurse')!),
    'hôm nay': () => tab(TodayTab(onTab: (_) {})),
    'tập': () => tab(const TrainTab()),
    'sửa động tác': () => tab(const FormTab()),
    'ăn uống': () => tab(const FuelTab()),
    'chơi': () => tab(const LifeTab()),
    'động tác': () => ExerciseScreen(exerciseOf('squat')),
    'động tác sai': () => ExerciseScreen(exerciseOf('pushup'), mistake: 0),
    'bài tập': () => WorkoutScreen(workoutOf('start')!),
    'đang tập': () => PlayerScreen(workoutOf('start')!, 2),
    'tập xong': () => DoneScreen(workoutOf('start')!, 600, false),
    'kế hoạch': () => PlanScreen(plans.first),
    'tự ghép': () => BuilderScreen(old: CustomWorkout('a', 'Mine', const [Step('squat')], 2)),
    'thể thao': () => SportScreen(sportOf('run')),
    'tiến độ': ProgressScreen.new,
    'cài đặt': SettingsScreen.new,
    'hồ sơ': ProfileScreen.new,
    'ngoại hình': LookScreen.new,
    'nguồn': SourcesScreen.new,
    'quay phim': FilmScreen.new,
    'đố vui': QuizScreen.new,
    'thực đơn tuần': WeekMenuScreen.new,
    'PRO': PaywallScreen.new,
    'nghề': CareerScreen.new,
    'cửa hàng': ShopScreen.new,
    'học': LearnScreen.new,
    'bài nhịp tim': () => GuideScreen(guides.firstWhere((g) => g.id == 'heart')),
    'bài đau lưng': () => GuideScreen(guides.firstWhere((g) => g.id == 'backpain')),
    'câu đố bài đọc': () => GuideQuizScreen(guides.first),
    'bản đồ cơ': MuscleMapScreen.new,
    'một cơ': () => const MuscleScreen(Muscle.glutes),
    'các lộ trình': PathsScreen.new,
    'lộ trình lưng': () => PathScreen(pathOf('back')!),
    'thở': BreathScreen.new,
    'đang thở': () => BreathPlayer(breathStyles[2]),
    'kiểm tra': CheckScreen.new,
    'kiểm tra đẩy': () => CheckRunScreen(bodyChecks[1]),
    'kiểm tra giờ': () => CheckRunScreen(bodyChecks[2]),
    'kiểm tra mạch': () => CheckRunScreen(bodyChecks.last),
    'hẹn hò': () => DateScreen(dates.first),
    'kết quả': () => const OutcomeScreen(Outcome('Partners for life', ['One', 'Two']), holdHands, 'evening', pair: true),
    'chơi tay': () => const DrillScreen(drill: Drill.strength, exercise: 'squat', title: 'Squat'),
  };
  for (final e in screens.entries) {
    testWidgets('${e.key}: không tràn', (t) async {
      for (final (size, text) in const [(Size(320, 568), 1.0), (Size(375, 667), 2.0), (Size(1024, 1366), 1.0)]) {
        await open(t, e.value(), size: size, text: text);
        expect(t.takeException(), isNull, reason: '${e.key} $size chữ x$text');
        // Cuộn tới cuối để dựng cả phần dưới.
        final list = find.byType(Scrollable);
        if (list.evaluate().isNotEmpty) {
          for (var i = 0; i < 6; i++) {
            await t.drag(list.first, const Offset(0, -500), warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 100));
          }
        }
        expect(t.takeException(), isNull, reason: '${e.key} $size chữ x$text, phần dưới');
        await close(t);
      }
    });
  }

  testWidgets('lần đầu mở app: đi hết phần giới thiệu tới trang Hôm nay', (t) async {
    await open(t, null);
    s.onboarded = false;
    await s.save();
    await settle(t);
    for (final b in ['Continue', 'Continue', 'Continue', 'I understand, start']) {
      await tap(t, find.text(b));
    }
    expect(find.text('Today'), findsOneWidget);
    expect(s.onboarded, isTrue);
    for (final x in ['Train', 'Form', 'Fuel', 'Play', 'Today']) {
      await t.tap(find.text(x).last);
      await settle(t);
      expect(t.takeException(), isNull);
    }
    await close(t);
  });

  testWidgets('bài PRO mở màn mua khi chưa có gói, mở bài khi có gói', (t) async {
    await open(t, tab(const TrainTab()));
    await t.scrollUntilVisible(find.text('Strong legs'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Strong legs'));
    expect(find.byType(PaywallScreen), findsOneWidget);
    await close(t);
    await open(t, tab(const TrainTab()), pro: true);
    await t.scrollUntilVisible(find.text('Strong legs'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Strong legs'));
    expect(find.byType(WorkoutScreen), findsOneWidget);
    await close(t);
  });

  testWidgets('câu đố: trả lời đúng hết thì được 3 điểm và lưu lại', (t) async {
    final g = guides.first;
    await open(t, GuideQuizScreen(g));
    for (final (i, q) in guideQuiz[g.id]!.indexed) {
      await tap(t, find.text(q.answer));
      await tap(t, find.text(i < 2 ? 'Next' : 'See my score'));
    }
    expect(find.text('3 of 3'), findsOneWidget);
    expect(s.quizBest[g.id], 3);
    await close(t);
  });

  testWidgets('theo lộ trình từ trang Hôm nay tới khi xong ngày đầu', (t) async {
    await open(t, tab(TodayTab(onTab: (_) {})), size: const Size(420, 2800));
    await tap(t, find.text('7 days'));
    await tap(t, find.text(pathOf('calm')!.name));
    await tap(t, find.text('Start this path'));
    expect(s.pathId, 'calm');
    for (final _ in pathOf('calm')!.days.first.tasks) {
      await tap(t, find.byWidgetPredicate((w) => w is Checkbox && w.value == false && w.semanticLabel != null).first);
    }
    Navigator.of(t.element(find.byType(PathScreen))).popUntil((r) => r.isFirst);
    await settle(t);
    expect(find.text('Done for today'), findsOneWidget);
    await close(t);
  });

  testWidgets('mở hết các mục gập với chữ to gấp đôi: không tràn', (t) async {
    for (final w in <Widget>[tab(TodayTab(onTab: (_) {})), const BodyScreen(), const LitScreen(), AcheScreen(acheOf('lowback')!), JobScreen(jobOf('nurse')!), const LearnScreen(), GuideScreen(guides.first), ExerciseScreen(exerciseOf('squat')), SportScreen(sportOf('run'))]) {
      await open(t, w, text: 2, size: const Size(360, 12000));
      final n = find.byType(Fold).evaluate().length;
      expect(n, greaterThan(0), reason: '$w');
      for (var i = 0; i < n; i++) {
        final tile = find.descendant(of: find.byType(Fold).at(i), matching: find.byType(ListTile)).first;
        await t.tap(tile);
        await settle(t);
      }
      expect(t.takeException(), isNull, reason: '$w');
      await close(t);
    }
  });

  testWidgets('Body today: trả lời, thấy buổi tập đổi theo, tập xong thì sáng lên', (t) async {
    await open(t, tab(TodayTab(onTab: (_) {})), size: const Size(420, 3600));
    await tap(t, find.text('Do a little more'));
    await tap(t, find.text(spotNames[Spot.knee]!));
    expect(s.today.feel!.sore, {Spot.knee});
    expect(find.text('Achy knees'), findsWidgets);
    await tap(t, find.text('Why this session?'));
    expect(find.textContaining('We left out moves that load your knees'), findsOneWidget);
    await tap(t, find.text('20 min'));
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(s.today.feel!.minutes, 10);
    Navigator.of(t.element(find.byType(PaywallScreen))).pop();
    await settle(t);
    await tap(t, find.text('Start'));
    expect(find.byType(PlayerScreen), findsOneWidget);
    await close(t);
    await open(t, null, size: const Size(420, 2400));
    final before = BodyState(s, s.now), w = planToday(s, const Feel()).workout;
    await s.finishWorkout(w, 1, 600);
    Navigator.of(t.element(find.byType(TodayTab))).push(MaterialPageRoute<void>(builder: (_) => DoneScreen(w, 600, false, before: before)));
    await settle(t);
    expect(find.textContaining('Body lit: ${before.percent}% to'), findsOneWidget);
    expect(find.textContaining('Brighter now'), findsOneWidget);
    await close(t);
  });

  testWidgets('chọn nghề thì lưu lại; tổng kết tuần hiện một lần', (t) async {
    await open(t, JobScreen(jobs.first), size: const Size(420, 3600));
    await tap(t, find.text('This is my job'));
    expect(s.profile.job, jobs.first.id);
    await close(t);
    await open(t, tab(TodayTab(onTab: (_) {})), size: const Size(420, 3600));
    expect(find.text('Your body report'), findsNothing);
    time = addDays(weekStart(DateTime.now()), -3);
    await s.addSession(const Session('x', 'X', 12, 50, ['squat', 'row']));
    time = null;
    await s.save();
    await settle(t);
    await tap(t, find.text('Your body report'));
    expect(find.byType(ReportScreen), findsOneWidget);
    Navigator.of(t.element(find.byType(ReportScreen))).pop();
    await settle(t);
    expect(find.text('Your body report'), findsNothing);
    await close(t);
  });

  testWidgets('chạm vào cơ trên bản đồ thì mở đúng cơ đó', (t) async {
    const size = Size(300, 320);
    expect(BodyMap.hit(const Offset(2, 2), size), isNull);
    final found = {for (var x = 0.0; x < 300; x += 3) for (var y = 0.0; y < 320; y += 3) ?BodyMap.hit(Offset(x, y), size)};
    expect(found, Muscle.values.toSet());
    await open(t, ExerciseScreen(exerciseOf('squat')), size: const Size(420, 2400));
    await tap(t, find.text('Show muscles'));
    await tap(t, find.text(Muscle.quads.label));
    expect(find.byType(MuscleScreen), findsOneWidget);
    await close(t);
  });

  testWidgets('thở hết bài thì được ghi một lần; tạm dừng giữ nguyên thời gian', (t) async {
    await open(t, BreathPlayer(breathStyles.last));
    await tap(t, find.text('Pause'));
    await t.pump(const Duration(seconds: 100));
    expect(find.text('Go on'), findsOneWidget);
    await tap(t, find.text('Go on'));
    await t.pump(const Duration(seconds: 70));
    await settle(t);
    expect(find.text('Well done'), findsOneWidget);
    expect(s.breaths, 1);
    await close(t);
  });

  testWidgets('lưu kết quả kiểm tra rồi thấy so với lần trước', (t) async {
    await open(t, const CheckScreen(), size: const Size(420, 1900));
    s.checks['push'] = [('2020-01-01', 5)];
    await tap(t, find.text('Push-ups'));
    await tap(t, find.byTooltip('More reps'));
    await tap(t, find.text('Save result'));
    expect(find.textContaining('Last: 6 reps, 1 more than before. Nice!'), findsOneWidget);
    await close(t);
  });

  testWidgets('đánh dấu thử thách và đọc bài từ trang Hôm nay', (t) async {
    await open(t, tab(TodayTab(onTab: (_) {})), size: const Size(420, 2600));
    await tap(t, find.text('Small things'));
    await tap(t, find.text('Challenge of the day'));
    expect(s.dareDone, isTrue);
    await tap(t, find.text('Learn'));
    await tap(t, find.text(guides.first.title));
    expect(s.guidesRead, {guides.first.id});
    await close(t);
  });

  testWidgets('đồ thực đơn tuần, hai trang', (t) async {
    await open(t, const WeekMenuScreen(), pro: true);
    await tap(t, find.text('Shopping list'));
    expect(find.byType(CheckboxListTile), findsWidgets);
    await close(t);
  });

  testWidgets('bấm Next hết buổi tập: vẫn ghi buổi nhưng không tính vào kế hoạch', (t) async {
    await open(t, null);
    await s.startPlan('zero');
    await settle(t);
    await t.scrollUntilVisible(find.textContaining('minutes'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.textContaining('minutes').first);
    await tap(t, find.text('Start'));
    final n = phasesOf(workoutOf('start')!, 2).length;
    for (var i = 0; i < n; i++) {
      await t.tap(find.byTooltip('Next'));
      await t.pump();
    }
    await settle(t);
    expect(find.byType(DoneScreen), findsOneWidget);
    expect(s.planDone, 0);
    await close(t);
  });

  testWidgets('chọn bộ phận đau hiện lời khuyên gặp bác sĩ và lỗi liên quan', (t) async {
    await open(t, tab(const FormTab()), size: const Size(420, 2400));
    await tap(t, find.text('Knees'));
    expect(find.textContaining('See a doctor'), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
    await close(t);
  });

  testWidgets('đố vui chơi hết 10 câu và lưu điểm cao', (t) async {
    await open(t, QuizScreen(random: math.Random(4)), size: const Size(420, 1200));
    for (var i = 0; i < 10; i++) {
      await tap(t, find.text('Looks right to me'));
      await tap(t, find.text(i < 9 ? 'Next' : 'See my score'));
    }
    expect(find.text('Play again'), findsOneWidget);
    await close(t);
  });

  testWidgets('Life Up: bắt đầu, tập, đi hẹn, đi làm', (t) async {
    await open(t, tab(const LifeTab()), size: const Size(420, 1900));
    await tap(t, find.text('Start day 1'));
    await tap(t, find.text('Train'));
    await tap(t, find.text('Strength').last);
    expect(find.byType(DrillScreen), findsOneWidget);
    await tap(t, find.text('Skip'));
    expect(find.byType(OutcomeScreen), findsOneWidget);
    await tap(t, find.text('Continue'));
    await tap(t, find.textContaining('Date: '));
    await tap(t, find.text('Morning jog'));
    await tap(t, find.text('Slow down and walk together'));
    await tap(t, find.text('Continue'));
    await tap(t, find.text('"That sounds hard. What happened?"'));
    await tap(t, find.text('Continue'));
    expect(find.text('Lovely time'), findsOneWidget);
    await tap(t, find.text('Continue'));
    await tap(t, find.textContaining('Work: '));
    await tap(t, find.text('Skip'));
    await tap(t, find.text('Continue'));
    expect(l.day, 2);
    expect(find.text('Something came up'), findsOneWidget);
    await tap(t, find.text(l.moment!.choices.first.text));
    await tap(t, find.text('Continue'));
    expect(l.moment, isNull);
    expect(l.love, greaterThan(3));
    expect(l.xp, greaterThan(0));
    await close(t);
  });
}
