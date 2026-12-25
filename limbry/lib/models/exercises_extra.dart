part of 'exercises.dart';

// Đợt nội dung thứ ba: bài nhẹ cho người mới, bài trên ghế, bài cho cẳng chân và lưng trên.

/// Tay chống mặt bếp cao, người thẳng một đường, [sy] là độ cao của vai.
Pose _counter(double sy, {double sag = 0, double bend = 0, double head = 0}) => _plank(sy, sag: sag, bend: bend, head: head, hand: const Offset(.33, .9));

/// Lỗi chổng hông: chân gần thẳng đứng, thân gập về phía mặt bếp.
Pose _counterBow(double hipX, double lean) => Pose(hip: Offset(hipX, .88), lean: lean, handN: const Offset(.33, .9), footN: const Offset(-.6, .08), footF: const Offset(-.62, .08), toeN: 0);

/// Cầu một chân: chân gần đạp sàn, chân xa duỗi lên.
Pose _bridgeOne(double y, Offset far, {double bend = 0, double foot = .42}) {
  final p = _bridge(y, bend: bend, foot: foot);
  return Pose(hip: p.hip, lean: p.lean, bend: bend, head: p.head, handN: p.handN, footN: p.footN, footF: far, toeF: 50);
}

Pose _chair({double lean = 0, double bend = 0, double head = 0, Offset near = const Offset(.4, .07), Offset far = const Offset(.37, .07), Offset hand = const Offset(.06, .52), double toeN = 0, double toeF = 0, double hipX = 0}) =>
    Pose(hip: Offset(hipX, .5), lean: lean, bend: bend, head: head, handN: hand, footN: near, footF: far, toeN: toeN, toeF: toeF);

Pose _calfLean({double hipX = -.1, double lean = 14, double bend = 0, Offset back = const Offset(-.45, .07), double toe = 0}) =>
    Pose(hip: Offset(hipX, .84), lean: lean, bend: bend, handN: const Offset(.33, .9), footN: back, footF: const Offset(.12, .07), toeN: toe, toeF: 0);

Pose _kick(bool near, {double lean = 3, Offset up = const Offset(-.3, .55)}) => Pose(
    hip: const Offset(0, .92), lean: lean, handN: near ? const Offset(.32, 1.16) : const Offset(-.12, .98), handF: near ? const Offset(-.12, .98) : const Offset(.32, 1.16),
    footN: near ? up : const Offset(0, .07), footF: near ? const Offset(0, .07) : up, toeN: near ? -120 : 0, toeF: near ? 0 : -120);

Pose _angel(Offset hand, {double lean = 0, Offset? handF}) => Pose(hip: const Offset(0, .935), lean: lean, handN: hand, handF: handF ?? Offset(-hand.dx, hand.dy), footN: const Offset(.1, .07), footF: const Offset(-.1, .07), kneeN: const Offset(.1, .505), kneeF: const Offset(-.1, .505));

final _extra = <Exercise>[
  Exercise(
    id: 'counter', name: 'Counter push-up', area: Area.push, muscles: 'Chest, back of the arms', gear: 'Kitchen counter or wall', met: 3.5,
    why: 'The friendliest push-up there is. You can do it while the kettle boils.',
    steps: ['Put your hands on a steady counter, a little wider than your shoulders.', 'Step back until your body makes one straight line.', 'Bend your elbows and bring your chest to the edge.', 'Push the counter away.'],
    cues: ['One line from head to heels', 'Elbows point back and out a little', 'Slow down, strong up'],
    guide: [Spot.foot, Spot.hip, Spot.shoulder],
    move: Move([_counter(1.2), _counter(1.06)], prop: Prop.counter),
    mistakes: [
      Mistake('Hips stay behind', Spot.hip, feel: 'You bow to the counter and your arms do very little.', fix: 'Squeeze your glutes and move your chest and hips together.',
          move: Move([_counterBow(-.42, 34), _counterBow(-.46, 48)], prop: Prop.counter)),
      Mistake('Belly hangs through', Spot.back, feel: 'Pinching in the lower back.', fix: 'Pull your ribs toward your belt before you bend your elbows.',
          move: Move([_counter(1.2, sag: .1, bend: -.07), _counter(1.08, sag: .11, bend: -.08)], prop: Prop.counter)),
    ],
    easier: 'Use a wall.', harder: 'Use a sofa edge or a low table.',
  ),
  Exercise(
    id: 'singlebridge', name: 'One-leg bridge', area: Area.legs, muscles: 'Glutes, back of thighs', sides: true, level: 2,
    why: 'Shows which side is weaker and lets you fix it without any weight.',
    steps: ['Lie on your back, one foot on the floor.', 'Stretch the other leg out.', 'Push through your heel and lift your hips.', 'Lower with control.'],
    cues: ['Both hip bones level', 'Push through the heel', 'Ribs stay down'],
    guide: [Spot.shoulder, Spot.hip, Spot.knee],
    move: Move([_bridgeOne(.1, const Offset(.74, .52)), _bridgeOne(.35, const Offset(.66, .8))], prop: Prop.mat),
    mistakes: [
      Mistake('Arching at the top', Spot.back, feel: 'Your lower back works harder than your glutes.', fix: 'Stop when shoulder, hip and knee make a line.',
          move: Move([_bridgeOne(.1, const Offset(.74, .52)), _bridgeOne(.45, const Offset(.7, .86), bend: -.1)], prop: Prop.mat)),
      Mistake('Foot too far away', Spot.knee, feel: 'Cramp in the back of your thigh.', fix: 'Bring your heel closer, so your shin stands upright at the top.',
          move: Move([_bridgeOne(.1, const Offset(.74, .52), foot: .7), _bridgeOne(.26, const Offset(.72, .66), foot: .7)], prop: Prop.mat)),
    ],
    easier: 'Do the bridge with both feet.', harder: 'Hold for three seconds at the top.',
  ),
  Exercise(
    id: 'toeraise', name: 'Toe raise', area: Area.legs, muscles: 'Front of the shins', met: 3,
    why: 'Strong shins lift your toes with every step. That means fewer stumbles and happier runs.',
    steps: ['Stand tall, one hand near a wall.', 'Lift all your toes and the front of both feet.', 'Hold for one second.', 'Lower slowly.'],
    cues: ['Heels stay down', 'Hips stay over your feet', 'Slow on the way down'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: Offset(.04, .87)), const Pose(hip: Offset(-.01, .92), lean: 1, handN: Offset(.03, .87), toeN: 32)]),
    mistakes: [
      Mistake('Hips swing back', Spot.hip, feel: 'You balance instead of using your shins.', fix: 'Lean your back against a wall and keep it there.',
          move: Move([const Pose(hip: _stand, handN: Offset(.04, .87)), const Pose(hip: Offset(-.2, .88), lean: 30, handN: Offset(.26, .9), toeN: 30)])),
      Mistake('Slapping the feet down', Spot.foot, feel: 'Noise, and sore shins later.', fix: 'Count to two on the way down.',
          move: Move([const Pose(hip: _stand, handN: Offset(.04, .87)), const Pose(hip: _stand, handN: Offset(.04, .87), toeN: 20)], beat: .22)),
    ],
    easier: 'Do it sitting on a chair.', harder: 'Lean against a wall with your feet further out.',
  ),
  Exercise(
    id: 'goodmorning', name: 'Good morning', area: Area.pull, muscles: 'Back of thighs, glutes', met: 3.5,
    why: 'Practises bending from the hips with no weight. A great warm-up before lifting.',
    steps: ['Stand tall and cross your arms on your chest.', 'Soften your knees.', 'Push your hips back until your chest looks at the floor.', 'Squeeze your glutes and come up.'],
    cues: ['Hips back first', 'Long back', 'Shins stay upright'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: Offset(.2, 1.27)), const Pose(hip: Offset(-.24, .8), lean: 66, head: -14, handN: Offset(.17, .77))], beat: 1.4),
    mistakes: [
      Mistake('Rolling down with a round back', Spot.back, feel: 'A pull in your back, nothing in your legs.', fix: 'Stop halfway and look at a point two steps ahead of you.',
          move: Move([const Pose(hip: _stand, handN: Offset(.2, 1.27)), const Pose(hip: Offset(-.1, .87), lean: 78, bend: .15, head: 28, handN: Offset(.3, .72))], beat: 1.4)),
      Mistake('Bending the knees a lot', Spot.knee, feel: 'It turns into a squat.', fix: 'Keep your shins still and move only your hips.',
          move: Move([const Pose(hip: _stand, handN: Offset(.2, 1.27)), const Pose(hip: Offset(-.2, .55), lean: 40, handN: Offset(.22, .78))], beat: 1.4)),
    ],
    easier: 'Touch a wall behind you with your hips.', harder: 'Lower for four seconds.',
  ),
  Exercise(
    id: 'angel', name: 'Wall angel', area: Area.pull, muscles: 'Upper back, shoulders', gear: 'Wall', met: 2.8, view: 'front',
    why: 'Wakes up the muscles that hold your shoulders back after a day at a screen.',
    steps: ['Stand with your back against a wall.', 'Raise your arms like a goalkeeper, elbows bent.', 'Slide your hands up as far as they stay close to the wall.', 'Pull your elbows down and squeeze your shoulder blades.'],
    cues: ['Ribs down', 'Shoulders away from your ears', 'Small range is fine'],
    move: Move([_angel(const Offset(.44, 1.5)), _angel(const Offset(.26, 1.86))], front: true, beat: 1.6),
    mistakes: [
      Mistake('Leaning to one side', Spot.back, feel: 'One arm goes higher and your waist folds.', fix: 'Only go as high as your stiffer arm allows.',
          move: Move([_angel(const Offset(.44, 1.5)), _angel(const Offset(.44, 1.74), lean: 12, handF: const Offset(-.16, 1.86))], front: true, beat: 1.6)),
      Mistake('Arms too low', Spot.shoulder, feel: 'You feel nothing between your shoulder blades.', fix: 'Start with your elbows at shoulder height.',
          move: Move([_angel(const Offset(.4, 1.0)), _angel(const Offset(.46, 1.2))], front: true, beat: 1)),
    ],
    easier: 'Do it lying on your back.', harder: 'Pause for five seconds at the bottom.',
  ),
  Exercise(
    id: 'frontraise', name: 'Front raise', area: Area.push, muscles: 'Front of the shoulders', gear: 'Light dumbbells or bottles', met: 3.5,
    why: 'Helps you hold things out in front, from a pan to a baby.',
    steps: ['Stand tall with the weights in front of your thighs.', 'Lift your arms straight ahead.', 'Stop at shoulder height.', 'Lower slowly.'],
    cues: ['Shoulder height is enough', 'Soft elbows', 'Body stays still'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: Offset(.08, .87)), const Pose(hip: _stand, handN: Offset(.51, 1.38))], prop: Prop.dumbbells, beat: 1.3),
    mistakes: [
      Mistake('Leaning back', Spot.back, feel: 'Pressure in the lower back.', fix: 'Take a lighter weight and brace your belly.',
          move: Move([const Pose(hip: _stand, lean: 6, handN: Offset(.14, .87)), const Pose(hip: Offset(.08, .91), lean: -16, bend: -.08, handN: Offset(.42, 1.46))], prop: Prop.dumbbells, beat: .8)),
      Mistake('Lifting too high', Spot.shoulder, feel: 'Pinching on top of your shoulder.', fix: 'Stop when your hands are level with your shoulders.',
          move: Move([const Pose(hip: _stand, handN: Offset(.08, .87)), const Pose(hip: _stand, handN: Offset(.3, 1.8))], prop: Prop.dumbbells, beat: 1.1)),
    ],
    easier: 'One arm at a time.', harder: 'Hold for two seconds at the top.',
  ),
  Exercise(
    id: 'swing', name: 'Hip swing', area: Area.pull, muscles: 'Glutes, back of thighs, heart', gear: 'One dumbbell or bottle', met: 6, level: 3,
    why: 'Power from the hips plus a real sweat, all with one weight.',
    steps: ['Learn the hip hinge first.', 'Hold one weight with both hands and swing it back between your legs.', 'Snap your hips forward and stand tall.', 'Let the weight float to chest height. Your arms only guide it.'],
    cues: ['Hips do the work', 'Stand tall at the top', 'Long back at the bottom'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(-.24, .8), lean: 58, head: -12, handN: Offset(-.08, .62)), const Pose(hip: _stand, handN: Offset(.51, 1.3))], prop: Prop.dumbbells, beat: .75),
    mistakes: [
      Mistake('Squatting the weight up', Spot.knee, feel: 'Your thighs burn and your hips do little.', fix: 'Push your hips back and keep your shins upright.',
          move: Move([const Pose(hip: Offset(-.2, .5), lean: 28, handN: Offset(.1, .5)), const Pose(hip: _stand, handN: Offset(.51, 1.3))], prop: Prop.dumbbells, beat: .75)),
      Mistake('Leaning back at the top', Spot.back, feel: 'A jam in your lower back.', fix: 'Finish like a plank that stands up: glutes and belly tight.',
          move: Move([const Pose(hip: Offset(-.24, .8), lean: 58, head: -12, handN: Offset(-.08, .62)), const Pose(hip: Offset(.12, .9), lean: -22, bend: -.1, handN: Offset(.36, 1.56))], prop: Prop.dumbbells, beat: .75)),
    ],
    easier: 'Do slow hip hinges.', harder: 'A heavier weight, same speed.',
  ),
  Exercise(
    id: 'plankreach', name: 'Plank reach', area: Area.core, muscles: 'Belly, deep core, shoulders', met: 4.5, level: 3,
    why: 'Teaches your middle to stay quiet while your arms move. That is what sport asks for.',
    steps: ['Start in a push-up position with wide feet.', 'Reach one arm forward.', 'Put it down without a sound.', 'Change sides.'],
    cues: ['Hips stay level', 'Slow and quiet', 'Look at the floor'],
    guide: [Spot.foot, Spot.hip, Spot.shoulder],
    move: Move([_plank(.56), _plank(.56, handF: const Offset(.96, .6)), _plank(.56), _plank(.56, hand: const Offset(.96, .6), handF: const Offset(.47, .04))], prop: Prop.mat),
    mistakes: [
      Mistake('Hips shoot up', Spot.hip, feel: 'It gets easy. Your belly has stopped working.', fix: 'Lower your hips into one line, even if you reach less.',
          move: Move([_plank(.52, sag: -.2), _plank(.52, sag: -.24, handF: const Offset(.88, .5))], prop: Prop.mat)),
      Mistake('Back sags', Spot.back, feel: 'Pinching in the lower back.', fix: 'Go to your knees and keep your ribs pulled in.',
          move: Move([_plank(.56, sag: .12, bend: -.07), _plank(.56, sag: .14, bend: -.08, handF: const Offset(.95, .56))], prop: Prop.mat)),
    ],
    easier: 'Tap your shoulder instead of reaching.', harder: 'Bring your feet together.',
  ),
  Exercise(
    id: 'hollow', name: 'Hollow hold', area: Area.core, muscles: 'Belly, front of the hips', met: 3.8, level: 3,
    why: 'Gymnasts build everything on this shape. It makes your whole front strong at once.',
    steps: ['Lie on your back and press it into the floor.', 'Lift your shoulders and both legs a little.', 'Stretch your arms past your ears.', 'Hold, breathe and stay long.'],
    cues: ['Lower back stays glued down', 'Long, not high', 'Breathe in small sips'],
    guide: [Spot.shoulder, Spot.hip, Spot.knee],
    move: Move([_supine(lean: -78, bend: .04, head: 14, handN: const Offset(-.95, .36), footN: const Offset(.83, .3)), _supine(lean: -77, bend: .04, head: 14, handN: const Offset(-.94, .39), footN: const Offset(.82, .33))], beat: 1.6, prop: Prop.mat),
    mistakes: [
      Mistake('Lower back lifts off', Spot.back, feel: 'Your back arches and starts to ache.', fix: 'Raise your legs higher or bend your knees.',
          move: Move([_supine(lean: -84, bend: -.12, handN: const Offset(-.96, .24), footN: const Offset(.86, .16)), _supine(lean: -83, bend: -.12, handN: const Offset(-.96, .26), footN: const Offset(.86, .18))], beat: 1.6, prop: Prop.mat)),
      Mistake('Chin pushed to the chest', Spot.neck, feel: 'A tired, stiff neck.', fix: 'Keep a fist of space under your chin and look at your knees.',
          move: Move([_supine(lean: -72, bend: .06, head: 52, handN: const Offset(-.1, .5), footN: const Offset(.82, .34)), _supine(lean: -71, bend: .06, head: 56, handN: const Offset(-.08, .5), footN: const Offset(.82, .36))], beat: 1.6, prop: Prop.mat)),
    ],
    easier: 'Hug one knee and stretch the other leg.', harder: 'Rock gently back and forth.',
  ),
  Exercise(
    id: 'heeltap', name: 'Heel tap', area: Area.core, muscles: 'Deep core, belly', met: 2.8,
    why: 'A calm first step to a strong middle. Kind to backs that complain about sit-ups.',
    steps: ['Lie on your back with knees above your hips.', 'Breathe out and draw your belly in.', 'Lower one heel until it taps the floor.', 'Bring it back and change sides.'],
    cues: ['Back stays heavy on the mat', 'Move with your breath', 'Knee angle stays the same'],
    guide: [Spot.shoulder, Spot.hip],
    move: Move([
      _supine(handN: const Offset(.02, .05)),
      _supine(handN: const Offset(.02, .05), footN: const Offset(.5, .07), footF: const Offset(.42, .54), toe: 20),
      _supine(handN: const Offset(.02, .05)),
      _supine(handN: const Offset(.02, .05), footF: const Offset(.5, .07)),
    ], prop: Prop.mat),
    mistakes: [
      Mistake('Back arches as the leg goes down', Spot.back, feel: 'A gap opens under your lower back.', fix: 'Lower the heel only halfway.',
          move: Move([_supine(handN: const Offset(.02, .05)), _supine(handN: const Offset(.02, .05), footN: const Offset(.6, .07), footF: const Offset(.42, .54), toe: 20, bend: -.13)], prop: Prop.mat)),
      Mistake('Dropping the leg', Spot.hip, feel: 'The heel lands hard and your hips rock.', fix: 'Count to three on the way down.',
          move: Move([_supine(handN: const Offset(.02, .05)), _supine(handN: const Offset(.02, .05), footN: const Offset(.55, .07), footF: const Offset(.36, .56), toe: 10)], beat: .3, prop: Prop.mat)),
    ],
    easier: 'Keep one foot on the floor all the time.', harder: 'Stretch the leg out just above the floor.',
  ),
  Exercise(
    id: 'legextend', name: 'Seated leg extension', area: Area.legs, muscles: 'Front of the thighs', gear: 'Chair', sides: true, met: 2.8,
    why: 'Strengthens your thighs without any load on your knees. You can do it in a meeting.',
    steps: ['Sit tall near the front of a chair.', 'Straighten one knee and pull your toes toward you.', 'Hold for two seconds.', 'Lower slowly.'],
    cues: ['Sit tall', 'Squeeze above the knee', 'Thigh stays on the seat'],
    guide: [Spot.hip, Spot.shoulder, Spot.neck],
    move: Move([_chair(), _chair(near: const Offset(.84, .56), toeN: 60)], prop: Prop.stool),
    mistakes: [
      Mistake('Leaning back', Spot.back, feel: 'Your trunk swings and the thigh gets help.', fix: 'Hold the seat and lift the leg only as high as you can sit tall.',
          move: Move([_chair(), _chair(lean: -26, bend: .08, near: const Offset(.82, .7), hand: const Offset(-.16, .5), toeN: 60)], prop: Prop.stool)),
      Mistake('Kicking up', Spot.knee, feel: 'The knee snaps straight.', fix: 'Two seconds up, two seconds down.',
          move: Move([_chair(near: const Offset(.28, .1)), _chair(near: const Offset(.85, .54), toeN: 30)], beat: .25, prop: Prop.stool)),
    ],
    easier: 'Lift the foot only halfway.', harder: 'Hang a small bag on your ankle.',
  ),
  Exercise(
    id: 'seatmarch', name: 'Seated march', area: Area.cardio, muscles: 'Front of the hips, heart', gear: 'Chair', met: 2.9,
    why: 'Gets your blood moving when standing is hard, on a train or on a tired day.',
    steps: ['Sit tall near the front of a chair.', 'Lift one knee.', 'Put the foot down softly and lift the other one.', 'Swing your arms and find a rhythm.'],
    cues: ['Tall back', 'Soft feet', 'Arms swing'],
    guide: [Spot.hip, Spot.shoulder, Spot.neck],
    move: Move([_chair(near: const Offset(.36, .27), hand: const Offset(.08, .84)), _chair(far: const Offset(.34, .27), hand: const Offset(.34, .98))], beat: .6, prop: Prop.stool),
    mistakes: [
      Mistake('Slumping back', Spot.back, feel: 'Your lower back rounds with every lift.', fix: 'Move to the front edge of the chair and lift less.',
          move: Move([_chair(lean: -20, bend: .14, near: const Offset(.36, .3), hand: const Offset(-.1, .52)), _chair(lean: -22, bend: .14, far: const Offset(.34, .3), hand: const Offset(-.1, .52))], beat: .6, prop: Prop.stool)),
      Mistake('Stamping', Spot.foot, feel: 'Loud feet and tired shins.', fix: 'Land on the front of your foot first.',
          move: Move([_chair(near: const Offset(.38, .16)), _chair(far: const Offset(.36, .16))], beat: .2, prop: Prop.stool)),
    ],
    easier: 'Only lift your heels.', harder: 'Hold each knee up for two seconds.',
  ),
  Exercise(
    id: 'buttkick', name: 'Heel kicks', area: Area.cardio, muscles: 'Back of thighs, calves, heart', met: 7, level: 2,
    why: 'Warms up the back of your thighs before running and ball games.',
    steps: ['Run on the spot.', 'Bring each heel toward your bottom.', 'Keep your knees pointing down.', 'Stay light on the front of your feet.'],
    cues: ['Knees point down', 'Tall body', 'Quiet landings'],
    guide: [Spot.hip, Spot.neck],
    move: Move([_kick(true), _kick(false)], beat: .32),
    mistakes: [
      Mistake('Folding forward', Spot.back, feel: 'Your back tires before your legs.', fix: 'Look straight ahead and stand tall.',
          move: Move([_kick(true, lean: 26), _kick(false, lean: 26)], beat: .32)),
      Mistake('Feet barely leave the floor', Spot.foot, feel: 'It is just shuffling.', fix: 'Slow down and touch your hand with your heel.',
          move: Move([_kick(true, up: const Offset(-.16, .17)), _kick(false, up: const Offset(-.16, .17))], beat: .25)),
    ],
    easier: 'Walk instead of running.', harder: 'Twenty seconds fast, twenty easy.',
  ),
  Exercise(
    id: 'calfstretch', name: 'Calf stretch', area: Area.mobility, muscles: 'Calves', gear: 'Counter or wall', sides: true, met: 2.3,
    why: 'Loose calves are kind to heels, shins and Achilles tendons.',
    steps: ['Put your hands on a counter or wall.', 'Step one foot far back, toes forward.', 'Press the back heel down with a straight knee.', 'Lean in until you feel a mild pull and breathe.'],
    cues: ['Back heel stays down', 'Toes point forward', 'Hold still'],
    guide: [Spot.foot, Spot.hip],
    move: Move([_calfLean(hipX: -.14, lean: 10), _calfLean(hipX: -.07, lean: 14)], beat: 2.2, prop: Prop.counter),
    mistakes: [
      Mistake('Back heel lifts', Spot.foot, feel: 'The stretch disappears.', fix: 'Bring that foot a little closer.',
          move: Move([_calfLean(hipX: -.06, back: const Offset(-.5, .16), toe: -40), _calfLean(hipX: -.02, back: const Offset(-.48, .18), toe: -42)], beat: 2.2, prop: Prop.counter)),
      Mistake('Hips stay behind', Spot.hip, feel: 'You bend at the waist and your back takes the pull.', fix: 'Bring your belly closer to the counter.',
          move: Move([_calfLean(hipX: -.3, lean: 42, bend: .06), _calfLean(hipX: -.32, lean: 46, bend: .06)], beat: 2.2, prop: Prop.counter)),
    ],
    easier: 'Take a smaller step.', harder: 'Repeat with a slightly bent knee for the deeper calf.',
  ),
  Exercise(
    id: 'seatfold', name: 'Seated fold', area: Area.mobility, muscles: 'Lower back, glutes', gear: 'Chair', met: 2,
    why: 'Thirty seconds of quiet for your back, right at your desk.',
    steps: ['Sit with your feet flat and a little apart.', 'Breathe out and roll your chest onto your thighs.', 'Let your arms and head hang.', 'Come up slowly with a hand on your thighs.'],
    cues: ['Let your head hang', 'Feet flat', 'Come up slowly'],
    move: Move([_chair(lean: 60, bend: .06, head: 20, hand: const Offset(.42, .3)), _chair(lean: 88, bend: .1, head: 34, hand: const Offset(.44, .1))], beat: 2.4, prop: Prop.stool),
    mistakes: [
      Mistake('Looking forward', Spot.neck, feel: 'A pinched neck.', fix: 'Look at your shoes and let your head be heavy.',
          move: Move([_chair(lean: 60, head: -40, hand: const Offset(.42, .3)), _chair(lean: 84, head: -58, hand: const Offset(.44, .12))], beat: 2.4, prop: Prop.stool)),
      Mistake('Jumping up', Spot.back, feel: 'Dizzy for a moment.', fix: 'Take three breaths to come up.',
          move: Move([_chair(lean: 88, bend: .1, head: 34, hand: const Offset(.44, .1)), _chair(lean: -4)], beat: .35, prop: Prop.stool)),
    ],
    easier: 'Rest your arms on your thighs.', harder: 'Put one ankle on the other knee for a hip stretch.',
  ),
  Exercise(
    id: 'reach', name: 'Big reach', area: Area.mobility, muscles: 'Upper back, sides of the waist', met: 2.3,
    why: 'The stretch your body asks for when you wake up. It opens everything that sitting folds.',
    steps: ['Stand with your feet under your hips.', 'Breathe in and reach both hands to the ceiling.', 'Grow as long as you can, up to your toes if you like.', 'Breathe out and let your arms sink.'],
    cues: ['Ribs down', 'Shoulders soft', 'Breathe with the movement'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: Offset(.1, .87)), const Pose(hip: Offset(.02, .98), handN: Offset(.06, 1.97), footN: Offset(.03, .14), footF: Offset(-.01, .14), toeN: -34)], beat: 2),
    mistakes: [
      Mistake('Bending backwards', Spot.back, feel: 'Pressure in your lower back.', fix: 'Pull your ribs down and reach up, not back.',
          move: Move([const Pose(hip: _stand, handN: Offset(.1, .87)), const Pose(hip: Offset(.1, .91), lean: -24, bend: -.12, handN: Offset(-.36, 1.78))], beat: 2)),
      Mistake('Head pokes forward', Spot.neck, feel: 'Your neck gets short and tight.', fix: 'Keep your ears between your upper arms.',
          move: Move([const Pose(hip: _stand, handN: Offset(.1, .87)), const Pose(hip: _stand, lean: 6, bend: .05, head: 40, handN: Offset(.2, 1.86))], beat: 2)),
    ],
    easier: 'Do it sitting.', harder: 'Hold one wrist and lean a little to the side.',
  ),
];
