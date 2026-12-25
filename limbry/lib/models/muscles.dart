/// Nhóm cơ gọi theo tên đời thường, kèm việc nó làm và khi nào ta dùng tới nó.
enum Muscle {
  neck('Neck', 'Deep neck flexors, neck extensors', 'Holds and turns your head.', 'Looking over your shoulder when you park.'),
  shoulders('Shoulders', 'Deltoids, rotator cuff', 'Lift your arms and keep the shoulder joint centred.', 'Putting a suitcase on a rack.'),
  chest('Chest', 'Pectorals', 'Pushes and brings your arms together in front.', 'Pushing a heavy door or a pram.'),
  biceps('Front of the arms', 'Biceps, brachialis', 'Bends your elbows.', 'Carrying a child or a shopping bag.'),
  triceps('Back of the arms', 'Triceps', 'Straightens your elbows.', 'Pushing yourself up from an armchair.'),
  grip('Forearms & grip', 'Forearm flexors and extensors', 'Closes your hand and steadies your wrist.', 'Opening jars, holding tools.'),
  upperBack('Upper back', 'Lats, trapezius, rhomboids', 'Pulls your arms in and your shoulder blades back.', 'Pulling a door, sitting tall.'),
  lowerBack('Lower back', 'Spinal erectors', 'Keeps your spine long and brings you upright.', 'Bending over a sink, lifting a box.'),
  belly('Belly', 'Rectus abdominis', 'Curls your trunk and stops your back from arching.', 'Getting out of bed.'),
  sides('Sides of the waist', 'Obliques', 'Turn and tilt your trunk, or stop it from turning.', 'Carrying a bag in one hand.'),
  deepCore('Deep core', 'Transverse abdominis, multifidus', 'Wraps your middle like a wide belt.', 'Everything, a moment before you move.'),
  pelvicFloor('Pelvic floor', 'Levator ani and neighbours', 'Carries your organs and closes bladder and bowel.', 'Sneezing, laughing, jumping, sex.'),
  hipFront('Front of the hips', 'Hip flexors', 'Lifts your knee.', 'Climbing stairs, running.'),
  hipSide('Side of the hips', 'Gluteus medius and minimus', 'Keeps your hips level on one leg.', 'Every single step you take.'),
  glutes('Glutes', 'Gluteus maximus', 'Drives your hips forward and up.', 'Standing up, stairs, sprinting.'),
  innerThigh('Inner thighs', 'Adductors', 'Brings your legs together and steadies your hips.', 'Stepping sideways, riding, skating.'),
  quads('Front of the thighs', 'Quadriceps', 'Straightens your knees and brakes you on the way down.', 'Stairs, chairs, landing from a jump.'),
  hamstrings('Back of the thighs', 'Hamstrings', 'Bend your knees and help your hips to extend.', 'Bending down, running fast.'),
  calves('Calves', 'Gastrocnemius, soleus', 'Pushes you off the ground and pumps blood back up.', 'Walking, tiptoes, jumping.'),
  shins('Shins', 'Tibialis anterior', 'Lifts your toes and lets your foot land softly.', 'Walking without stumbling, going downhill.'),
  heart('Heart', 'Heart muscle', 'Pumps blood to every muscle that works.', 'Always. Training makes each beat stronger.');

  const Muscle(this.label, this.latin, this.job, this.daily);
  final String label, latin, job, daily;

  static const source = ('Muscle groups, SEER Training, National Cancer Institute', 'https://training.seer.cancer.gov/anatomy/muscular/groups/');
}

/// Cơ nào làm chính, cơ nào phụ trong một động tác. [stretch] là động tác giãn, cơ chính đang được kéo dài.
class MuscleWork {
  const MuscleWork(this.main, this.help, this.note, {this.stretch = false, this.far = false});
  final List<Muscle> main, help;
  final String note;
  final bool stretch;

  /// Chân làm việc là chân phía xa trên hình.
  final bool far;
}


MuscleWork workOf(String exercise) => muscleWork[exercise]!;

const muscleWork = {
  'squat': MuscleWork([Muscle.quads, Muscle.glutes], [Muscle.innerThigh, Muscle.hamstrings, Muscle.lowerBack, Muscle.deepCore], 'Your thighs brake the way down. Thighs and glutes share the way up.'),
  'lunge': MuscleWork([Muscle.quads, Muscle.glutes], [Muscle.hipSide, Muscle.hamstrings, Muscle.calves, Muscle.deepCore], 'The front leg does most of the work. The side of your hip keeps you from wobbling.'),
  'bridge': MuscleWork([Muscle.glutes], [Muscle.hamstrings, Muscle.deepCore], 'Your glutes lift. If the back of your thighs cramps, bring your heels closer.'),
  'calf': MuscleWork([Muscle.calves], [Muscle.hipSide], 'Straight knees use the big outer calf. Bent knees shift work to the deeper one.'),
  'wallsit': MuscleWork([Muscle.quads], [Muscle.glutes, Muscle.innerThigh], 'Nothing moves, yet your thighs work without a pause.'),
  'stepup': MuscleWork([Muscle.quads, Muscle.glutes], [Muscle.hipSide, Muscle.calves, Muscle.hamstrings], 'The leg on the step lifts your whole body. The lower leg only helps.'),
  'pushup': MuscleWork([Muscle.chest, Muscle.triceps], [Muscle.shoulders, Muscle.belly, Muscle.deepCore, Muscle.glutes], 'Chest and arms push while your middle works like in a plank.'),
  'press': MuscleWork([Muscle.shoulders], [Muscle.triceps, Muscle.upperBack, Muscle.deepCore], 'Shoulders start the lift and the back of your arms finishes it.'),
  'dip': MuscleWork([Muscle.triceps], [Muscle.shoulders, Muscle.chest], 'The back of your arms carries you. Your shoulders should feel stable, not stretched.'),
  'row': MuscleWork([Muscle.upperBack], [Muscle.biceps, Muscle.shoulders, Muscle.lowerBack, Muscle.grip], 'Think of your elbow, not your hand. Then your back does the pulling.'),
  'curl': MuscleWork([Muscle.biceps], [Muscle.grip, Muscle.deepCore], 'The front of your arm works both ways, so lower slowly.'),
  'hinge': MuscleWork([Muscle.hamstrings, Muscle.glutes], [Muscle.lowerBack, Muscle.upperBack, Muscle.grip, Muscle.deepCore], 'The back of your legs lengthens like a spring and pulls you up. Your back only holds its shape.'),
  'plank': MuscleWork([Muscle.belly, Muscle.deepCore], [Muscle.sides, Muscle.shoulders, Muscle.glutes, Muscle.quads], 'Your belly stops your back from sagging. That is its main job in daily life, too.'),
  'deadbug': MuscleWork([Muscle.deepCore, Muscle.belly], [Muscle.hipFront, Muscle.sides], 'Arms and legs try to arch your back. Your deep core says no.'),
  'birddog': MuscleWork([Muscle.lowerBack, Muscle.glutes], [Muscle.deepCore, Muscle.shoulders, Muscle.hipSide], 'One arm and one leg lift while your trunk stays quiet.'),
  'crunch': MuscleWork([Muscle.belly], [Muscle.sides, Muscle.neck], 'The top of your belly curls your ribs toward your hips. Your neck just comes along.'),
  'climber': MuscleWork([Muscle.belly, Muscle.hipFront], [Muscle.shoulders, Muscle.quads, Muscle.deepCore, Muscle.heart], 'A plank with fast knees. The faster you go, the more your heart joins in.'),
  'jack': MuscleWork([Muscle.heart, Muscle.calves], [Muscle.shoulders, Muscle.hipSide, Muscle.innerThigh], 'Your calves bounce, the sides of your hips open the legs and your heart drives it all.'),
  'knees': MuscleWork([Muscle.heart, Muscle.hipFront], [Muscle.calves, Muscle.quads, Muscle.deepCore], 'The front of your hips pulls each knee up. Your middle keeps you tall.'),
  'rope': MuscleWork([Muscle.calves, Muscle.heart], [Muscle.grip, Muscle.shoulders, Muscle.quads], 'Small jumps from your calves. The rope turns from the wrists.'),
  'run': MuscleWork([Muscle.heart, Muscle.calves, Muscle.glutes], [Muscle.quads, Muscle.hamstrings, Muscle.hipFront, Muscle.hipSide, Muscle.deepCore], 'Glutes and calves push you forward, thighs catch you on every landing.'),
  'jab': MuscleWork([Muscle.shoulders, Muscle.sides], [Muscle.triceps, Muscle.chest, Muscle.upperBack, Muscle.calves, Muscle.heart], 'A punch starts at your feet and turns through your waist. The arm comes last.'),
  'catcow': MuscleWork([Muscle.lowerBack, Muscle.belly], [Muscle.neck, Muscle.deepCore], 'Belly and back take turns: one works softly while the other lets go.', stretch: true),
  'hipflexor': MuscleWork([Muscle.hipFront], [Muscle.quads], 'Squeeze the glute of the back leg. That lets the front of the hip open.', stretch: true, far: true),
  'hamstring': MuscleWork([Muscle.hamstrings], [Muscle.calves], 'Tilt from your hips. If only your back rounds, the thighs feel nothing.', stretch: true),
  'child': MuscleWork([Muscle.lowerBack, Muscle.upperBack], [Muscle.glutes, Muscle.shoulders], 'Gravity does the stretching. Your only task is to breathe out.', stretch: true),
  'liftbox': MuscleWork([Muscle.quads, Muscle.glutes], [Muscle.lowerBack, Muscle.upperBack, Muscle.grip, Muscle.deepCore, Muscle.hamstrings], 'Legs lift, arms are hooks, and your back holds still in between.'),
  'desk': MuscleWork([Muscle.lowerBack, Muscle.deepCore], [Muscle.upperBack, Muscle.neck], 'Sitting tall is quiet work. These muscles tire, so change position often.'),
  'pelvic': MuscleWork([Muscle.pelvicFloor], [Muscle.deepCore], 'Lift from the inside. Your belly, buttocks and thighs stay relaxed. Letting go fully is half of the exercise.'),
  'sumo': MuscleWork([Muscle.innerThigh, Muscle.glutes], [Muscle.quads, Muscle.hipSide, Muscle.deepCore], 'Wide feet bring your inner thighs into the lift.'),
  'sidelunge': MuscleWork([Muscle.quads, Muscle.glutes, Muscle.innerThigh], [Muscle.hipSide, Muscle.deepCore], 'The bent leg works while the inner thigh of the straight leg stretches.'),
  'slrdl': MuscleWork([Muscle.hamstrings, Muscle.glutes], [Muscle.hipSide, Muscle.lowerBack, Muscle.calves, Muscle.deepCore], 'One leg does the hinge and your foot and hip make constant small corrections.', far: true),
  'kickback': MuscleWork([Muscle.glutes], [Muscle.hamstrings, Muscle.deepCore], 'A small lift is enough. If your back arches, it has taken over the job.'),
  'sideleg': MuscleWork([Muscle.hipSide], [Muscle.glutes, Muscle.sides], 'This small muscle keeps your knees and hips in line when you walk or run.'),
  'squatjump': MuscleWork([Muscle.quads, Muscle.glutes, Muscle.calves], [Muscle.hamstrings, Muscle.heart, Muscle.deepCore], 'Thighs and glutes load, calves finish the jump. Landing softly is strength work, too.'),
  'incline': MuscleWork([Muscle.chest, Muscle.triceps], [Muscle.shoulders, Muscle.belly], 'The same muscles as a push-up, with less of your weight on them.'),
  'pike': MuscleWork([Muscle.shoulders], [Muscle.triceps, Muscle.upperBack, Muscle.deepCore], 'High hips move the work from your chest to your shoulders.'),
  'lateral': MuscleWork([Muscle.shoulders], [Muscle.upperBack, Muscle.grip], 'The side of your shoulder is small. Light weights are heavy enough.'),
  'triceps': MuscleWork([Muscle.triceps], [Muscle.shoulders, Muscle.deepCore], 'Upper arms stay still, so the back of the arm has to do it alone.'),
  'floorpress': MuscleWork([Muscle.chest, Muscle.triceps], [Muscle.shoulders, Muscle.grip], 'The floor stops your elbows and protects your shoulders.'),
  'superman': MuscleWork([Muscle.lowerBack, Muscle.glutes], [Muscle.upperBack, Muscle.shoulders, Muscle.hamstrings], 'The whole back of your body lifts a little, all at once.'),
  'legraise': MuscleWork([Muscle.belly, Muscle.hipFront], [Muscle.deepCore, Muscle.quads], 'The front of your hips lifts the legs. Your belly keeps your back on the mat.'),
  'bicycle': MuscleWork([Muscle.sides, Muscle.belly], [Muscle.hipFront, Muscle.deepCore], 'Turn your ribs, not just your elbows. Then the sides of your waist work.'),
  'bear': MuscleWork([Muscle.deepCore, Muscle.quads], [Muscle.shoulders, Muscle.belly, Muscle.hipFront], 'Knees hover only a hand above the floor. Your middle and thighs hold you there.'),
  'burpee': MuscleWork([Muscle.heart, Muscle.quads, Muscle.chest], [Muscle.glutes, Muscle.triceps, Muscle.shoulders, Muscle.belly, Muscle.calves], 'Squat, plank and jump in one. Nearly everything takes a turn.'),
  'skater': MuscleWork([Muscle.glutes, Muscle.hipSide], [Muscle.quads, Muscle.calves, Muscle.innerThigh, Muscle.heart], 'The side of your hip catches you on every landing.'),
  'march': MuscleWork([Muscle.hipFront, Muscle.heart], [Muscle.hipSide, Muscle.calves, Muscle.deepCore], 'The lifted leg uses the front of the hip. The standing leg uses the side.'),
  'cobra': MuscleWork([Muscle.belly, Muscle.chest], [Muscle.hipFront], 'Your belly lengthens while your upper back helps you lift. Keep the lift small.', stretch: true),
  'downdog': MuscleWork([Muscle.calves, Muscle.hamstrings], [Muscle.upperBack, Muscle.shoulders], 'Bend your knees a little if your back rounds. Long back first, straight legs later.', stretch: true),
  'quad': MuscleWork([Muscle.quads], [Muscle.hipFront], 'Knees side by side and hips tall make this stretch stronger without pulling harder.', stretch: true),
  'kneehug': MuscleWork([Muscle.lowerBack, Muscle.glutes], [], 'Your hands do the work, so your back can let go.', stretch: true),
  'sidebend': MuscleWork([Muscle.sides], [Muscle.upperBack], 'Grow long first, then bend. The stretch runs from your hip to your armpit.', stretch: true),
  'chest': MuscleWork([Muscle.chest], [Muscle.shoulders, Muscle.biceps], 'Turn your body away from the arm. The stretch belongs in the chest, not inside the shoulder.', stretch: true),
  'chintuck': MuscleWork([Muscle.neck], [Muscle.upperBack], 'Tiny muscles in front of your spine learn to carry your head again.'),
  'tree': MuscleWork([Muscle.hipSide, Muscle.calves], [Muscle.deepCore, Muscle.quads], 'The small wobbles are the exercise. Your ankle and hip learn from each one.'),
  'carry': MuscleWork([Muscle.grip, Muscle.sides], [Muscle.upperBack, Muscle.shoulders, Muscle.deepCore, Muscle.calves], 'Your hands hold on and your waist stops you from tipping.'),
  'phone': MuscleWork([Muscle.neck, Muscle.upperBack], [Muscle.shoulders], 'The further your head hangs forward, the harder these muscles have to hold it.'),
  'counter': MuscleWork([Muscle.chest, Muscle.triceps], [Muscle.shoulders, Muscle.belly], 'A push-up with only part of your weight. The lower the counter, the more your chest has to do.'),
  'singlebridge': MuscleWork([Muscle.glutes, Muscle.hamstrings], [Muscle.hipSide, Muscle.deepCore], 'One side carries your hips alone. The side of that hip stops you from tipping.'),
  'toeraise': MuscleWork([Muscle.shins], [Muscle.hipSide], 'The front of your shin lifts your toes and brakes your foot on every step.'),
  'goodmorning': MuscleWork([Muscle.hamstrings, Muscle.glutes], [Muscle.lowerBack, Muscle.deepCore], 'The back of your legs gets long, then pulls you up. No weight needed to feel it.'),
  'angel': MuscleWork([Muscle.upperBack], [Muscle.shoulders, Muscle.neck], 'The muscles between your shoulder blades pull your arms back and down.'),
  'frontraise': MuscleWork([Muscle.shoulders], [Muscle.chest, Muscle.deepCore, Muscle.grip], 'The front of your shoulder lifts. Your middle stops you from leaning back.'),
  'swing': MuscleWork([Muscle.glutes, Muscle.hamstrings, Muscle.heart], [Muscle.lowerBack, Muscle.grip, Muscle.deepCore, Muscle.shoulders], 'Your hips throw the weight. Your arms are just ropes.'),
  'plankreach': MuscleWork([Muscle.deepCore, Muscle.belly], [Muscle.shoulders, Muscle.sides, Muscle.glutes], 'With one hand gone, your middle has to stop the twist.'),
  'hollow': MuscleWork([Muscle.belly, Muscle.hipFront], [Muscle.deepCore, Muscle.quads], 'Your belly presses your back down while your legs try to lift it.'),
  'heeltap': MuscleWork([Muscle.deepCore], [Muscle.belly, Muscle.hipFront], 'Your deep core keeps your back quiet while one leg travels.'),
  'legextend': MuscleWork([Muscle.quads], [Muscle.hipFront], 'The front of your thigh straightens the knee, with no body weight on it.'),
  'seatmarch': MuscleWork([Muscle.hipFront], [Muscle.deepCore, Muscle.heart], 'The front of your hip lifts the knee. Sitting tall wakes up your middle.'),
  'buttkick': MuscleWork([Muscle.hamstrings, Muscle.calves, Muscle.heart], [Muscle.quads, Muscle.deepCore], 'The back of your thigh pulls the heel up. Your calves keep you bouncing.'),
  'calfstretch': MuscleWork([Muscle.calves], [Muscle.hamstrings], 'A straight back knee stretches the big calf. A bent knee reaches the deeper one.', stretch: true),
  'seatfold': MuscleWork([Muscle.lowerBack], [Muscle.glutes, Muscle.neck], 'Your upper body is the weight. Let it hang and breathe into your back.', stretch: true),
  'reach': MuscleWork([Muscle.upperBack, Muscle.sides], [Muscle.shoulders, Muscle.belly], 'Everything between your hips and your hands gets longer.', stretch: true),
  'sitstand': MuscleWork([Muscle.quads, Muscle.glutes], [Muscle.hamstrings, Muscle.calves, Muscle.deepCore], 'The same muscles as a squat. Sit down slowly and they work twice.'),
};
