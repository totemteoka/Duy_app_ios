part of 'exercises.dart';

// Đợt nội dung thứ hai. Cùng quy tắc với exercises.dart: mỗi động tác có hình đúng và ít nhất hai lỗi.

const _down = Offset(.05, .86);
const _hipsN = Offset(.2, .98), _hipsF = Offset(-.2, .98);

Pose _wide(Offset hip, Offset kneeN, Offset kneeF, {double lean = 0}) => Pose(
    hip: hip, lean: lean, torso: hip.dy > .7 ? .5 : .45, handN: hip + const Offset(.03, .27), handF: hip + const Offset(-.03, .27),
    footN: const Offset(.36, .07), footF: const Offset(-.36, .07), kneeN: kneeN, kneeF: kneeF);

Pose _side(Offset hip, Offset? knee, {double lean = 0}) => Pose(
    hip: hip, lean: lean, handN: hip + const Offset(.03, .27), handF: hip + const Offset(-.03, .27),
    footN: const Offset(.44, .07), footF: const Offset(-.46, .07), kneeN: knee);

/// Nằm sấp, đầu bên phải.
Pose _prone({double lean = 90, double bend = 0, double head = -5, Offset hand = const Offset(.84, .06), Offset foot = const Offset(-1.0, .09), double hipY = .1}) =>
    Pose(hip: Offset(-.15, hipY), lean: lean, bend: bend, head: head, handN: hand, footN: foot, footF: foot + const Offset(.02, 0), toeN: -110);

/// Chữ V úp: chống tay, hông cao.
Pose _tent(Offset hip, double lean, {double head = 0, double bend = 0, Offset hand = const Offset(.44, .05), Offset foot = const Offset(-.42, .1), Offset? far, double toe = -35}) =>
    Pose(hip: hip, lean: lean, head: head, bend: bend, handN: hand, footN: foot, footF: far ?? foot, toeN: toe);

Pose _bear({double hipY = .55, double bend = 0, double head = 0, Offset foot = const Offset(-.6, .12), Offset? tap}) =>
    Pose(hip: Offset(-.25, hipY), lean: 88 + (hipY - .55) * 110, bend: bend, head: head, handN: const Offset(.21, .04), handF: tap, footN: foot, footF: foot, toeN: -55);

Pose _sit({double hipX = 0, double lean = 0, double bend = 0, double head = 0, Offset hand = const Offset(.3, .55), Offset foot = const Offset(.4, .07)}) =>
    Pose(hip: Offset(hipX, .5), lean: lean, bend: bend, head: head, handN: hand, footN: foot, footF: foot - const Offset(.03, 0));

Pose _tree({double lean = 0, Offset hip = const Offset(-.02, .92), Offset foot = const Offset(-.01, .36), Offset knee = const Offset(-.4, .55), bool up = false}) => Pose(
    hip: hip, lean: lean,
    handN: hip + (up ? const Offset(.04, .98) : const Offset(.03, .33)), handF: hip + (up ? const Offset(-.04, .98) : const Offset(-.03, .33)),
    footN: const Offset(.05, .07), footF: foot, kneeF: knee);

/// Bốn nhịp bước đi, tay xách đồ buông dọc thân.
List<Pose> _carryWalk({double lean = 1, double bend = 0, double head = 0, double hand = .05}) => [
      for (final (a, b, ta, tb, y) in const [
        (Offset(-.2, .13), Offset(.24, .07), -30.0, 8.0, .9),
        (Offset(.02, .16), Offset(0, .07), -12.0, 0.0, .92),
        (Offset(.24, .07), Offset(-.2, .13), 8.0, -30.0, .9),
        (Offset(0, .07), Offset(.02, .16), 0.0, -12.0, .92),
      ])
        Pose(hip: Offset(0, y), lean: lean, bend: bend, head: head, handN: Offset(hand, y - .06), footN: a, footF: b, toeN: ta, toeF: tb),
    ];

Pose _marchPose(bool near, {double lean = 0, double up = .5, double hip = .92}) {
  final raised = Offset(up > .3 ? .24 : .06, up), floor = const Offset(0, .07);
  return Pose(
      hip: Offset(0, hip), lean: lean, handN: near ? const Offset(-.12, .98) : const Offset(.32, 1.18), handF: near ? const Offset(.32, 1.18) : const Offset(-.12, .98),
      footN: near ? raised : floor, footF: near ? floor : raised);
}

const _jumpUp = Pose(hip: Offset(.02, 1.16), handN: Offset(.1, 1.98), footN: Offset(.04, .31), footF: Offset(0, .31), toeN: -45);
const _low = Pose(hip: Offset(-.26, .54), lean: 38, head: -20, handN: Offset(-.12, .62));
const _handsDown = Pose(hip: Offset(-.12, .44), lean: 74, head: -20, handN: Offset(.46, .05));

final _more = <Exercise>[
  // Chân và mông
  Exercise(
    id: 'sumo', name: 'Sumo squat', area: Area.legs, muscles: 'Inner thighs, glutes', view: 'front', met: 5,
    why: 'A wide stance shares the work with your inner thighs and is often kinder to stiff ankles.',
    steps: ['Step your feet wide, toes turned out.', 'Lower straight down between your heels.', 'Push your knees out over your toes.', 'Squeeze your glutes to stand up.'],
    cues: ['Knees chase the little toes', 'Tall chest', 'Whole foot on the floor'],
    move: Move([_wide(const Offset(0, .85), const Offset(.25, .47), const Offset(-.25, .47)), _wide(const Offset(0, .5), const Offset(.43, .46), const Offset(-.43, .46))], front: true),
    mistakes: [
      Mistake('Knees fall inward', Spot.knee, feel: 'Strain on the inside of the knees.', fix: 'Turn your toes a little less and press your knees out before you go down.',
          move: Move([_wide(const Offset(0, .85), const Offset(.25, .47), const Offset(-.25, .47)), _wide(const Offset(0, .52), const Offset(.17, .44), const Offset(-.17, .44))], front: true)),
      Mistake('Shifting to one side', Spot.hip, feel: 'One leg gets tired long before the other.', fix: 'Go lighter, slow down, and watch yourself in a mirror.',
          move: Move([_wide(const Offset(0, .85), const Offset(.25, .47), const Offset(-.25, .47)), _wide(const Offset(.17, .52), const Offset(.46, .46), const Offset(-.28, .4), lean: 13)], front: true)),
    ],
    easier: 'Go only half way down.', harder: 'Hold one dumbbell with both hands, or pulse at the bottom.',
  ),
  Exercise(
    id: 'sidelunge', name: 'Side lunge', area: Area.legs, muscles: 'Thighs, glutes, groin', view: 'front', sides: true, level: 2, met: 5,
    why: 'Sport and daily life go sideways too. This keeps your groin strong and flexible.',
    steps: ['Stand with your feet very wide.', 'Sit back into one hip and bend that knee.', 'Keep the other leg long.', 'Push the floor away to come back.'],
    cues: ['Sit back, not only down', 'Long leg stays long', 'Both feet flat'],
    move: Move([_side(const Offset(0, .84), null), _side(const Offset(.26, .55), const Offset(.49, .47))], front: true),
    mistakes: [
      Mistake('Knee dives in', Spot.knee, feel: 'A pinch on the inside of the bent knee.', fix: 'Point the knee where your second toe points and take a smaller range.',
          move: Move([_side(const Offset(0, .84), null), _side(const Offset(.24, .56), const Offset(.27, .4))], front: true)),
      Mistake('Bending both legs', Spot.hip, feel: 'It turns into a squat and the groin gets no stretch.', fix: 'Shift your weight fully over one foot. The other leg just reaches.',
          move: Move([_side(const Offset(0, .84), null), _side(const Offset(.02, .56), const Offset(.4, .5))], front: true)),
    ],
    easier: 'Hold a door frame and go half as deep.', harder: 'Start with feet together and step out each time.',
  ),
  Exercise(
    id: 'slrdl', name: 'Single-leg hinge', area: Area.legs, muscles: 'Hamstrings, glutes, balance', sides: true, level: 3, gear: 'Dumbbells, optional', met: 4.5,
    why: 'Strong hamstrings and steady ankles in one move. Runners and footballers love it.',
    steps: ['Stand on one leg with a soft knee.', 'Tip forward from the hip and send the other leg back.', 'Stop when your back is nearly level with the floor.', 'Drive your hip forward to stand.'],
    cues: ['Head to heel moves as one piece', 'Hips face the floor', 'Slow down, slow up'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: _down), const Pose(hip: Offset(-.05, .89), lean: 74, head: -14, handN: Offset(.38, .49), footN: Offset(-.88, .72), footF: Offset(0, .07), toeN: -100, toeF: 0)], beat: 1.5, prop: Prop.dumbbells),
    mistakes: [
      Mistake('Back rounds', Spot.back, feel: 'A pull in the lower back instead of the back of your thigh.', fix: 'Reach your chest forward and stop earlier.',
          move: Move([const Pose(hip: _stand, handN: _down), const Pose(hip: Offset(-.05, .89), lean: 80, bend: .13, head: 22, handN: Offset(.36, .42), footN: Offset(-.7, .5), footF: Offset(0, .07), toeN: -80, toeF: 0)], beat: 1.5, prop: Prop.dumbbells)),
      Mistake('Standing knee bends too much', Spot.knee, feel: 'Front of the thigh burns, balance gets shaky.', fix: 'Set a small bend at the start and keep it the same all the way.',
          move: Move([const Pose(hip: _stand, handN: _down), const Pose(hip: Offset(-.14, .64), lean: 58, handN: Offset(.28, .4), footN: Offset(-.8, .36), footF: Offset(0, .07), toeN: -80, toeF: 0)], beat: 1.5, prop: Prop.dumbbells)),
    ],
    easier: 'Keep the back toes on the floor like a kickstand.', harder: 'Hold a dumbbell in the hand opposite your standing leg.',
  ),
  Exercise(
    id: 'kickback', name: 'Donkey kick', area: Area.legs, muscles: 'Glutes', sides: true, met: 3.5,
    why: 'Wakes up glutes that sleep on a chair all day, without loading your knees much.',
    steps: ['Start on hands and knees.', 'Keep one knee bent and lift that leg back.', 'Stop when your thigh is level with your back.', 'Lower with control.'],
    cues: ['Belly gently tight', 'Move from the hip', 'Press the ceiling with your heel'],
    guide: [Spot.hip, Spot.neck],
    move: Move([_allFours(), _allFours(foot: const Offset(-.68, .9))], prop: Prop.mat),
    mistakes: [
      Mistake('Lower back arches', Spot.back, feel: 'The squeeze lands in your lower back.', fix: 'Lift less. Your thigh only needs to reach the line of your back.',
          move: Move([_allFours(bend: -.03), _allFours(foot: const Offset(-.55, 1.08), bend: -.13, head: -28)], prop: Prop.mat)),
      Mistake('Looking up', Spot.neck, feel: 'A tight neck after a few reps.', fix: 'Look at the floor between your hands.',
          move: Move([_allFours(head: -48), _allFours(foot: const Offset(-.68, .9), head: -55)], prop: Prop.mat)),
    ],
    easier: 'Rest on your forearms.', harder: 'Hold for 3 seconds at the top.',
  ),
  Exercise(
    id: 'sideleg', name: 'Standing side leg raise', area: Area.legs, muscles: 'Side of the hips', view: 'front', sides: true, met: 3,
    why: 'Strong hip sides keep your pelvis level when you walk, run and climb stairs.',
    steps: ['Stand tall and hold a chair if you like.', 'Lift one leg out to the side.', 'Stop before your body starts to lean.', 'Lower slowly.'],
    cues: ['Toes face ahead', 'Small and slow', 'Stay tall'],
    move: Move([const Pose(hip: _stand, handN: _hipsN, handF: _hipsF, footN: Offset(.1, .07), footF: Offset(-.08, .07)), const Pose(hip: Offset(-.02, .92), handN: Offset(.18, .98), handF: Offset(-.22, .98), footN: Offset(.58, .3), footF: Offset(-.08, .07))], front: true),
    mistakes: [
      Mistake('Leaning away', Spot.back, feel: 'Your waist works, your hip does not.', fix: 'Lift half as high and keep your head over your standing foot.',
          move: Move([const Pose(hip: _stand, handN: _hipsN, handF: _hipsF, footN: Offset(.1, .07), footF: Offset(-.08, .07)), const Pose(hip: Offset(.02, .91), lean: -28, handN: Offset(.14, 1.04), handF: Offset(-.26, .98), footN: Offset(.72, .46), footF: Offset(-.08, .07))], front: true)),
      Mistake('Swinging the leg', Spot.hip, feel: 'It flies up, and nothing burns.', fix: 'Count two up and three down.',
          move: Move([const Pose(hip: _stand, handN: _hipsN, handF: _hipsF, footN: Offset(-.12, .12), footF: Offset(-.08, .07)), const Pose(hip: Offset(0, .92), lean: -10, handN: _hipsN, handF: _hipsF, footN: Offset(.86, .66), footF: Offset(-.08, .07))], beat: .45, front: true)),
    ],
    easier: 'Do it lying on your side.', harder: 'Put a band around your ankles.',
  ),
  Exercise(
    id: 'squatjump', name: 'Squat jump', area: Area.cardio, muscles: 'Thighs, calves, heart', level: 3, met: 8,
    why: 'Builds the spring you need for sprints, stairs and jumping games.',
    steps: ['Squat down with your arms back.', 'Jump up and reach for the ceiling.', 'Land on soft knees, toes first, then heels.', 'Take a breath and reset.'],
    cues: ['Land quietly', 'Knees over toes', 'Quality before height'],
    move: Move([_low, _jumpUp], beat: .6),
    mistakes: [
      Mistake('Landing on stiff legs', Spot.knee, feel: 'A loud thud and sore knees.', fix: 'Land as if someone is asleep downstairs. Bend hips and knees together.',
          move: Move([const Pose(hip: Offset(0, .93), handN: Offset(.2, .95)), _jumpUp], beat: .5)),
      Mistake('Chest falls forward', Spot.back, feel: 'Your lower back catches the landing.', fix: 'Look at a point on the wall and keep your chest up.',
          move: Move([const Pose(hip: Offset(-.2, .6), lean: 72, bend: .1, head: 10, handN: Offset(.2, .4)), _jumpUp], beat: .6)),
    ],
    easier: 'Rise onto your toes instead of jumping.', harder: 'Jump forward, then walk back.',
  ),

  // Ngực, vai, tay
  Exercise(
    id: 'incline', name: 'Raised push-up', area: Area.push, muscles: 'Chest, shoulders, triceps', gear: 'Step, bench or sturdy table', met: 3.8,
    why: 'The friendliest road to your first floor push-up. The higher your hands, the easier it is.',
    steps: ['Put your hands on something that cannot slide.', 'Walk your feet back until your body is one line.', 'Bend your elbows and bring your chest to the edge.', 'Push away and breathe out.'],
    cues: ['One straight plank', 'Elbows angle back', 'Chest arrives first'],
    guide: [Spot.foot, Spot.hip, Spot.neck],
    move: Move([_plank(.8, hand: const Offset(.42, .33)), _plank(.5, hand: const Offset(.42, .33))], prop: Prop.step),
    mistakes: [
      Mistake('Hips sag', Spot.back, feel: 'Pressure in the lower back.', fix: 'Squeeze your glutes before each rep, or use a higher surface.',
          move: Move([_plank(.8, sag: .13, bend: -.07, hand: const Offset(.42, .33)), _plank(.52, sag: .13, bend: -.08, hand: const Offset(.42, .33))], prop: Prop.step)),
      Mistake('Head reaches down first', Spot.neck, feel: 'A tight neck, and your chest never gets close.', fix: 'Look a little ahead of your hands and make a long neck.',
          move: Move([_plank(.8, head: 35, hand: const Offset(.42, .33)), _plank(.6, head: 48, hand: const Offset(.42, .33))], prop: Prop.step)),
    ],
    easier: 'Use a kitchen counter or a wall.', harder: 'Move to a lower step every two weeks.',
  ),
  Exercise(
    id: 'pike', name: 'Pike push-up', area: Area.push, muscles: 'Shoulders, triceps', level: 3, met: 4.5,
    why: 'Shoulder strength with no weights at all.',
    steps: ['From a push-up, walk your feet in and lift your hips.', 'Look back toward your feet.', 'Lower the top of your head between your hands.', 'Push the floor away.'],
    cues: ['Hips stay high', 'Heels light', 'Slow on the way down'],
    move: Move([_tent(const Offset(-.1, .85), 131), _tent(const Offset(-.05, .76), 147, hand: const Offset(.44, .05))], prop: Prop.mat),
    mistakes: [
      Mistake('Hips drop', Spot.hip, feel: 'It turns into a normal push-up.', fix: 'Walk your feet closer to your hands.',
          move: Move([_tent(const Offset(-.1, .85), 131), _tent(const Offset(-.02, .5), 112)], prop: Prop.mat)),
      Mistake('Looking forward', Spot.neck, feel: 'A pinched neck under load.', fix: 'Tuck your chin and look at your knees.',
          move: Move([_tent(const Offset(-.1, .85), 131, head: -55), _tent(const Offset(-.05, .76), 147, head: -60)], prop: Prop.mat)),
    ],
    easier: 'Hold the top position for 20 seconds.', harder: 'Put your feet on a low step.',
  ),
  Exercise(
    id: 'lateral', name: 'Lateral raise', area: Area.push, muscles: 'Side of the shoulders', view: 'front', gear: 'Light dumbbells or bottles', met: 3.5,
    why: 'Gives shoulders shape and helps you lift your arms without tiring.',
    steps: ['Stand tall with light weights at your sides.', 'Raise your arms out with soft elbows.', 'Stop at shoulder height.', 'Lower for three seconds.'],
    cues: ['Lead with your elbows', 'Shoulders away from ears', 'Light is right'],
    move: Move([_standFront(), const Pose(hip: _stand, handN: Offset(.7, 1.34), handF: Offset(-.7, 1.34), footN: Offset(.1, .07), footF: Offset(-.1, .07))], front: true, swing: true, prop: Prop.dumbbells),
    mistakes: [
      Mistake('Going too high', Spot.shoulder, feel: 'A pinch at the top of the shoulder.', fix: 'Stop when your hands are level with your shoulders.',
          move: Move([_standFront(), const Pose(hip: _stand, handN: Offset(.5, 1.82), handF: Offset(-.5, 1.82), footN: Offset(.1, .07), footF: Offset(-.1, .07))], front: true, swing: true, prop: Prop.dumbbells)),
      Mistake('Swinging side to side', Spot.back, feel: 'Your body rocks to get the weight up.', fix: 'Choose a lighter weight. Shoulders are small muscles.',
          move: Move([const Pose(hip: _stand, lean: -9, handN: Offset(.2, .87), handF: Offset(-.32, .88), footN: Offset(.1, .07), footF: Offset(-.1, .07)), const Pose(hip: Offset(-.03, .92), lean: 12, handN: Offset(.72, 1.2), handF: Offset(-.55, 1.5), footN: Offset(.1, .07), footF: Offset(-.1, .07))], beat: .6, front: true, swing: true, prop: Prop.dumbbells)),
    ],
    easier: 'Bend your elbows to 90°.', harder: 'Pause for 2 seconds at the top.',
  ),
  Exercise(
    id: 'triceps', name: 'Overhead triceps', area: Area.push, muscles: 'Back of the arms', gear: 'One dumbbell or bottle', met: 3.5,
    why: 'Triceps are two thirds of your upper arm and do the work in every push.',
    steps: ['Hold one weight above your head with both hands.', 'Bend your elbows and lower it behind your head.', 'Keep your upper arms close to your ears.', 'Straighten your arms.'],
    cues: ['Elbows point ahead', 'Ribs down', 'Slow and quiet'],
    move: Move([const Pose(hip: _stand, handN: Offset(.03, 1.9)), const Pose(hip: _stand, handN: Offset(-.22, 1.52))], prop: Prop.dumbbells),
    mistakes: [
      Mistake('Back arches', Spot.back, feel: 'Squeezing in your lower back.', fix: 'Tighten your belly and stand with one foot in front.',
          move: Move([const Pose(hip: Offset(.05, .92), lean: -10, bend: -.07, handN: Offset(-.04, 1.88)), const Pose(hip: Offset(.1, .91), lean: -22, bend: -.11, handN: Offset(-.36, 1.44))], prop: Prop.dumbbells)),
      Mistake('Elbows drop forward', Spot.elbow, feel: 'Your shoulders take over.', fix: 'Imagine your upper arms are glued beside your ears.',
          move: Move([const Pose(hip: _stand, handN: Offset(.08, 1.89)), const Pose(hip: _stand, handN: Offset(.16, 1.55))], prop: Prop.dumbbells)),
    ],
    easier: 'Sit on a chair with a back.', harder: 'Use one arm at a time.',
  ),
  Exercise(
    id: 'floorpress', name: 'Floor press', area: Area.push, muscles: 'Chest, triceps', gear: 'Dumbbells or bottles', met: 3.8,
    why: 'A bench press without the bench. The floor stops your elbows from going too deep.',
    steps: ['Lie on your back with bent knees.', 'Hold the weights above your chest.', 'Lower until your elbows softly touch the floor.', 'Press back up.'],
    cues: ['Wrists above elbows', 'Soft touch, no bounce', 'Feet flat'],
    move: Move([_supine(footN: const Offset(.42, .07), toe: 0), _supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.27, .32))], prop: Prop.dumbbells),
    mistakes: [
      Mistake('Weights drift over your face', Spot.shoulder, feel: 'Shaky arms and tired shoulders.', fix: 'Finish with your hands above the middle of your chest.',
          move: Move([_supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.82, .48)), _supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.6, .34))], prop: Prop.dumbbells)),
      Mistake('Big arch in the back', Spot.back, feel: 'Pressure in the lower back.', fix: 'Press your whole foot into the floor and let your ribs drop.',
          move: Move([_supine(footN: const Offset(.42, .07), toe: 0, bend: -.12), _supine(footN: const Offset(.42, .07), toe: 0, bend: -.12, handN: const Offset(-.27, .34))], prop: Prop.dumbbells)),
    ],
    easier: 'Press one arm at a time.', harder: 'Lower for four seconds.',
  ),

  // Lưng và bụng
  Exercise(
    id: 'superman', name: 'Superman', area: Area.pull, muscles: 'Lower back, glutes, upper back', met: 3,
    why: 'Strengthens the whole back line that holds you upright at a desk.',
    steps: ['Lie on your front, arms ahead.', 'Lift your arms, chest and legs a hand\'s width.', 'Hold for two breaths.', 'Lower gently.'],
    cues: ['Long, not high', 'Eyes on the floor', 'Squeeze your glutes'],
    move: Move([_prone(), _prone(lean: 77, bend: -.03, head: 4, hand: const Offset(.8, .34), foot: const Offset(-.98, .24))], beat: 1.5, prop: Prop.mat),
    mistakes: [
      Mistake('Lifting too high', Spot.back, feel: 'A sharp squeeze in the lower back.', fix: 'Think of reaching far, not up. A small lift is enough.',
          move: Move([_prone(), _prone(lean: 52, bend: -.13, head: -20, hand: const Offset(.62, .74), foot: const Offset(-.88, .5))], beat: .8, prop: Prop.mat)),
      Mistake('Neck bent back', Spot.neck, feel: 'A tight neck.', fix: 'Keep your nose pointing at the mat.',
          move: Move([_prone(head: -45), _prone(lean: 77, bend: -.03, head: -62, hand: const Offset(.8, .34), foot: const Offset(-.98, .24))], beat: 1.5, prop: Prop.mat)),
    ],
    easier: 'Lift only one arm and the opposite leg.', harder: 'Hold for 20 seconds.',
  ),
  Exercise(
    id: 'legraise', name: 'Lying leg raise', area: Area.core, muscles: 'Lower belly, hip flexors', level: 2, met: 3.8,
    why: 'Teaches your belly to hold your back still while your legs move.',
    steps: ['Lie on your back, hands beside your hips.', 'Press your lower back into the mat.', 'Lift both legs until they point up.', 'Lower slowly and stop before your back lifts.'],
    cues: ['Back glued down', 'Three seconds down', 'Breathe out as you lift'],
    move: Move([
      for (final f in const [Offset(.83, .26), Offset(.58, .72), Offset(.08, .95), Offset(.58, .72)]) _supine(handN: const Offset(.02, .05), footN: f),
    ], beat: .8, smooth: false, prop: Prop.mat),
    mistakes: [
      Mistake('Back lifts off the mat', Spot.back, feel: 'Your lower back aches before your belly works.', fix: 'Stop higher, or bend your knees.',
          move: Move([
            for (final f in const [Offset(.86, .1), Offset(.58, .72), Offset(.08, .95), Offset(.58, .72)]) _supine(handN: const Offset(.02, .05), footN: f, bend: -.13),
          ], beat: .8, smooth: false, prop: Prop.mat)),
      Mistake('Head and shoulders tense up', Spot.neck, feel: 'A sore neck the next day.', fix: 'Let your head rest. If it lifts, the move is still too hard.',
          move: Move([
            for (final f in const [Offset(.83, .2), Offset(.58, .72), Offset(.08, .95), Offset(.58, .72)]) _supine(handN: const Offset(.02, .05), footN: f, lean: -78, bend: .04, head: 48),
          ], beat: .8, smooth: false, prop: Prop.mat)),
    ],
    easier: 'Bend your knees or lift one leg at a time.', harder: 'Stop for 2 seconds just above the floor.',
  ),
  Exercise(
    id: 'bicycle', name: 'Bicycle crunch', area: Area.core, muscles: 'Belly, sides of the waist', level: 2, met: 4,
    why: 'Front and sides of your core in one smooth move.',
    steps: ['Lie down, fingertips behind your ears.', 'Lift your shoulders and both knees.', 'Turn your chest toward one knee as the other leg reaches out.', 'Change sides slowly.'],
    cues: ['Turn the chest, not the elbow', 'Slow pedals', 'Long back leg'],
    move: Move([_supine(lean: -68, bend: .05, handN: const Offset(-.53, .42), footN: const Offset(.84, .28), footF: const Offset(.32, .46)), _supine(lean: -68, bend: .05, handN: const Offset(-.53, .42), footN: const Offset(.32, .46), footF: const Offset(.84, .28))], beat: .9, prop: Prop.mat),
    mistakes: [
      Mistake('Pulling your head', Spot.neck, feel: 'Neck strain.', fix: 'Keep a fist of space under your chin and barely touch your ears.',
          move: Move([_supine(lean: -70, bend: .05, head: 58, handN: const Offset(-.4, .5), footN: const Offset(.84, .28), footF: const Offset(.32, .46)), _supine(lean: -70, bend: .05, head: 62, handN: const Offset(-.4, .5), footN: const Offset(.32, .46), footF: const Offset(.84, .28))], beat: .9, prop: Prop.mat)),
      Mistake('Racing', Spot.back, feel: 'Your back rocks and your belly rests.', fix: 'Take two full seconds for each side.',
          move: Move([_supine(lean: -84, bend: -.1, handN: const Offset(-.6, .3), footN: const Offset(.86, .14), footF: const Offset(.3, .5)), _supine(lean: -84, bend: -.1, handN: const Offset(-.6, .3), footN: const Offset(.3, .5), footF: const Offset(.86, .14))], beat: .28, prop: Prop.mat)),
    ],
    easier: 'Keep your feet on the floor and only turn.', harder: 'Hold each turn for 2 seconds.',
  ),
  Exercise(
    id: 'bear', name: 'Bear hold', area: Area.core, muscles: 'Core, shoulders, thighs', level: 2, met: 4,
    why: 'Looks easy, is not. Trains your whole middle without any bending of the back.',
    steps: ['Start on hands and knees, toes tucked.', 'Lift your knees two fingers off the floor.', 'Tap one shoulder, then the other, without swaying.', 'Keep breathing.'],
    cues: ['Knees hover low', 'Back like a table', 'Quiet hips'],
    guide: [Spot.hip, Spot.neck],
    move: Move([_bear(), _bear(tap: const Offset(.1, .5)), _bear(), _bear(tap: const Offset(.21, .04))], beat: .9, prop: Prop.mat),
    mistakes: [
      Mistake('Hips too high', Spot.hip, feel: 'It gets easy because your legs are nearly straight.', fix: 'Lower your knees until they almost touch the mat.',
          move: Move([_bear(hipY: .76, foot: const Offset(-.62, .12)), _bear(hipY: .77, foot: const Offset(-.62, .12))], prop: Prop.mat)),
      Mistake('Back sags', Spot.back, feel: 'Pressure in the lower back.', fix: 'Push the floor away and pull your belly up a little.',
          move: Move([_bear(bend: -.13, head: -30), _bear(bend: -.14, head: -34)], prop: Prop.mat)),
    ],
    easier: 'Hold for 5 seconds at a time.', harder: 'Crawl four steps forward and back.',
  ),

  // Tim mạch
  Exercise(
    id: 'burpee', name: 'Burpee', area: Area.cardio, muscles: 'Whole body', level: 3, met: 8,
    why: 'Legs, chest, core and heart in one move. Five good ones beat twenty messy ones.',
    steps: ['Squat and put your hands on the floor.', 'Step or jump your feet back to a push-up.', 'Bring your feet back in.', 'Stand up and jump.'],
    cues: ['Tight belly when you land', 'Soft knees', 'Find a pace you can keep'],
    move: Move([const Pose(hip: _stand, handN: Offset(.12, .87)), _handsDown, _plank(.56), _handsDown, _jumpUp], beat: .5),
    mistakes: [
      Mistake('Hips crash down', Spot.back, feel: 'A jolt in your lower back.', fix: 'Step back one foot at a time until you can land like a plank.',
          move: Move([const Pose(hip: _stand, handN: Offset(.12, .87)), _handsDown, _plank(.56, sag: .2, bend: -.12), _handsDown, _jumpUp], beat: .5)),
      Mistake('Bending from the back', Spot.back, feel: 'Straight legs, tight hamstrings, a rounded spine.', fix: 'Bend your knees and sit down to reach the floor.',
          move: Move([const Pose(hip: _stand, handN: Offset(.12, .87)), const Pose(hip: Offset(-.14, .88), lean: 128, bend: .15, head: 10, handN: Offset(.36, .16)), _plank(.56), const Pose(hip: Offset(-.14, .88), lean: 128, bend: .15, head: 10, handN: Offset(.36, .16)), _jumpUp], beat: .5)),
    ],
    easier: 'No jump: step back, step in, stand up.', harder: 'Add a push-up at the bottom.',
  ),
  Exercise(
    id: 'skater', name: 'Skater hops', area: Area.cardio, muscles: 'Glutes, ankles, heart', view: 'front', level: 2, met: 7,
    why: 'Side to side power for badminton, football and tennis.',
    steps: ['Stand on one leg with a bent knee.', 'Push off sideways and land on the other foot.', 'Let the free leg swing behind you.', 'Stick each landing for a moment.'],
    cues: ['Land soft and still', 'Knee over toes', 'Arms help you balance'],
    move: Move([
      const Pose(hip: Offset(.2, .74), lean: -7, handN: Offset(.36, 1.1), handF: Offset(.06, .98), footN: Offset(.3, .07), footF: Offset(-.12, .3), kneeN: Offset(.36, .44)),
      const Pose(hip: Offset(-.2, .74), lean: 7, handN: Offset(-.06, .98), handF: Offset(-.36, 1.1), footN: Offset(.12, .3), footF: Offset(-.3, .07), kneeF: Offset(-.36, .44)),
    ], beat: .7, front: true),
    mistakes: [
      Mistake('Knee caves on landing', Spot.knee, feel: 'A wobble or pinch on the inside of the knee.', fix: 'Make the hops shorter and look at your knee as you land.',
          move: Move([
            const Pose(hip: Offset(.2, .74), lean: 8, handN: Offset(.42, 1.1), handF: Offset(.0, .98), footN: Offset(.32, .07), footF: Offset(-.12, .3), kneeN: Offset(.16, .42)),
            const Pose(hip: Offset(-.2, .74), lean: -8, handN: Offset(.0, .98), handF: Offset(-.42, 1.1), footN: Offset(.12, .3), footF: Offset(-.32, .07), kneeF: Offset(-.16, .42)),
          ], beat: .7, front: true)),
      Mistake('Standing too tall', Spot.hip, feel: 'Hard, loud landings.', fix: 'Sit into your hip before every push.',
          move: Move([
            const Pose(hip: Offset(.18, .92), handN: Offset(.42, .9), handF: Offset(-.06, .9), footN: Offset(.28, .07), footF: Offset(.04, .22)),
            const Pose(hip: Offset(-.18, .92), handN: Offset(.06, .9), handF: Offset(-.42, .9), footN: Offset(-.04, .22), footF: Offset(-.28, .07)),
          ], beat: .5, front: true)),
    ],
    easier: 'Step instead of hopping.', harder: 'Touch the floor with your hand on each side.',
  ),
  Exercise(
    id: 'march', name: 'Marching in place', area: Area.cardio, muscles: 'Hips, heart', met: 3.5,
    why: 'Cardio for beginners, sore knees, small flats and sleeping neighbours.',
    steps: ['Stand tall.', 'Lift one knee to a comfortable height.', 'Swing the opposite arm.', 'Keep a steady beat, like walking to a good song.'],
    cues: ['Tall, not leaning back', 'Quiet feet', 'Breathe through your nose if you can'],
    move: Move([_marchPose(true), _marchPose(false)], beat: .55),
    mistakes: [
      Mistake('Leaning back', Spot.back, feel: 'Your lower back works instead of your hips.', fix: 'Lift the knee a little less and stay tall.',
          move: Move([_marchPose(true, lean: -17, up: .56), _marchPose(false, lean: -17, up: .56)], beat: .55)),
      Mistake('Shuffling', Spot.foot, feel: 'Your heart rate never rises.', fix: 'Lift each foot at least to the height of the other ankle, and use your arms.',
          move: Move([_marchPose(true, up: .11, lean: 6), _marchPose(false, up: .11, lean: 6)], beat: .4)),
    ],
    easier: 'Do it sitting on a chair.', harder: 'Speed up for 20 seconds every minute.',
  ),

  // Dẻo dai
  Exercise(
    id: 'cobra', name: 'Cobra', area: Area.mobility, muscles: 'Belly, chest, spine', met: 2.3,
    why: 'Opens the front of a body that sits and looks down most of the day.',
    steps: ['Lie on your front, hands under your shoulders.', 'Press gently and lift your chest.', 'Keep your hips on the mat.', 'Breathe three times and lower.'],
    cues: ['Shoulders down', 'Elbows soft', 'Lift from the chest'],
    move: Move([_prone(hand: const Offset(.3, .05)), _prone(lean: 52, bend: -.07, head: -6, hand: const Offset(.32, .05))], beat: 2, prop: Prop.mat),
    mistakes: [
      Mistake('Pushing up too far', Spot.back, feel: 'A pinch in the lower back.', fix: 'Bend your elbows and lift half as high.',
          move: Move([_prone(hand: const Offset(.3, .05)), _prone(lean: 22, bend: -.15, head: -18, hipY: .17, hand: const Offset(.26, .05))], beat: 1.4, prop: Prop.mat)),
      Mistake('Throwing the head back', Spot.neck, feel: 'Neck pain or dizziness.', fix: 'Look at the floor one metre ahead.',
          move: Move([_prone(hand: const Offset(.3, .05), head: -30), _prone(lean: 52, bend: -.07, head: -68, hand: const Offset(.32, .05))], beat: 2, prop: Prop.mat)),
    ],
    easier: 'Rest on your forearms.', harder: 'Lift your hands for one breath at the top.',
  ),
  Exercise(
    id: 'downdog', name: 'Downward dog', area: Area.mobility, muscles: 'Calves, hamstrings, shoulders', level: 2, met: 2.8,
    why: 'One pose that stretches the whole back of the body.',
    steps: ['Start on hands and knees.', 'Tuck your toes and lift your hips up and back.', 'Bend your knees as much as you need.', 'Pedal your heels slowly.'],
    cues: ['Long back first', 'Heels may stay up', 'Ears beside your arms'],
    move: Move([_tent(const Offset(-.1, .85), 131, far: const Offset(-.4, .07)), _tent(const Offset(-.11, .85), 132, foot: const Offset(-.42, .07), far: const Offset(-.36, .14))], beat: 1.4, prop: Prop.mat),
    mistakes: [
      Mistake('Rounded back', Spot.back, feel: 'Tight shoulders, no stretch in the legs.', fix: 'Bend your knees and send your hips higher.',
          move: Move([_tent(const Offset(-.14, .78), 124, bend: .14, head: 10, foot: const Offset(-.42, .07), toe: 0), _tent(const Offset(-.14, .77), 124, bend: .15, head: 10, foot: const Offset(-.42, .07), toe: 0)], beat: 1.4, prop: Prop.mat)),
      Mistake('Head hanging forward', Spot.neck, feel: 'Weight in the neck and wrists.', fix: 'Press the floor away and let your head follow your arms.',
          move: Move([_tent(const Offset(.02, .82), 142, head: -58, hand: const Offset(.42, .05)), _tent(const Offset(.03, .81), 142, head: -62, hand: const Offset(.42, .05))], beat: 1.4, prop: Prop.mat)),
    ],
    easier: 'Put your hands on a chair or a wall.', harder: 'Lift one leg for three breaths.',
  ),
  Exercise(
    id: 'quad', name: 'Standing thigh stretch', area: Area.mobility, muscles: 'Front of the thighs', sides: true, met: 2.3,
    why: 'Loosens the thighs after running, stairs or a day in a chair.',
    steps: ['Stand on one leg and hold a wall if you like.', 'Bring your heel toward your bottom and hold your foot.', 'Point your knee at the floor.', 'Hold for 15 to 20 seconds and breathe.'],
    cues: ['Knees side by side', 'Hips a little tucked', 'Gentle pull'],
    move: Move([const Pose(hip: _stand, lean: 2, handN: Offset(-.2, .87), handF: Offset(.42, 1.2), footN: Offset(-.21, .86), footF: Offset(0, .07), toeN: -150, toeF: 0), const Pose(hip: _stand, lean: 1, handN: Offset(-.18, .9), handF: Offset(.42, 1.21), footN: Offset(-.19, .89), footF: Offset(0, .07), toeN: -150, toeF: 0)], beat: 2),
    mistakes: [
      Mistake('Arched back', Spot.back, feel: 'The stretch disappears and your back squeezes.', fix: 'Tuck your tailbone under and squeeze your glute.',
          move: Move([const Pose(hip: Offset(.06, .92), lean: -16, bend: -.12, handN: Offset(-.2, .9), handF: Offset(.34, 1.2), footN: Offset(-.2, .9), footF: Offset(0, .07), toeN: -150, toeF: 0), const Pose(hip: Offset(.06, .92), lean: -18, bend: -.13, handN: Offset(-.2, .92), handF: Offset(.34, 1.2), footN: Offset(-.2, .92), footF: Offset(0, .07), toeN: -150, toeF: 0)], beat: 2)),
      Mistake('Knee pulled forward', Spot.knee, feel: 'Pressure in the knee, no stretch in the thigh.', fix: 'Let the knee hang straight down next to the other one.',
          move: Move([const Pose(hip: _stand, lean: 14, bend: .05, handN: Offset(.12, .82), handF: Offset(.5, 1.2), footN: Offset(.1, .8), footF: Offset(0, .07), toeN: -60, toeF: 0), const Pose(hip: _stand, lean: 16, bend: .05, handN: Offset(.13, .83), handF: Offset(.5, 1.2), footN: Offset(.11, .81), footF: Offset(0, .07), toeN: -60, toeF: 0)], beat: 2)),
    ],
    easier: 'Lie on your side and do the same.', harder: 'Let go of the wall.',
  ),
  Exercise(
    id: 'kneehug', name: 'Knee hug', area: Area.mobility, muscles: 'Lower back, glutes', met: 2,
    why: 'A soft release for a stiff lower back. Lovely in bed, too.',
    steps: ['Lie on your back.', 'Bring both knees toward your chest.', 'Hold your shins and let your shoulders rest.', 'Breathe out and draw the knees a little closer.'],
    cues: ['Head stays down', 'Slow breaths', 'No jerking'],
    move: Move([_supine(footN: const Offset(.22, .42), handN: const Offset(-.12, .43), toe: 45), _supine(footN: const Offset(.12, .4), handN: const Offset(-.2, .42), toe: 45)], beat: 2.4, prop: Prop.mat),
    mistakes: [
      Mistake('Head lifted', Spot.neck, feel: 'A tense neck in a move made for relaxing.', fix: 'Rest your head on a small pillow.',
          move: Move([_supine(footN: const Offset(.22, .42), handN: const Offset(-.12, .43), toe: 45, lean: -78, bend: .04, head: 45), _supine(footN: const Offset(.12, .4), handN: const Offset(-.2, .42), toe: 45, lean: -76, bend: .05, head: 50)], beat: 2.4, prop: Prop.mat)),
      Mistake('Bouncing the knees', Spot.back, feel: 'Your back tightens to protect itself.', fix: 'Hold still for three long breaths instead.',
          move: Move([_supine(footN: const Offset(.42, .5), handN: const Offset(-.08, .45), toe: 45), _supine(footN: const Offset(.05, .4), handN: const Offset(-.24, .42), toe: 45, bend: .1)], beat: .35, prop: Prop.mat)),
    ],
    easier: 'One knee at a time.', harder: 'Make small circles with your knees.',
  ),
  Exercise(
    id: 'sidebend', name: 'Standing side bend', area: Area.mobility, muscles: 'Waist, ribs, back', view: 'front', sides: true, met: 2.3,
    why: 'Makes room to breathe and frees a stiff waist. Good between two meetings.',
    steps: ['Stand with your feet under your hips.', 'Reach one arm overhead.', 'Lean to the other side in a long curve.', 'Come back slowly.'],
    cues: ['Reach up, then over', 'Hips stay still', 'Breathe into your ribs'],
    move: Move([const Pose(hip: _stand, handN: Offset(.26, .87), handF: Offset(-.14, 1.9), footN: Offset(.13, .07), footF: Offset(-.13, .07)), const Pose(hip: Offset(-.03, .92), lean: 20, handN: Offset(.36, .84), handF: Offset(.36, 1.72), footN: Offset(.13, .07), footF: Offset(-.13, .07))], beat: 1.8, front: true),
    mistakes: [
      Mistake('Folding too far', Spot.back, feel: 'A pinch on the side you bend to.', fix: 'Think of growing longer, not lower.',
          move: Move([const Pose(hip: _stand, handN: Offset(.26, .87), handF: Offset(-.14, 1.9), footN: Offset(.13, .07), footF: Offset(-.13, .07)), const Pose(hip: Offset(-.08, .92), lean: 48, handN: Offset(.44, .72), handF: Offset(.62, 1.38), footN: Offset(.13, .07), footF: Offset(-.13, .07))], beat: 1.2, front: true)),
      Mistake('Hips pushed out', Spot.hip, feel: 'All the bend is in one spot.', fix: 'Press both feet down evenly and keep your hips above them.',
          move: Move([const Pose(hip: _stand, handN: Offset(.26, .87), handF: Offset(-.14, 1.9), footN: Offset(.13, .07), footF: Offset(-.13, .07)), const Pose(hip: Offset(-.24, .87), lean: 28, handN: Offset(.2, .8), handF: Offset(.26, 1.64), footN: Offset(.13, .07), footF: Offset(-.13, .07))], beat: 1.8, front: true)),
    ],
    easier: 'Sit on a chair.', harder: 'Hold your wrist with the other hand and pull gently.',
  ),
  Exercise(
    id: 'chest', name: 'Chest opener', area: Area.mobility, muscles: 'Chest, front of the shoulders', met: 2,
    why: 'The antidote to typing, driving and phones.',
    steps: ['Stand tall and link your hands behind you.', 'Roll your shoulders back and down.', 'Lift your hands a little away from your body.', 'Hold for 15 to 20 seconds.'],
    cues: ['Chin level', 'Ribs quiet', 'Smile, it helps'],
    move: Move([const Pose(hip: _stand, handN: Offset(-.12, .92)), const Pose(hip: _stand, lean: -1, handN: Offset(-.27, .97))], beat: 2),
    mistakes: [
      Mistake('Leaning back', Spot.back, feel: 'Your lower back bends, your chest does not open.', fix: 'Squeeze your glutes and move only your shoulders.',
          move: Move([const Pose(hip: Offset(.04, .92), lean: -10, bend: -.06, handN: Offset(-.2, .92)), const Pose(hip: Offset(.1, .91), lean: -22, bend: -.12, handN: Offset(-.42, 1.0))], beat: 2)),
      Mistake('Head pokes forward', Spot.neck, feel: 'Tension at the base of your skull.', fix: 'Slide your chin straight back before you lift your hands.',
          move: Move([const Pose(hip: _stand, lean: 7, bend: .05, head: 30, handN: Offset(-.12, .95)), const Pose(hip: _stand, lean: 10, bend: .06, head: 36, handN: Offset(-.22, 1.04))], beat: 2)),
    ],
    easier: 'Hold a towel between your hands.', harder: 'Do it leaning on a door frame, one arm at a time.',
  ),
  Exercise(
    id: 'chintuck', name: 'Chin tuck', area: Area.mobility, muscles: 'Deep neck muscles', met: 1.5,
    why: 'Ten quiet seconds that bring your head back above your shoulders.',
    steps: ['Sit tall and look straight ahead.', 'Slide your chin back, as if making a double chin.', 'Hold for 5 seconds.', 'Relax and repeat 5 to 10 times.'],
    cues: ['Back, not down', 'Eyes level', 'Very gentle'],
    guide: [Spot.hip, Spot.neck],
    move: Move([_sit(head: 20), _sit(head: 1)], beat: 1.8, prop: Prop.stool),
    mistakes: [
      Mistake('Nodding down', Spot.neck, feel: 'A pull at the back of the neck.', fix: 'Keep your eyes on one point and slide back like a drawer.',
          move: Move([_sit(head: 18), _sit(head: 56, bend: .03)], beat: 1.4, prop: Prop.stool)),
      Mistake('Slumped back', Spot.back, feel: 'Your neck cannot stack on a round back.', fix: 'Sit on the front of the chair and grow tall first.',
          move: Move([_sit(lean: 8, bend: .13, head: 26), _sit(lean: 9, bend: .13, head: 10)], beat: 1.8, prop: Prop.stool)),
    ],
    easier: 'Do it lying down on a pillow.', harder: 'Press gently into your fingertips.',
  ),
  Exercise(
    id: 'tree', name: 'Tree balance', area: Area.mobility, muscles: 'Ankles, hips, focus', view: 'front', sides: true, level: 2, met: 2.5,
    why: 'Balance fades if you never use it. Good balance helps you avoid falls at any age.',
    steps: ['Stand on one leg near a wall.', 'Rest the other foot on your calf.', 'Bring your hands together.', 'Look at one point and breathe.'],
    cues: ['Three points of the foot down', 'Grow tall', 'Wobbling is training'],
    move: Move([_tree(), _tree(up: true)], beat: 2.2, front: true),
    mistakes: [
      Mistake('Foot pressing on the knee', Spot.knee, feel: 'Sideways pressure on the standing knee.', fix: 'Place your foot below the knee or high on the thigh, never on the joint.',
          move: Move([_tree(foot: const Offset(-.0, .5), knee: const Offset(-.42, .66)), _tree(foot: const Offset(-.0, .5), knee: const Offset(-.42, .66))], beat: 2.2, front: true)),
      Mistake('Hip pushed out', Spot.hip, feel: 'You hang on the hip of your standing leg.', fix: 'Press the floor away and pull your hip back under you.',
          move: Move([_tree(hip: const Offset(.1, .9), lean: -15), _tree(hip: const Offset(.11, .9), lean: -17)], beat: 2.2, front: true)),
    ],
    easier: 'Keep your toes on the floor.', harder: 'Close your eyes, with a wall beside you.',
  ),

  // Đời thường
  Exercise(
    id: 'carry', name: 'Carrying bags', area: Area.everyday, muscles: 'Grip, core, shoulders', gear: 'Two bags or dumbbells', met: 4,
    why: 'Shopping bags are free dumbbells, if you carry them well.',
    steps: ['Split the weight between both hands.', 'Pick the bags up with bent knees.', 'Walk tall with short steps.', 'Put them down as carefully as you picked them up.'],
    cues: ['Shoulders back and low', 'Look ahead', 'Same weight left and right'],
    move: Move(_carryWalk(), beat: .36, smooth: false, prop: Prop.dumbbells),
    mistakes: [
      Mistake('Hunched forward', Spot.shoulder, feel: 'Tight neck and tired shoulders.', fix: 'Make two trips, or grow tall every ten steps.',
          move: Move(_carryWalk(lean: 17, bend: .11, head: 22, hand: .24), beat: .36, smooth: false, prop: Prop.dumbbells)),
      Mistake('Everything on one side', Spot.back, feel: 'A pull on one side of your back.', fix: 'Share the load, use a backpack, or change hands often.',
          move: Move([const Pose(hip: Offset(-.05, .92), lean: 17, handN: Offset(.36, .8), handF: Offset(-.5, 1.12), footN: Offset(.1, .07), footF: Offset(-.1, .13)), const Pose(hip: Offset(-.05, .92), lean: 19, handN: Offset(.38, .79), handF: Offset(-.52, 1.12), footN: Offset(.1, .13), footF: Offset(-.1, .07))], beat: .5, front: true, prop: Prop.dumbbells)),
    ],
    easier: 'Half the weight, twice the trips.', harder: 'Walk for one minute without putting them down.',
  ),
  Exercise(
    id: 'phone', name: 'Looking at your phone', area: Area.everyday, muscles: 'Neck, upper back', met: 1.8,
    why: 'You do this for hours a day. A small change adds up more than any stretch.',
    steps: ['Lift the phone toward eye level.', 'Support your elbow with your other hand if it gets heavy.', 'Look down with your eyes, not your whole head.', 'Look up and far away every few minutes.'],
    cues: ['Phone up, chin level', 'Shoulders loose', 'Change hands'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, head: 7, handN: Offset(.34, 1.42), handF: Offset(.24, 1.16)), const Pose(hip: _stand, head: 9, handN: Offset(.34, 1.41), handF: Offset(.24, 1.15))], beat: 1.6),
    mistakes: [
      Mistake('Head hanging down', Spot.neck, feel: 'A stiff neck and headaches in the evening.', fix: 'Bring the phone up to your face, not your face down to the phone.',
          move: Move([const Pose(hip: _stand, lean: 5, bend: .05, head: 48, handN: Offset(.3, 1.04), handF: Offset(.28, 1.02)), const Pose(hip: _stand, lean: 6, bend: .055, head: 51, handN: Offset(.3, 1.03), handF: Offset(.28, 1.01))], beat: 1.6)),
      Mistake('Rounded upper back', Spot.back, feel: 'Tired between the shoulder blades.', fix: 'Lean your back on a wall or a seat while you read.',
          move: Move([const Pose(hip: Offset(.06, .91), lean: 4, bend: .14, head: 30, handN: Offset(.36, 1.12)), const Pose(hip: Offset(.06, .91), lean: 5, bend: .145, head: 32, handN: Offset(.36, 1.11))], beat: 1.6)),
    ],
    easier: 'Use voice messages while you walk.', harder: 'No phone at meals or in the bedroom.',
  ),
  Exercise(
    id: 'sitstand', name: 'Getting up from a chair', area: Area.everyday, muscles: 'Thighs, glutes', gear: 'Chair', met: 3.5,
    why: 'The most useful strength there is. It keeps you independent for life.',
    steps: ['Sit on the front half of the chair.', 'Bring your feet under your knees.', 'Lean your chest forward over your toes.', 'Stand up without using your hands, then sit down slowly.'],
    cues: ['Nose over toes', 'Push through your heels', 'Sit down like the chair is hot'],
    move: Move([_sit(lean: 28, head: -12, hand: const Offset(.6, .95), foot: const Offset(.3, .07)), const Pose(hip: Offset(.26, .92), handN: Offset(.7, 1.25), footN: Offset(.3, .07), footF: Offset(.27, .07))], beat: 1.3, prop: Prop.stool),
    mistakes: [
      Mistake('Falling into the seat', Spot.back, feel: 'A bump through your spine.', fix: 'Take three seconds to sit. Use the armrests while you learn.',
          move: Move([_sit(lean: -20, bend: .08, hand: const Offset(.2, .6), foot: const Offset(.42, .07)), const Pose(hip: Offset(.26, .92), handN: Offset(.32, .9), footN: Offset(.42, .07), footF: Offset(.39, .07))], beat: .5, prop: Prop.stool)),
      Mistake('Feet too far ahead', Spot.knee, feel: 'You have to rock or pull yourself up.', fix: 'Slide your feet back until your heels are under your knees.',
          move: Move([_sit(lean: -8, hand: const Offset(.5, .9), foot: const Offset(.72, .07)), const Pose(hip: Offset(.16, .66), lean: 44, bend: .06, handN: Offset(.72, .8), footN: Offset(.72, .07), footF: Offset(.69, .07))], beat: 1, prop: Prop.stool)),
    ],
    easier: 'Put a cushion on the seat.', harder: 'Use one leg more than the other.',
  ),
];
