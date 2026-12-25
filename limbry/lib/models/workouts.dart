/// Một động tác trong buổi tập. [work] tính bằng giây.
class Step {
  const Step(this.id, [this.work = 40, this.rest = 20]);
  final String id;
  final int work, rest;
}

enum Aim {
  strength('Strength'), burn('Sweat'), mobility('Gentle'), work('For work'), couple('Together');

  const Aim(this.label);
  final String label;
}

class Workout {
  const Workout(this.id, this.name, this.about, this.steps, {this.rounds = 2, this.pro = false, this.aim = Aim.strength, this.tip = ''});
  final String id, name, about, tip;
  final List<Step> steps;
  final int rounds;
  final bool pro;
  final Aim aim;

  int secondsFor(int rounds) => rounds * steps.fold<int>(0, (s, e) => s + e.work + e.rest) - steps.last.rest;
  int get seconds => secondsFor(rounds);
  int get minutes => (seconds / 60).ceil();
}

const workouts = [
  Workout('start', 'First steps', 'Six friendly moves for the whole body. No jumping.', [
    Step('squat', 30, 25), Step('pushup', 25, 30), Step('bridge', 30, 20), Step('birddog', 30, 20), Step('calf', 30, 20), Step('plank', 20, 30),
  ], tip: 'Use the easier version of any move. Finishing calmly beats finishing fast.'),
  Workout('desk', 'Desk reset', 'Undo a day of sitting in under 8 minutes.', [
    Step('catcow', 40, 10), Step('hipflexor', 50, 10), Step('bridge', 35, 15), Step('birddog', 35, 15), Step('hamstring', 50, 10), Step('child', 40, 10),
  ], rounds: 1, aim: Aim.work, tip: 'Works in office clothes if you skip the floor moves.'),
  Workout('quick', 'Wake-up burn', 'Raise your heart rate before breakfast.', [
    Step('jack', 30, 15), Step('squat', 30, 15), Step('knees', 25, 20), Step('climber', 25, 20), Step('jab', 40, 15),
  ], aim: Aim.burn, tip: 'You should still be able to say a short sentence.'),
  Workout('evening', 'Evening unwind', 'Slow stretches and breathing before bed.', [
    Step('catcow', 45, 10), Step('hamstring', 60, 10), Step('hipflexor', 60, 10), Step('child', 60, 10), Step('pelvic', 60, 0),
  ], rounds: 1, aim: Aim.mobility, tip: 'Dim the lights and breathe through your nose.'),
  Workout('legs', 'Strong legs', 'Thighs, glutes and calves for stairs, sport and long days.', [
    Step('squat', 40, 25), Step('lunge', 50, 25), Step('bridge', 40, 20), Step('stepup', 50, 25), Step('wallsit', 35, 30), Step('calf', 40, 20),
  ], rounds: 3, pro: true),
  Workout('upper', 'Upper body', 'Chest, back, shoulders and arms with two dumbbells or bottles.', [
    Step('pushup', 35, 30), Step('row', 40, 25), Step('press', 35, 30), Step('curl', 40, 20), Step('dip', 30, 30), Step('plank', 35, 25),
  ], rounds: 3, pro: true),
  Workout('core', 'Steady core', 'A strong middle without a hundred sit-ups.', [
    Step('deadbug', 40, 20), Step('plank', 35, 25), Step('birddog', 40, 20), Step('crunch', 35, 20), Step('climber', 25, 30), Step('bridge', 40, 20),
  ], rounds: 2, pro: true),
  Workout('hiit', 'Sweat 15', 'Short, hard intervals. For people who already train.', [
    Step('jack', 40, 20), Step('squat', 40, 20), Step('climber', 40, 20), Step('rope', 40, 20), Step('jab', 40, 20),
  ], rounds: 3, pro: true, aim: Aim.burn, tip: 'Leave at least one easy day before you do this again.'),
  Workout('lifter', 'Lift at work', 'For jobs with boxes, patients, shelves or tools.', [
    Step('hinge', 40, 25), Step('liftbox', 40, 25), Step('row', 40, 25), Step('stepup', 50, 25), Step('plank', 35, 25),
  ], rounds: 2, pro: true, aim: Aim.work, tip: 'Practise light and slow, so your body remembers when it is heavy.'),
  Workout('stand', 'On your feet all day', 'For shops, kitchens, salons and classrooms.', [
    Step('calf', 40, 15), Step('hipflexor', 50, 10), Step('wallsit', 30, 25), Step('hamstring', 50, 10), Step('bridge', 40, 15),
  ], rounds: 2, pro: true, aim: Aim.work),
  Workout('duo', 'Train together', 'Take turns or move side by side with your partner.', [
    Step('squat', 40, 20), Step('jab', 40, 20), Step('lunge', 50, 20), Step('plank', 30, 25), Step('jack', 30, 25), Step('child', 45, 0),
  ], rounds: 2, pro: true, aim: Aim.couple, tip: 'Count for each other. The loser of a plank contest cooks.'),
  Workout('gentle', 'Gentle ten', 'No floor, no jumping. For sore days, bigger bodies and older joints.', [
    Step('march', 40, 15), Step('sitstand', 30, 25), Step('sideleg', 40, 15), Step('calf', 30, 15), Step('sidebend', 40, 10), Step('chest', 30, 10),
  ], rounds: 2, aim: Aim.mobility, tip: 'Keep a chair next to you. Holding on is allowed.'),
  Workout('neck', 'Neck and shoulders', 'Five minutes against phone neck and laptop shoulders.', [
    Step('chintuck', 40, 10), Step('chest', 40, 10), Step('sidebend', 50, 10), Step('catcow', 40, 10), Step('phone', 20, 0),
  ], rounds: 1, aim: Aim.work, tip: 'Small and gentle. Nothing here should hurt.'),
  Workout('cooldown', 'Stretch after sport', 'Ten calm minutes for legs, hips and back.', [
    Step('quad', 50, 8), Step('hamstring', 60, 8), Step('hipflexor', 60, 8), Step('downdog', 40, 10), Step('kneehug', 45, 8), Step('child', 45, 0),
  ], rounds: 1, aim: Aim.mobility, tip: 'Hold each stretch still for 15 to 20 seconds. No bouncing.'),
  Workout('glutes', 'Glutes and hips', 'For stairs, sprints and a back that thanks you.', [
    Step('sumo', 40, 20), Step('bridge', 40, 20), Step('kickback', 50, 15), Step('sidelunge', 50, 25), Step('sideleg', 50, 15),
  ], rounds: 3, pro: true),
  Workout('arms', 'Arms and shoulders', 'Two light dumbbells or water bottles are enough.', [
    Step('lateral', 35, 20), Step('curl', 40, 20), Step('triceps', 35, 20), Step('press', 35, 25), Step('floorpress', 40, 25),
  ], rounds: 3, pro: true),
  Workout('firstpush', 'Road to a push-up', 'Build up to your first full push-up on the floor.', [
    Step('incline', 35, 30), Step('plank', 30, 25), Step('floorpress', 35, 25), Step('bear', 25, 25), Step('superman', 30, 20),
  ], rounds: 3, pro: true, tip: 'Use a lower surface every two weeks. Twelve clean reps means you are ready.'),
  Workout('abs', 'Core plus', 'Next step after Steady core.', [
    Step('legraise', 35, 25), Step('bicycle', 40, 20), Step('bear', 30, 25), Step('superman', 35, 20), Step('climber', 30, 25),
  ], rounds: 3, pro: true),
  Workout('quiet', 'Quiet cardio', 'A real sweat without one jump. Neighbours approve.', [
    Step('march', 45, 10), Step('squat', 40, 15), Step('jab', 45, 15), Step('sidelunge', 40, 20), Step('stepup', 50, 20),
  ], rounds: 3, pro: true, aim: Aim.burn, tip: 'Swing your arms. They raise your heart rate more than you think.'),
  Workout('tabata', 'Four-minute rounds', 'Twenty seconds hard, ten seconds easy. Short and honest.', [
    Step('squatjump', 20, 10), Step('climber', 20, 10), Step('skater', 20, 10), Step('jack', 20, 10),
  ], rounds: 4, pro: true, aim: Aim.burn, tip: 'Warm up for five minutes first. Skip this one if you are new or unwell.'),
  Workout('court', 'Ready for the court', 'Sideways power and springy ankles for racket and ball games.', [
    Step('skater', 30, 25), Step('lunge', 50, 25), Step('rope', 40, 25), Step('slrdl', 50, 20), Step('plank', 35, 25),
  ], rounds: 3, pro: true),
  Workout('runner', 'Runner strength', 'Two of these a week keep hips and calves ready for the road.', [
    Step('lunge', 50, 20), Step('calf', 45, 15), Step('slrdl', 50, 20), Step('sideleg', 50, 15), Step('bridge', 40, 20), Step('deadbug', 40, 20),
  ], rounds: 2, pro: true),
  Workout('balance', 'Steady on your feet', 'Balance, ankles and focus. Good at 25, golden at 65.', [
    Step('tree', 50, 15), Step('sitstand', 35, 20), Step('sideleg', 50, 15), Step('calf', 35, 15), Step('birddog', 40, 15),
  ], rounds: 2, pro: true, aim: Aim.mobility, tip: 'Stand next to a wall or a heavy table.'),
  Workout('yoga', 'Morning flow', 'Link breath and movement for a soft start.', [
    Step('catcow', 45, 5), Step('downdog', 45, 5), Step('cobra', 40, 5), Step('child', 40, 5), Step('hipflexor', 60, 5), Step('tree', 50, 5), Step('sidebend', 40, 0),
  ], rounds: 1, pro: true, aim: Aim.mobility, tip: 'Breathe in when you open, breathe out when you fold.'),
  Workout('full', 'Whole body 20', 'One session that touches everything.', [
    Step('squat', 40, 20), Step('pushup', 35, 25), Step('row', 40, 20), Step('lunge', 50, 20), Step('press', 35, 25), Step('plank', 35, 25),
  ], rounds: 3, pro: true),
  Workout('spartan', 'Tough one', 'Burpees, pikes and jumps. For well-rested, trained people.', [
    Step('burpee', 30, 30), Step('pike', 30, 30), Step('squatjump', 30, 30), Step('legraise', 35, 25), Step('skater', 30, 30),
  ], rounds: 3, pro: true, aim: Aim.burn, tip: 'Good form decides when the set ends, not the clock.'),
  Workout('closer', 'Closer', 'Hips, core, stamina and pelvic floor, for comfort and confidence in intimacy.', [
    Step('catcow', 40, 10), Step('hipflexor', 60, 10), Step('bridge', 40, 20), Step('deadbug', 40, 20), Step('knees', 25, 25), Step('pelvic', 60, 10),
  ], rounds: 2, pro: true, aim: Aim.couple, tip: 'Pain during intimacy or bladder leaks are common and treatable. A doctor or pelvic physiotherapist can help.'),
];

Workout? workoutOf(String id) {
  for (final w in workouts) {
    if (w.id == id) return w;
  }
  return null;
}

/// Kế hoạch 4 tuần. Mỗi tuần là danh sách 7 ngày; null là ngày nghỉ. Số hiệp tăng dần theo tuần.
class Plan {
  const Plan(this.id, this.name, this.about, this.week, {this.extraRounds = const [0, 0, 1, 1], this.pro = true});
  final String id, name, about;
  final List<String?> week;
  final List<int> extraRounds;
  final bool pro;

  int get days => 28;
  (Workout, int)? day(int i) {
    final id = week[i % 7];
    if (id == null) return null;
    final w = workoutOf(id)!;
    return (w, w.rounds + extraRounds[(i ~/ 7) % 4]);
  }

  int get sessions => [for (var i = 0; i < days; i++) if (week[i % 7] != null) i].length;
}

const plans = [
  Plan('zero', 'Start from zero', 'Three calm sessions a week. For your first month, or your first month back.',
      ['start', null, 'desk', null, 'start', null, null], pro: false),
  Plan('home', 'Stronger at home', 'Legs, upper body and core, with a stretch day between.',
      ['legs', 'evening', 'upper', null, 'core', 'evening', null]),
  Plan('lean', 'Lean and steady', 'Mixes sweat with strength so you keep muscle while losing fat.',
      ['quick', 'legs', null, 'hiit', 'upper', 'evening', null]),
  Plan('job', 'Body for the job', 'Protect your back, knees and neck through the working week.',
      ['lifter', 'desk', 'stand', 'desk', 'core', null, null]),
  Plan('gentleplan', 'Gentle return', 'After a long break, or with joints that complain. Low impact all the way.',
      ['gentle', null, 'neck', 'gentle', null, 'cooldown', null], pro: false, extraRounds: [0, 0, 0, 1]),
  Plan('pushplan', 'My first push-up', 'Step by step from a table edge to the floor.',
      ['firstpush', 'cooldown', null, 'firstpush', 'legs', null, null]),
  Plan('runplan', 'Strong runner', 'Strength and stretching around the runs you already do.',
      ['runner', null, 'cooldown', 'runner', null, null, 'cooldown']),
  Plan('allround', 'All-round athlete', 'Power, strength, core and mobility for people who like variety.',
      ['full', 'yoga', 'court', null, 'abs', 'arms', 'yoga']),
  Plan('noise', 'Small flat, no noise', 'Quiet cardio and strength on one square metre.',
      ['quiet', 'glutes', 'evening', 'quiet', 'arms', null, null]),
  Plan('steady', 'Steady for life', 'Balance, legs and posture, three to four times a week.',
      ['balance', null, 'gentle', 'neck', 'balance', null, null]),
  Plan('two', 'Better together', 'Couple sessions, stamina and flexibility.',
      ['duo', null, 'closer', 'quick', null, 'duo', 'evening']),
];

Plan? planOf(String? id) {
  for (final p in plans) {
    if (p.id == id) return p;
  }
  return null;
}
