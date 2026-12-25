import 'package:material_ui/material_ui.dart' hide Step;

import 'muscles.dart';
import 'workouts.dart';

/// Nghề của người dùng: chỗ nào mệt, cơ nào cần khỏe, làm gì trước ca, giữa ca và sau ca.
class Job {
  const Job(this.id, this.name, this.icon, this.strain, {required this.tired, required this.build, required this.before, required this.breaks, required this.after, required this.tips, required this.aches, required this.guides});
  final String id, name, strain;
  final IconData icon;

  /// [tired] là cơ mệt vì công việc; [build] là cơ buổi tập hằng ngày sẽ ưu tiên.
  final List<Muscle> tired, build;
  final List<Step> before, after;
  final List<String> breaks, tips;

  /// Mã trong aches.dart và guides.dart.
  final List<String> aches, guides;

  Workout get warm => Workout('job_${id}_before', 'Before work: $name', 'Wake up the parts that work today.', before, rounds: 1, aim: Aim.work);
  Workout get undo => Workout('job_${id}_after', 'After work: $name', 'Leave the shift behind you.', after, rounds: 1, aim: Aim.mobility);
}

const jobs = [
  Job('desk', 'Office or remote work', Icons.computer, 'Hours of sitting, a still neck and busy fingers.',
      tired: [Muscle.neck, Muscle.lowerBack, Muscle.hipFront], build: [Muscle.upperBack, Muscle.glutes, Muscle.deepCore],
      before: [Step('march', 40, 10), Step('catcow', 40, 10), Step('chest', 40, 0)],
      breaks: ['Stand up for every phone call.', 'Tuck your chin ten times while a file loads.', 'Every 20 minutes look at something far away for 20 seconds.', 'Walk to a colleague instead of writing.'],
      after: [Step('hipflexor', 50, 10), Step('chest', 40, 10), Step('bridge', 35, 15), Step('sidebend', 40, 0)],
      tips: ['Top of the screen near eye level, elbows by your sides.', 'A laptop needs a stand plus its own keyboard.', 'Put the printer or the water far away.'], aches: ['neck', 'head', 'wrist', 'lowback'], guides: ['deskset', 'stress']),
  Job('nurse', 'Nurse or carer', Icons.medical_services_outlined, 'Lifting people, walking all shift, nights.',
      tired: [Muscle.lowerBack, Muscle.shoulders, Muscle.calves], build: [Muscle.glutes, Muscle.hamstrings, Muscle.deepCore, Muscle.upperBack],
      before: [Step('march', 40, 10), Step('goodmorning', 30, 15), Step('squat', 30, 0)],
      breaks: ['Raise the bed to hip height before you start.', 'Rise onto your toes twenty times at the computer.', 'Eat something real in the first half of the shift.', 'Breathe out slowly three times before the next room.'],
      after: [Step('kneehug', 45, 10), Step('calfstretch', 50, 10), Step('child', 50, 0)],
      tips: ['Use the hoist or a slide sheet. Ask for a second pair of hands.', 'Get close, one foot in front, and move your feet instead of twisting.', 'Two pairs of shoes, worn on alternate days.'], aches: ['lowback', 'heavylegs', 'shoulder'], guides: ['shift', 'heavy']),
  Job('builder', 'Builder or craftsperson', Icons.construction_outlined, 'Heavy loads, tools, kneeling and overhead work.',
      tired: [Muscle.lowerBack, Muscle.grip, Muscle.shoulders], build: [Muscle.hamstrings, Muscle.glutes, Muscle.deepCore, Muscle.upperBack],
      before: [Step('march', 40, 10), Step('goodmorning', 30, 15), Step('squat', 30, 15), Step('jab', 40, 0)],
      breaks: ['Change hands and change tasks every half hour.', 'Bring the work to chest height with a platform.', 'Drink before you feel thirsty.', 'Stand up from kneeling and straighten your hips.'],
      after: [Step('hipflexor', 50, 10), Step('chest', 40, 10), Step('kneehug', 45, 10), Step('child', 50, 0)],
      tips: ['Test the weight first. Two trips beat one bad back.', 'Knee pads every time you kneel.', 'Gloves and low-vibration tools save your hands.'], aches: ['lowback', 'elbow', 'knee'], guides: ['heavy', 'hot']),
  Job('warehouse', 'Warehouse or delivery', Icons.local_shipping_outlined, 'Boxes, stairs, time pressure.',
      tired: [Muscle.lowerBack, Muscle.quads, Muscle.grip], build: [Muscle.glutes, Muscle.hamstrings, Muscle.deepCore, Muscle.calves],
      before: [Step('march', 40, 10), Step('squat', 30, 15), Step('goodmorning', 30, 0)],
      breaks: ['Keep the box against your belly.', 'Turn with your feet, never with your back.', 'Shake out your hands after each round.', 'Take three slow breaths at a red light.'],
      after: [Step('hamstring', 50, 10), Step('hipflexor', 50, 10), Step('child', 50, 0)],
      tips: ['Store heavy things between knee and shoulder height.', 'Push a cart, do not pull it.', 'Step down from the van backwards. Do not jump.'], aches: ['lowback', 'knee', 'wrist'], guides: ['heavy', 'drinks']),
  Job('driver', 'Driver', Icons.directions_car_outlined, 'Sitting, vibration and few chances to move.',
      tired: [Muscle.lowerBack, Muscle.hipFront, Muscle.neck], build: [Muscle.glutes, Muscle.upperBack, Muscle.heart],
      before: [Step('march', 50, 10), Step('sidebend', 40, 10), Step('sitstand', 30, 0)],
      breaks: ['Walk once around the vehicle at every stop.', 'Pull your shoulders back at red lights.', 'Stop when you are sleepy. Fresh air does not replace sleep.', 'Get out at least every two hours.'],
      after: [Step('hipflexor', 50, 10), Step('bridge', 35, 15), Step('cobra', 30, 10), Step('kneehug', 45, 0)],
      tips: ['Seat close enough that your knees stay bent.', 'A small rolled towel behind your lower back.', 'Pack water, fruit and nuts, so the petrol station is not lunch.'], aches: ['lowback', 'legpain', 'neck'], guides: ['deskset', 'drinks']),
  Job('shop', 'Shop or cashier', Icons.storefront_outlined, 'Standing still, reaching to one side, smiling.',
      tired: [Muscle.calves, Muscle.lowerBack, Muscle.shoulders], build: [Muscle.calves, Muscle.hipSide, Muscle.glutes, Muscle.upperBack],
      before: [Step('calf', 30, 15), Step('march', 40, 10), Step('sidebend', 40, 0)],
      breaks: ['Put one foot on a low box and change sides.', 'Rise onto your toes between two customers.', 'Move items with both hands.', 'Swap tills to change the side you reach to.'],
      after: [Step('calfstretch', 50, 10), Step('hamstring', 50, 10), Step('kneehug', 45, 0)],
      tips: ['Ask for a standing mat and the right to sit.', 'Cushioned shoes, laced well.', 'Legs up for 15 minutes when you get home.'], aches: ['heavylegs', 'heel', 'shoulder'], guides: ['standing', 'stress']),
  Job('kitchen', 'Cook or kitchen staff', Icons.soup_kitchen_outlined, 'Heat, standing, bending over low counters.',
      tired: [Muscle.lowerBack, Muscle.grip, Muscle.calves], build: [Muscle.deepCore, Muscle.upperBack, Muscle.glutes, Muscle.grip],
      before: [Step('march', 40, 10), Step('goodmorning', 30, 15), Step('calf', 30, 0)],
      breaks: ['Put a folded towel under the board so it sits higher.', 'Drink a glass of water every hour.', 'Open your hands wide after chopping.', 'Stand tall and pull your shoulders back at the pass.'],
      after: [Step('chest', 40, 10), Step('calfstretch', 50, 10), Step('child', 50, 0)],
      tips: ['Sharp knives need less grip.', 'Lift full pots with two people.', 'Eat a proper meal before service, not after midnight.'], aches: ['lowback', 'wrist', 'heavylegs'], guides: ['hot', 'standing']),
  Job('teacher', 'Teacher', Icons.school_outlined, 'Standing, talking, bending down to small tables.',
      tired: [Muscle.neck, Muscle.lowerBack, Muscle.calves], build: [Muscle.glutes, Muscle.upperBack, Muscle.deepCore],
      before: [Step('march', 40, 10), Step('sidebend', 40, 10), Step('chintuck', 30, 0)],
      breaks: ['Kneel or squat next to a pupil. Do not bend over.', 'Drink water during every break.', 'Walk while the class reads.', 'Do two minutes of movement together with the class.'],
      after: [Step('catcow', 40, 10), Step('chest', 40, 10), Step('hamstring', 50, 0)],
      tips: ['Two bags or a backpack for marking.', 'A stool at the board gives your legs a rest.', 'One evening a week without school work.'], aches: ['neck', 'heavylegs', 'head'], guides: ['stress', 'standing']),
  Job('hair', 'Hair or beauty', Icons.content_cut, 'Raised arms, fine grip and standing.',
      tired: [Muscle.shoulders, Muscle.neck, Muscle.grip], build: [Muscle.upperBack, Muscle.shoulders, Muscle.deepCore, Muscle.hipSide],
      before: [Step('march', 40, 10), Step('chest', 40, 10), Step('sidebend', 40, 0)],
      breaks: ['Raise the chair so your elbows stay low.', 'Walk around the client instead of twisting.', 'Let your arms hang and shake them after each client.', 'Use a rolling stool when you can.'],
      after: [Step('chest', 45, 10), Step('chintuck', 35, 10), Step('calfstretch', 50, 0)],
      tips: ['Light, sharp scissors that fit your hand.', 'Dry with the other hand every second client.', 'Wear gloves for wet work and use hand cream.'], aches: ['shoulder', 'wrist', 'heavylegs'], guides: ['standing', 'deskset']),
  Job('clean', 'Cleaner or housekeeper', Icons.cleaning_services_outlined, 'Pushing, twisting, kneeling and reaching.',
      tired: [Muscle.lowerBack, Muscle.shoulders, Muscle.grip], build: [Muscle.glutes, Muscle.deepCore, Muscle.sides, Muscle.upperBack],
      before: [Step('march', 40, 10), Step('catcow', 40, 10), Step('squat', 30, 0)],
      breaks: ['Walk with the mop. Do not twist with it.', 'Change your leading hand in every room.', 'Kneel on a pad to reach low places.', 'Carry two half buckets, not one full one.'],
      after: [Step('chest', 40, 10), Step('kneehug', 45, 10), Step('hamstring', 50, 0)],
      tips: ['A long handle, set to the height of your chin.', 'Step stool instead of tiptoes.', 'Fresh air and gloves when you use strong products.'], aches: ['lowback', 'shoulder', 'knee'], guides: ['heavy', 'drinks']),
  Job('farm', 'Farmer or gardener', Icons.agriculture_outlined, 'Bending, carrying and weather.',
      tired: [Muscle.lowerBack, Muscle.hamstrings, Muscle.grip], build: [Muscle.glutes, Muscle.hamstrings, Muscle.upperBack, Muscle.deepCore],
      before: [Step('march', 40, 10), Step('goodmorning', 30, 15), Step('squat', 30, 0)],
      breaks: ['Change between bent and upright work every 20 minutes.', 'Put one knee on the ground instead of folding your back.', 'Drink often and rest in the shade at noon.', 'Lean back gently five times after bending.'],
      after: [Step('hipflexor', 50, 10), Step('cobra', 30, 10), Step('kneehug', 45, 0)],
      tips: ['Tools with long handles.', 'Hat, long sleeves and sunscreen.', 'A wheelbarrow with the weight over the wheel.'], aches: ['lowback', 'knee', 'elbow'], guides: ['hot', 'heavy']),
  Job('parent', 'Parent at home', Icons.child_care_outlined, 'Carrying on one hip, broken sleep, no breaks.',
      tired: [Muscle.lowerBack, Muscle.neck, Muscle.biceps], build: [Muscle.deepCore, Muscle.glutes, Muscle.upperBack, Muscle.pelvicFloor],
      before: [Step('march', 40, 10), Step('catcow', 40, 10), Step('bridge', 30, 0)],
      breaks: ['Change the hip you carry on.', 'Bring the child to your chest with a pillow, not your head to the child.', 'Squat to pick up toys. That is your training.', 'Ask for twenty minutes that belong to you.'],
      after: [Step('chest', 40, 10), Step('kneehug', 45, 10), Step('child', 50, 0)],
      tips: ['Lift from the cot with one foot in front and the child close.', 'After a birth, wait for your check-up before hard training.', 'Sleep when you can. The laundry can wait.'], aches: ['lowback', 'neck', 'wrist'], guides: ['sleeping', 'stress']),
  Job('student', 'Student', Icons.menu_book_outlined, 'Books, screens, late nights and a heavy bag.',
      tired: [Muscle.neck, Muscle.upperBack, Muscle.hipFront], build: [Muscle.upperBack, Muscle.glutes, Muscle.heart],
      before: [Step('march', 50, 10), Step('squat', 30, 15), Step('sidebend', 40, 0)],
      breaks: ['Study for 25 minutes, then move for 5.', 'Read one chapter standing up.', 'Take the stairs between two classes.', 'Keep the phone in another room during deep work.'],
      after: [Step('chest', 40, 10), Step('hipflexor', 50, 10), Step('chintuck', 30, 0)],
      tips: ['Wear the backpack on both shoulders.', 'Sleep before an exam helps memory more than one more hour of reading.', 'Eat breakfast with some protein.'], aches: ['neck', 'head', 'lowback'], guides: ['deskset', 'sleeping']),
];

Job? jobOf(String? id) => jobs.where((j) => j.id == id).firstOrNull;
