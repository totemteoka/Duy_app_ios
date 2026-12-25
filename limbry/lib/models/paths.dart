import 'package:material_ui/material_ui.dart' hide Step;

import 'guides.dart';
import 'workouts.dart';

/// Việc trong một ngày của lộ trình. Chữ cái là mã lưu trên máy, đừng đổi.
enum Task { read('r'), move('m'), breathe('b'), act('a'); const Task(this.code); final String code; }

class PathDay {
  const PathDay(this.title, this.act, {this.read, this.moves = const [], this.rounds = 1, this.breath});
  final String title, act;

  /// Mã bài đọc trong [guides].
  final String? read;
  final List<Step> moves;
  final int rounds;

  /// Kiểu thở trong [breathStyles].
  final int? breath;

  List<Task> get tasks => [if (read != null) Task.read, if (moves.isNotEmpty) Task.move, if (breath != null) Task.breathe, Task.act];
}

/// Lộ trình 7 ngày theo mục tiêu. Tất cả miễn phí.
class LearnPath {
  const LearnPath(this.id, this.name, this.about, this.icon, this.days, {this.care, this.adult = false});
  final String id, name, about;
  final IconData icon;
  final List<PathDay> days;

  /// Khi nào không nên theo lộ trình mà đi khám.
  final String? care;
  final bool adult;

  /// Buổi tập ngắn của ngày [d]. Mã "way_..." để nhật ký biết mà đánh dấu.
  Workout workout(int d) => Workout('way_${id}_$d', '$name, day ${d + 1}', days[d].title, days[d].moves, rounds: days[d].rounds, aim: Aim.mobility);
}

LearnPath? pathOf(String? id) => paths.where((p) => p.id == id).firstOrNull;
List<LearnPath> pathsFor(bool minor) => [for (final p in paths) if (!minor || !p.adult) p];

const paths = [
  LearnPath('back', 'Kinder to your back', 'Gentle movement, better lifting and less sitting for a stiff back.', Icons.airline_seat_recline_extra, [
    PathDay('Know your back', 'Walk for 10 minutes at an easy pace.', read: 'backpain', moves: [Step('catcow', 40, 15), Step('kneehug', 40, 15), Step('child', 40, 0)]),
    PathDay('Sit less', 'Stand up once every hour today.', read: 'deskset', moves: [Step('desk', 30, 10), Step('hipflexor', 50, 10), Step('catcow', 40, 0)]),
    PathDay('Wake up your glutes', 'Take the stairs once.', moves: [Step('bridge', 30, 25), Step('birddog', 40, 25), Step('kneehug', 40, 15)], rounds: 2),
    PathDay('Lift with your legs', 'Pick up everything today with a long back.', read: 'heavy', moves: [Step('hinge', 30, 25), Step('liftbox', 30, 25)], rounds: 2),
    PathDay('Easy day', 'Walk for 15 minutes.', moves: [Step('catcow', 45, 10), Step('hamstring', 60, 10), Step('child', 60, 0)], breath: 1),
    PathDay('A steady middle', 'Notice when you hold your breath while lifting, and breathe out.', moves: [Step('deadbug', 30, 25), Step('birddog', 40, 25), Step('bridge', 30, 25)], rounds: 2),
    PathDay('Your own routine', 'Choose three moves you liked and a fixed time for them.', read: 'sore', moves: [Step('catcow', 40, 15), Step('bridge', 30, 20), Step('birddog', 40, 20), Step('hinge', 30, 20), Step('kneehug', 40, 0)]),
  ], care: 'Do not start if you have numbness around your genitals or bottom, trouble peeing or holding stool, weak legs, a fever, or pain after an accident. Get medical help first.'),
  LearnPath('neck', 'Free neck and shoulders', 'For people who live in front of a screen.', Icons.computer, [
    PathDay('Set up your place', 'Raise your screen so its top is near eye level.', read: 'deskset', moves: [Step('chintuck', 30, 15), Step('chest', 50, 0)]),
    PathDay('Phone up', 'Hold your phone at chest height all day.', moves: [Step('phone', 30, 10), Step('chintuck', 30, 15), Step('sidebend', 50, 0)]),
    PathDay('Pull more', 'Roll your shoulders back each time you open your mail.', moves: [Step('row', 30, 25), Step('superman', 25, 25)], rounds: 2),
    PathDay('Let go', 'Drop your shoulders when you stop at a red light or a door.', read: 'stress', moves: [Step('chest', 50, 10), Step('child', 50, 0)], breath: 0),
    PathDay('Strong shoulders', 'Carry your bag on the other side today.', moves: [Step('lateral', 25, 25), Step('row', 30, 25), Step('incline', 25, 25)], rounds: 2),
    PathDay('Move your spine', 'Have one phone call while walking.', moves: [Step('catcow', 40, 10), Step('sidebend', 50, 10), Step('cobra', 30, 0)]),
    PathDay('Two-minute break', 'Put a daily reminder for a movement break in your phone.', moves: [Step('chintuck', 30, 10), Step('chest', 50, 10), Step('row', 30, 20), Step('sidebend', 50, 0)]),
  ], care: 'See a doctor if pain runs down your arm, your hand feels weak or numb, or neck pain follows a fall. Go to emergency care for a sudden, terrible headache or a stiff neck with fever.'),
  LearnPath('start', 'Your first week', 'From the sofa to a small routine, ten minutes at a time.', Icons.flag_outlined, [
    PathDay('Find your pace', 'Walk for 10 minutes and try to talk.', read: 'effort', moves: [Step('march', 40, 20), Step('sitstand', 30, 0)]),
    PathDay('Learn to squat', 'Sit down slowly on every chair today.', moves: [Step('sitstand', 30, 25), Step('squat', 25, 25)], rounds: 2),
    PathDay('Learn to push', 'Do five push-ups against the kitchen counter.', read: 'warmup', moves: [Step('march', 40, 15), Step('incline', 25, 30)], rounds: 2),
    PathDay('Rest well', 'Go to bed 20 minutes earlier.', read: 'sore', breath: 1),
    PathDay('Learn to hinge', 'Pick up your laundry with a long back.', moves: [Step('hinge', 30, 25), Step('bridge', 30, 25)], rounds: 2),
    PathDay('Put it together', 'Tell one person about your week.', read: 'stuck', moves: [Step('march', 40, 15), Step('squat', 25, 25), Step('incline', 25, 25), Step('bridge', 30, 0)]),
    PathDay('Plan the next one', 'Choose three training days for next week and set a reminder.', read: 'progress', moves: [Step('march', 40, 15), Step('squat', 30, 20), Step('incline', 25, 25), Step('birddog', 40, 20), Step('hamstring', 50, 0)]),
  ], care: 'Ask a doctor first if you have heart disease, diabetes or high blood pressure, or if you feel chest pain or dizziness when you move.'),
  LearnPath('sleep', 'Sleep better', 'One small change each evening.', Icons.bedtime_outlined, [
    PathDay('Know your need', 'Choose a bedtime that gives you enough sleep.', read: 'sleeping', breath: 1),
    PathDay('Morning light', 'Spend 10 minutes outside soon after waking up.', moves: [Step('march', 60, 0)]),
    PathDay('Coffee break', 'Have your last coffee before noon.', read: 'drinks', breath: 1),
    PathDay('Screens to bed', 'Charge your phone outside the bedroom.', moves: [Step('hamstring', 60, 10), Step('kneehug', 45, 10), Step('child', 60, 0)]),
    PathDay('Tired in a good way', 'Move for 20 minutes before dinner, not right before bed.', moves: [Step('squat', 30, 20), Step('incline', 25, 25), Step('march', 40, 0)], rounds: 2),
    PathDay('Empty your head', 'Write down three things for tomorrow, then close the notebook.', read: 'stress', breath: 1),
    PathDay('Keep the rhythm', 'Go to bed at the same time as yesterday.', moves: [Step('catcow', 45, 10), Step('kneehug', 45, 10), Step('child', 60, 0)], breath: 1),
  ], care: 'See a doctor if you snore loudly with pauses in breathing, or if bad sleep lasts for months.'),
  LearnPath('calm', 'A calmer week', 'Breath, movement and people against stress.', Icons.spa_outlined, [
    PathDay('Find the brake', 'Breathe out slowly before you answer a difficult message.', read: 'stress', breath: 0),
    PathDay('Walk it off', 'Walk for 10 minutes without headphones.', read: 'mood', breath: 1),
    PathDay('Loosen up', 'Eat one meal without a screen.', moves: [Step('catcow', 45, 10), Step('sidebend', 50, 10), Step('child', 60, 0)]),
    PathDay('Box it', 'Use the box breath before the hardest thing of your day.', breath: 2, moves: [Step('march', 60, 0)]),
    PathDay('Hit the air', 'Say no to one thing that can wait.', moves: [Step('jab', 40, 25), Step('march', 40, 20)], rounds: 2),
    PathDay('Reach out', 'Call a person who makes you laugh.', breath: 3),
    PathDay('Your toolbox', 'Write down the two things that helped most.', read: 'sleeping', breath: 0),
  ], care: 'If you feel hopeless or think about hurting yourself, please call your local emergency number or crisis line now. You do not have to do this alone.'),
  LearnPath('food', 'Eat a little better', 'No diet and no counting. One new habit a day.', Icons.restaurant_outlined, [
    PathDay('Look at your plate', 'Fill half of one plate with vegetables.', read: 'plate'),
    PathDay('Drink first', 'Swap one sweet drink for water or tea.', read: 'drinks'),
    PathDay('Protein at breakfast', 'Add an egg, yogurt, tofu or beans in the morning.', read: 'proteins'),
    PathDay('Less salt', 'Taste before you add sauce.', read: 'salt'),
    PathDay('Eat around movement', 'Take a 10-minute walk after dinner.', read: 'around', moves: [Step('march', 60, 0)]),
    PathDay('Enjoy it', 'Eat something you love, slowly and at a table.', read: 'peace'),
    PathDay('Cook for two days', 'Cook one meal and pack half of it for tomorrow.', read: 'party'),
  ], care: 'Skip this path if you have or had an eating disorder. With diabetes, kidney disease or in pregnancy, ask your doctor what fits you.'),
  LearnPath('steady', 'Steady on your feet', 'Balance and leg strength, beside a wall or a sturdy chair.', Icons.balance, [
    PathDay('Make your home safe', 'Remove one loose rug or cable.', read: 'older', moves: [Step('sitstand', 30, 30), Step('march', 40, 0)]),
    PathDay('Strong calves', 'Rise on your toes while you brush your teeth, one hand on the sink.', moves: [Step('calf', 30, 25), Step('march', 40, 25)], rounds: 2),
    PathDay('One leg', 'Stand on one leg beside a wall, 10 seconds on each side.', moves: [Step('tree', 40, 25), Step('sitstand', 30, 30)], rounds: 2),
    PathDay('Easy day', 'Walk for 10 minutes on different ground.', moves: [Step('hamstring', 50, 10), Step('sidebend', 50, 0)], breath: 0),
    PathDay('Strong hips', 'Hold on to something firm and lift one leg to the side ten times.', moves: [Step('sideleg', 40, 25), Step('bridge', 30, 25)], rounds: 2),
    PathDay('Safe hands', 'Carry your shopping in two equal bags.', moves: [Step('carry', 30, 25), Step('sitstand', 30, 30), Step('calf', 30, 25)]),
    PathDay('Keep it up', 'Ask a neighbour or friend to practise with you once a week.', moves: [Step('march', 40, 20), Step('sitstand', 30, 25), Step('tree', 40, 20), Step('calf', 30, 20), Step('sideleg', 40, 0)]),
  ], care: 'Have someone near you if you feel unsafe. See a doctor first if you fall often, feel dizzy when you stand up, or had surgery recently.'),
  LearnPath('floor', 'Strong pelvic floor', 'Fewer leaks and a better middle, for every body.', Icons.self_improvement, [
    PathDay('Find it', 'Squeeze as if you hold back wind, then let go fully. Do not practise while peeing.', read: 'leaks', moves: [Step('pelvic', 40, 0)]),
    PathDay('Lift and let go', 'Practise once lying down and once sitting.', moves: [Step('pelvic', 40, 20)], rounds: 2),
    PathDay('Add your glutes', 'Squeeze just before you cough or sneeze.', moves: [Step('pelvic', 40, 20), Step('bridge', 30, 25)], rounds: 2),
    PathDay('Breathe low', 'Loosen your belt and let your belly move.', breath: 0, moves: [Step('child', 60, 0)]),
    PathDay('Stand up with it', 'Squeeze before you stand up from a chair.', moves: [Step('pelvic', 40, 20), Step('sitstand', 30, 30)], rounds: 2),
    PathDay('Lift with it', 'Squeeze and breathe out when you pick something up.', moves: [Step('pelvic', 40, 20), Step('liftbox', 30, 30)], rounds: 2),
    PathDay('Make it daily', 'Link it to something you do anyway, like boiling water.', moves: [Step('pelvic', 45, 20), Step('bridge', 30, 25), Step('sitstand', 30, 25), Step('pelvic', 45, 0)]),
  ], care: 'Stop and see a doctor or a pelvic floor physiotherapist if it hurts, if you cannot let go, if you feel a bulge, or if leaks do not get better after three months.'),
  LearnPath('two', 'Closer together', 'Seven evenings for the two of you.', Icons.favorite_border, [
    PathDay('Phones away', 'Spend 20 minutes together without screens.', read: 'together'),
    PathDay('Move side by side', 'Choose the music together.', moves: [Step('squat', 30, 25), Step('jab', 30, 25), Step('child', 45, 0)]),
    PathDay('Ask one question', 'Ask: "What made you feel loved this month?" Then only listen.', read: 'talk'),
    PathDay('Breathe in step', 'Sit back to back and find the same rhythm.', breath: 0),
    PathDay('Cook as a team', 'Cook something neither of you has made before.', moves: [Step('march', 60, 0)]),
    PathDay('Open hips, warm backs', 'Offer a shoulder massage and ask how much pressure feels good.', read: 'stamina', moves: [Step('hipflexor', 50, 10), Step('bridge', 30, 20), Step('kneehug', 45, 0)]),
    PathDay('Plan the next one', 'Put your next evening together in the calendar.', breath: 1),
  ], adult: true, care: 'This path is for two people who both want it. If you feel afraid, controlled or pressured, a doctor or a local helpline can help you safely.'),

  LearnPath('light', 'Light up everything', 'Seven short sessions that reach every part of your body map.', Icons.light_mode_outlined, [
    PathDay('Legs first', 'Open your body map and find your darkest muscle.', read: 'muscledays', moves: [Step('march', 40, 15), Step('squat', 30, 25), Step('sideleg', 40, 20), Step('calf', 30, 20)]),
    PathDay('Push and pull', 'Carry your shopping in both hands.', moves: [Step('counter', 30, 25), Step('angel', 30, 20), Step('curl', 30, 20)], rounds: 2),
    PathDay('The middle', 'Sit without leaning back for one meal.', moves: [Step('heeltap', 40, 20), Step('birddog', 40, 20), Step('plank', 20, 25)], rounds: 2),
    PathDay('Heart day', 'Walk briskly for 20 minutes.', read: 'effort', breath: 0),
    PathDay('Legs again', 'Take the stairs twice.', moves: [Step('sumo', 30, 25), Step('bridge', 35, 20), Step('toeraise', 30, 20), Step('march', 40, 15)], rounds: 2),
    PathDay('Arms and shoulders again', 'Hang up your jacket with the other hand.', moves: [Step('counter', 30, 25), Step('row', 30, 25), Step('lateral', 25, 25)], rounds: 2),
    PathDay('Twist and stretch', 'Look at your map again. Which part changed most?', read: 'progress', moves: [Step('bicycle', 30, 25), Step('birddog', 40, 20), Step('hamstring', 50, 10), Step('reach', 40, 0)]),
  ], care: 'Stop if you feel chest pain, dizziness or sharp pain. Ask a doctor first if you have a heart, joint or long-term condition.'),
  LearnPath('knees', 'Happier knees', 'Strong thighs and hips take load off your knees.', Icons.directions_walk, [
    PathDay('Wake them up', 'Take stairs one at a time today.', moves: [Step('legextend', 40, 20), Step('bridge', 25, 25), Step('hamstring', 50, 0)]),
    PathDay('Hips help knees', 'Watch your knees in a mirror when you sit down.', moves: [Step('sideleg', 40, 20), Step('bridge', 30, 25)], rounds: 2),
    PathDay('Shoes and ground', 'Look at the soles of your daily shoes.', read: 'sore', moves: [Step('calf', 30, 20), Step('toeraise', 30, 20), Step('calfstretch', 50, 0)]),
    PathDay('Chairs are training', 'Sit down slowly on every chair.', moves: [Step('sitstand', 25, 30), Step('sideleg', 40, 20)], rounds: 2),
    PathDay('Easy day', 'Walk, cycle or swim for 15 easy minutes.', moves: [Step('hamstring', 50, 10), Step('calfstretch', 50, 0)]),
    PathDay('One step', 'Hold the rail and step down slowly.', moves: [Step('stepup', 30, 30), Step('bridge', 30, 25)], rounds: 2),
    PathDay('Keep two days', 'Choose two days a week for these moves.', read: 'progress', moves: [Step('sitstand', 30, 25), Step('sideleg', 40, 20), Step('stepup', 30, 30), Step('hamstring', 50, 0)]),
  ], care: 'Get medical help first if your knee is badly swollen, locks, gives way or cannot take your weight, or if it is hot and red with fever.'),
  LearnPath('energy', 'More energy', 'Food, light, water and movement in the right order.', Icons.bolt, [
    PathDay('Light first', 'Go outside for 10 minutes within an hour of waking up.', moves: [Step('reach', 40, 10), Step('march', 50, 0)]),
    PathDay('A real breakfast', 'Eat protein and something wholegrain in the morning.', read: 'fibre'),
    PathDay('Beat the afternoon dip', 'Walk for 10 minutes after lunch.', moves: [Step('squat', 25, 20), Step('march', 40, 0)]),
    PathDay('Drink enough', 'Drink a glass of water with every meal.', read: 'drinks', breath: 0),
    PathDay('Check the usual suspects', 'Think: heavy periods, little meat or beans, always tired?', read: 'iron', moves: [Step('reach', 40, 10), Step('sidebend', 40, 0)]),
    PathDay('Move to wake up', 'Swap one coffee for five minutes of movement.', moves: [Step('march', 40, 10), Step('squat', 30, 20), Step('jab', 40, 15)], rounds: 2),
    PathDay('Sleep pays it back', 'Choose tonight\'s bedtime now.', read: 'sleeping', breath: 1),
  ], care: 'See a doctor if you have been very tired for more than a few weeks, or if you also lose weight, have a fever, feel breathless or feel low most days.'),
];
