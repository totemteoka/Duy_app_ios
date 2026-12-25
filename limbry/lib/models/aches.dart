import 'pose.dart';
import 'workouts.dart';

/// Một chỗ khó chịu hay gặp: vì sao, làm gì hôm nay, tập gì về sau, khi nào phải đi khám.
class Ache {
  const Ache(this.id, this.name, this.feel, this.spot, {required this.often, required this.today, required this.now, required this.pause, required this.build, required this.doctor, required this.source});
  final String id, name, feel, doctor;
  final Spot spot;

  /// Nguyên nhân thường gặp, việc nên làm hôm nay, việc nên tạm dừng.
  final List<String> often, today, pause;

  /// Bài nhẹ cho hôm nay và bài làm khỏe dần khi đã bớt khó chịu.
  final List<Step> now, build;
  final (String, String) source;

  Workout get ease => Workout('ache_${id}_ease', '$name: ease it', 'Small and slow. Stop if anything gets worse.', now, rounds: 1, aim: Aim.mobility);
  Workout get strong => Workout('ache_${id}_build', '$name: build it up', 'Two or three times a week, once daily life feels comfortable.', build, rounds: 2);
}

const _nhs = 'https://www.nhs.uk/';

const aches = [
  Ache('neck', 'Stiff neck', 'Hard to turn my head, tight at the base of my skull', Spot.neck,
      often: ['Sleeping in an awkward position.', 'Hours with your head in front of your shoulders.', 'Stress that pulls your shoulders up.'],
      today: ['Keep moving your head gently, as far as it is comfortable.', 'A warm pack for 15 minutes can relax the muscles.', 'Sleep on one low, firm pillow.'],
      pause: ['Do not wear a neck collar.', 'Do not drive if you cannot turn your head.'],
      now: [Step('chintuck', 30, 15), Step('sidebend', 40, 10), Step('chest', 40, 10), Step('chintuck', 30, 0)],
      build: [Step('row', 30, 25), Step('angel', 30, 25), Step('chintuck', 35, 20)],
      doctor: 'Get help at once if the stiff neck comes with fever, a severe headache, a fall, or weak or numb arms. See a doctor if it does not get better after a few weeks.',
      source: ('Neck pain and stiff neck, NHS', '${_nhs}symptoms/neck-pain-and-stiff-neck/')),
  Ache('head', 'Tension headache', 'Like a tight band around my head', Spot.neck,
      often: ['Stress and poor sleep.', 'Skipped meals, too little water.', 'Long screen time and a tired neck.'],
      today: ['Drink a glass of water and eat if you skipped a meal.', 'Look away from the screen for ten minutes.', 'Breathe slowly and drop your shoulders.'],
      pause: ['Avoid painkillers on many days in a row. They can cause headaches themselves.'],
      now: [Step('chintuck', 30, 15), Step('chest', 40, 10), Step('child', 50, 0)],
      build: [Step('march', 60, 15), Step('row', 30, 25), Step('chintuck', 35, 20)],
      doctor: 'Call emergency care for a sudden, very severe headache, or one with fever, confusion, weakness, trouble speaking or seeing, or after a hit to the head. See a doctor if headaches keep coming back.',
      source: ('Tension headaches, NHS', '${_nhs}conditions/tension-headaches/')),
  Ache('shoulder', 'Sore shoulder', 'It hurts to lift my arm or reach behind me', Spot.shoulder,
      often: ['A sudden increase in lifting, throwing or overhead work.', 'Shoulders that roll forward all day.', 'Sleeping on the same side.'],
      today: ['Keep the arm moving below the painful range.', 'Stand tall and gently pull your shoulders back.', 'Put a pillow under the arm when you sit or lie down.'],
      pause: ['No heavy lifting overhead for now.', 'Do not stop using the arm completely. That makes it stiffer.'],
      now: [Step('catcow', 40, 15), Step('sidebend', 40, 10), Step('chintuck', 30, 0)],
      build: [Step('row', 30, 25), Step('counter', 30, 25), Step('angel', 25, 25)],
      doctor: 'Get help quickly after a fall, if the shoulder changed shape, you cannot move the arm, it is hot and swollen, or the pain comes with chest tightness. See a doctor if it is no better after two weeks.',
      source: ('Shoulder pain, NHS', '${_nhs}symptoms/shoulder-pain/')),
  Ache('elbow', 'Sore elbow', 'It aches on the outside when I grip or lift', Spot.elbow,
      often: ['Many hours of gripping, typing, painting or tools.', 'A new sport or a much heavier load.'],
      today: ['Rest from the movement that started it.', 'Hold something cold in a towel on it for up to 20 minutes.', 'Carry with your palm facing up or use both hands.'],
      pause: ['Tight gripping and twisting, like opening jars or wringing cloths.'],
      now: [Step('chest', 40, 10), Step('catcow', 40, 10), Step('chintuck', 30, 0)],
      build: [Step('curl', 25, 30), Step('row', 25, 30), Step('counter', 25, 25)],
      doctor: 'See a doctor if rest does not help after two weeks, or sooner if the elbow is hot, swollen or numb.',
      source: ('Tennis elbow, NHS', '${_nhs}conditions/tennis-elbow/')),
  Ache('wrist', 'Tired wrists and hands', 'Aching or tingling after typing or tool work', Spot.wrist,
      often: ['The same small movement for hours.', 'Bent wrists on a keyboard, handlebar or tool.', 'Few breaks.'],
      today: ['Take a short break every half hour.', 'Keep your wrists straight, not bent up or down.', 'Shake your hands loose and open your fingers wide ten times.'],
      pause: ['Leaning on your hands, like push-ups on the floor. Use your fists or forearms.'],
      now: [Step('sidebend', 40, 10), Step('chest', 40, 10), Step('chintuck', 30, 0)],
      build: [Step('curl', 25, 30), Step('carry', 40, 30)],
      doctor: 'See a doctor if you have numbness or pins and needles at night, a weak thumb or grip, or no change after a few weeks. A swollen wrist after a fall needs help the same day.',
      source: ('Repetitive strain injury, NHS', '${_nhs}conditions/repetitive-strain-injury-rsi/')),
  Ache('lowback', 'Stiff lower back', 'It grabs when I bend or stand up', Spot.back,
      often: ['Often no single cause can be found, and it usually gets better in a few weeks.', 'Long sitting or a day of unusual lifting.', 'Poor sleep and stress make it feel stronger.'],
      today: ['Stay active and do your normal day as much as you can.', 'Take short walks.', 'Warmth on the sore place can help.'],
      pause: ['Do not stay in bed for long periods.', 'No heavy lifting until you move freely.'],
      now: [Step('catcow', 40, 15), Step('kneehug', 40, 15), Step('child', 45, 10), Step('bridge', 25, 0)],
      build: [Step('birddog', 40, 25), Step('bridge', 35, 25), Step('deadbug', 30, 25), Step('hinge', 30, 25)],
      doctor: 'Get emergency help if you are numb around your genitals or bottom, cannot pee or hold stool, or have weakness in both legs, or after a serious accident. See a doctor for fever, weight loss, or no improvement after a few weeks.',
      source: ('Back pain, NHS', '${_nhs}conditions/back-pain/')),
  Ache('legpain', 'Pain from back to leg', 'It shoots or tingles down one leg', Spot.back,
      often: ['A nerve in the lower back or hip is irritated.', 'It usually settles within four to six weeks.'],
      today: ['Carry on with normal activities as much as possible.', 'Change position often and take short walks.', 'Lie on your side with a pillow between your knees.'],
      pause: ['Long sitting and deep forward bends if they make the leg worse.'],
      now: [Step('kneehug', 35, 15), Step('catcow', 40, 15), Step('march', 40, 0)],
      build: [Step('bridge', 30, 25), Step('birddog', 40, 25), Step('march', 50, 20)],
      doctor: 'Get emergency help if both legs are affected, you are numb around your genitals or bottom, or you lose control of bladder or bowel. See a doctor if it gets worse or does not settle in a few weeks.',
      source: ('Sciatica, NHS', '${_nhs}conditions/sciatica/')),
  Ache('hip', 'Tight hips', 'Stiff at the front after sitting', Spot.hip,
      often: ['Hours in a chair or car.', 'A sudden jump in running or stairs.', 'Weak muscles on the side of the hip.'],
      today: ['Stand up every 30 to 60 minutes.', 'Walk for ten easy minutes.', 'Keep your knees no higher than your hips when you sit.'],
      pause: ['Deep squats and lunges that pinch at the front.'],
      now: [Step('hipflexor', 50, 10), Step('kneehug', 40, 10), Step('catcow', 40, 0)],
      build: [Step('bridge', 35, 20), Step('sideleg', 45, 20), Step('singlebridge', 40, 25)],
      doctor: 'Get help at once if the pain started after a fall, you cannot put weight on the leg, or you have a fever. See a doctor if it lasts more than two weeks or wakes you up.',
      source: ('Hip pain, NHS', '${_nhs}symptoms/hip-pain/')),
  Ache('knee', 'Achy knees', 'Sore around the kneecap on stairs or after sitting', Spot.knee,
      often: ['More running, stairs or squats than your knees are used to.', 'Weak thighs and hips.', 'Extra load from body weight.'],
      today: ['Put as little weight on it as you need to, but keep bending it gently.', 'Something cold in a towel for up to 20 minutes, a few times a day.', 'Take stairs one at a time.'],
      pause: ['Jumping, deep squats and kneeling on hard floors.'],
      now: [Step('legextend', 40, 20), Step('hamstring', 50, 10), Step('bridge', 25, 0)],
      build: [Step('sitstand', 30, 25), Step('sideleg', 45, 20), Step('bridge', 35, 20), Step('stepup', 40, 25)],
      doctor: 'Get help quickly if the knee is badly swollen, changed shape, locks or gives way, cannot take your weight, or is hot and red with fever. See a doctor if it is no better in a few weeks.',
      source: ('Knee pain, NHS', '${_nhs}symptoms/knee-pain/')),
  Ache('shin', 'Sore shins', 'It hurts along the bone when I run', Spot.foot,
      often: ['Too much running too soon.', 'Hard ground or worn-out shoes.', 'Tired calves and ankles.'],
      today: ['Swap running for cycling or swimming for two weeks or more.', 'Something cold in a towel for up to 20 minutes.', 'Check the soles of your shoes.'],
      pause: ['Running and jumping through the pain.'],
      now: [Step('calfstretch', 50, 10), Step('hamstring', 50, 10), Step('quad', 50, 0)],
      build: [Step('toeraise', 30, 20), Step('calf', 35, 20), Step('sideleg', 45, 20)],
      doctor: 'Get help the same day if the shin is badly swollen, hurts in one exact spot even at rest, or followed a fall. See a doctor if rest does not help.',
      source: ('Shin splints, NHS', '${_nhs}conditions/shin-splints/')),
  Ache('heel', 'Sore heel or arch', 'The first steps in the morning are the worst', Spot.foot,
      often: ['Long standing on hard floors.', 'Tight calves.', 'Shoes with thin or worn soles.'],
      today: ['Wear shoes with a cushioned heel, also at home.', 'Rest your foot on a stool when you can.', 'Hold something cold in a towel on it for up to 20 minutes.'],
      pause: ['Walking barefoot on hard floors.', 'Long runs and jumps.'],
      now: [Step('calfstretch', 50, 10), Step('hamstring', 50, 10), Step('calfstretch', 50, 0)],
      build: [Step('calf', 35, 25), Step('toeraise', 30, 20), Step('tree', 40, 15)],
      doctor: 'See a doctor if it stops you from your normal day, gets worse, or lasts more than two weeks, or if you have diabetes and foot pain.',
      source: ('Plantar fasciitis, NHS', '${_nhs}conditions/plantar-fasciitis/')),
  Ache('heavylegs', 'Heavy, tired legs', 'Swollen or aching after standing all day', Spot.foot,
      often: ['Standing or sitting still for hours.', 'Hot weather.', 'Veins that need help from your calf muscles.'],
      today: ['Raise your legs for 15 minutes when you get home.', 'Rise onto your toes twenty times every hour.', 'Go for a short walk after work.'],
      pause: ['Standing on the same spot. Shift your weight and take steps.'],
      now: [Step('march', 40, 10), Step('toeraise', 30, 10), Step('calfstretch', 50, 10), Step('kneehug', 40, 0)],
      build: [Step('calf', 40, 20), Step('sitstand', 30, 25), Step('march', 50, 15)],
      doctor: 'Get help at once if one leg is suddenly swollen, warm and painful, or if you are short of breath. See a doctor for painful veins or skin changes.',
      source: ('Varicose veins, NHS', '${_nhs}conditions/varicose-veins/')),
];

Ache? acheOf(String id) => aches.where((a) => a.id == id).firstOrNull;
