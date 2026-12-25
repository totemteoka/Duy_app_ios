import 'dart:math' as math;
import 'dart:ui';

import 'pose.dart';

part 'exercises_more.dart';
part 'exercises_extra.dart';

enum Area {
  legs('Legs & glutes'), push('Chest & arms'), pull('Back'), core('Core'), cardio('Cardio'), mobility('Mobility'), everyday('Everyday');

  const Area(this.label);
  final String label;
}

/// Một lỗi hay gặp: nhìn thế nào, cảm thấy gì, sửa ra sao.
class Mistake {
  const Mistake(this.title, this.spot, {required this.feel, required this.fix, required this.move});
  final String title, feel, fix;
  final Spot spot;
  final Move move;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.area,
    required this.muscles,
    required this.why,
    required this.steps,
    required this.cues,
    required this.move,
    required this.mistakes,
    required this.easier,
    required this.harder,
    this.guide = const [],
    this.level = 1,
    this.gear = 'None',
    this.met = 3.8,
    this.sides = false,
    this.view = 'side',
  });
  final String id, name, muscles, why, easier, harder, gear, view;
  final Area area;
  final List<String> steps, cues;
  final Move move;
  final List<Mistake> mistakes;
  final List<Spot> guide;
  final int level;

  /// Hệ số tiêu hao năng lượng (MET), làm tròn theo Compendium of Physical Activities.
  final double met;

  /// Tập từng bên, giữa hiệp phải đổi bên.
  final bool sides;
}

const _stand = Offset(0, .92);

/// Tư thế chống sàn, cổ chân cố định, vai cao [sy]. [sag] dương là võng hông, âm là chổng hông.
Pose _plank(double sy, {double sag = 0, Offset? hand, Offset? handF, double head = 0, double bend = 0, Offset? near, Offset? far}) {
  const ankle = Offset(-.8, .12), body = Bones.thigh + Bones.shin - .004 + Bones.torso - Bones.shoulderDrop;
  final dy = sy - ankle.dy, dx = math.sqrt(body * body - dy * dy);
  final hip = ankle + Offset(dx, dy) * (.866 / body) - Offset(0, sag);
  final sh = Offset(ankle.dx + dx, sy);
  final lean = math.atan2(sh.dx - hip.dx, sh.dy - hip.dy) * 180 / math.pi;
  return Pose(
      hip: hip, lean: lean, head: head, bend: bend,
      handN: hand ?? const Offset(.47, .04), handF: handF,
      footN: near ?? ankle, footF: far ?? ankle, toeN: -70);
}

Pose _bridge(double hipY, {double foot = .42, double bend = 0, double head = 0}) {
  const sy = .1;
  final dy = hipY - sy, dx = math.sqrt(.46 * .46 - dy * dy);
  final hip = Offset(-.42 + dx, hipY);
  final lean = math.atan2(-dx, -dy) * 180 / math.pi;
  return Pose(
      hip: hip, lean: lean, bend: bend, head: -90 - lean + head,
      handN: const Offset(.08, .04), footN: Offset(foot, .07), footF: Offset(foot - .02, .07));
}

Pose _supine({Offset handN = const Offset(-.46, .63), Offset? handF, Offset footN = const Offset(.42, .54), Offset? footF, double bend = 0, double lean = -90, double head = 0, double toe = 60}) =>
    Pose(hip: const Offset(0, .1), lean: lean, bend: bend, head: head, handN: handN, handF: handF, footN: footN, footF: footF ?? footN, toeN: toe);

Pose _allFours({double bend = 0, double head = 0, Offset? foot, Offset? hand, double toe = 180}) => Pose(
    hip: const Offset(-.25, .49), lean: 83, bend: bend, head: head,
    handN: const Offset(.21, .04), handF: hand,
    footN: foot ?? const Offset(-.66, .07), footF: const Offset(-.66, .07), toeN: toe, toeF: 180);

Pose _squatFront(double y, double knee, {double foot = .2}) => Pose(
    hip: Offset(0, y), torso: y > .8 ? .5 : .43,
    handN: Offset(.03, y + (y > .8 ? .3 : .24)), handF: Offset(-.03, y + (y > .8 ? .3 : .24)),
    footN: Offset(foot, .07), footF: Offset(-foot, .07),
    kneeN: Offset(knee, y > .8 ? .49 : .46), kneeF: Offset(-knee, y > .8 ? .49 : .46));

Pose _standFront({double arms = 0, double feet = .1, double y = .92, double lift = 0}) => switch (arms) {
      0 => Pose(hip: Offset(0, y), handN: const Offset(.26, .87), handF: const Offset(-.26, .87), footN: Offset(feet, .07 + lift), footF: Offset(-feet, .07 + lift)),
      1 => Pose(hip: Offset(0, y), handN: Offset(.7, y + .48), handF: Offset(-.7, y + .48), footN: Offset(feet, .07 + lift), footF: Offset(-feet, .07 + lift)),
      _ => Pose(hip: Offset(0, y), handN: Offset(.2, y + .99), handF: Offset(-.2, y + .99), footN: Offset(feet, .07 + lift), footF: Offset(-feet, .07 + lift)),
    };

const _split = Pose(hip: Offset(0, .8), lean: 3, handN: Offset(.1, .8), footN: Offset(.38, .07), footF: Offset(-.5, .14), toeF: -55);

Pose _run(Offset near, Offset far, double y, bool nearHandFront, {double lean = 8, double toeN = 0, double toeF = 0}) {
  const front = Offset(.34, 1.16), back = Offset(-.1, 1.0);
  return Pose(hip: Offset(0, y), lean: lean, handN: nearHandFront ? front : back, handF: nearHandFront ? back : front,
      footN: near, footF: far, toeN: toeN, toeF: toeF);
}

/// Bốn nhịp của bước chạy; [reach] là độ vươn chân trước.
List<Pose> _runCycle({double reach = .2, double lean = 8, double y = .88}) => [
      _run(Offset(reach, .1), const Offset(-.44, .36), y, false, lean: lean, toeN: 8, toeF: -75),
      _run(const Offset(-.02, .07), const Offset(-.12, .46), y, false, lean: lean, toeF: -40),
      _run(const Offset(-.44, .36), Offset(reach, .1), y, true, lean: lean, toeN: -75, toeF: 8),
      _run(const Offset(-.12, .46), const Offset(-.02, .07), y, true, lean: lean, toeN: -40),
    ];

final exercises = <Exercise>[
  Exercise(
    id: 'squat', name: 'Squat', area: Area.legs, muscles: 'Thighs, glutes, core',
    why: 'Makes stairs, standing up and carrying easier. It trains the biggest muscles you have.',
    steps: ['Stand with feet a little wider than your hips, toes slightly out.', 'Send your hips back and bend your knees at the same time.', 'Go as low as you can keep your heels down and back long.', 'Push the floor away and stand tall.'],
    cues: ['Heels stay heavy', 'Knees follow your toes', 'Chest proud'],
    guide: [Spot.hip, Spot.neck], met: 5,
    move: Move([const Pose(hip: _stand, handN: Offset(.5, 1.32)), const Pose(hip: Offset(-.3, .48), lean: 34, head: -22, handN: Offset(.46, .92))]),
    mistakes: [
      Mistake('Rounded back', Spot.back, feel: 'A pull or ache in the lower back after a set.', fix: 'Lift your chest, brace your belly and stop a little higher.',
          move: Move([const Pose(hip: _stand, handN: Offset(.5, 1.32)), const Pose(hip: Offset(-.28, .5), lean: 58, bend: .12, handN: Offset(.52, .55))])),
      Mistake('Knees cave in', Spot.knee, feel: 'Pressure on the inside of the knees.', fix: 'Press your knees out toward your little toes. A band above the knees helps you feel it.',
          move: Move([_squatFront(.92, .15), _squatFront(.52, .05)], front: true)),
      Mistake('Heels lift off', Spot.foot, feel: 'Weight in your toes, sore front of the knees.', fix: 'Sit further back, or put a thin book under your heels while your ankles loosen up.',
          move: Move([const Pose(hip: _stand, handN: Offset(.5, 1.32)), const Pose(hip: Offset(-.12, .46), lean: 22, handN: Offset(.5, .95), footN: Offset(.02, .15), footF: Offset(-.02, .15), toeN: -38)])),
    ],
    easier: 'Sit down to a chair and stand up again.', harder: 'Hold a dumbbell at your chest, or pause for 3 seconds at the bottom.',
  ),
  Exercise(
    id: 'lunge', name: 'Split lunge', area: Area.legs, muscles: 'Thighs, glutes, balance', sides: true, level: 2, met: 5,
    why: 'Trains each leg on its own, so your strong side cannot hide the weak one.',
    steps: ['Take one long step forward and stay there.', 'Drop your back knee straight down toward the floor.', 'Stop just above the floor with both knees bent about 90°.', 'Push through the front heel to rise.'],
    cues: ['Go down, not forward', 'Front heel stays down', 'Hips face ahead'],
    guide: [Spot.hip, Spot.neck],
    move: Move([_split, const Pose(hip: Offset(0, .5), lean: 5, handN: Offset(.12, .56), footN: Offset(.38, .07), footF: Offset(-.5, .14), toeF: -60)]),
    mistakes: [
      Mistake('Leaning over the front knee', Spot.knee, feel: 'Sharp pressure at the front of the knee.', fix: 'Take a longer step and lower your hips straight down, like an elevator.',
          move: Move([const Pose(hip: Offset(.05, .82), lean: 14, handN: Offset(.3, .8), footN: Offset(.22, .07), footF: Offset(-.45, .14), toeF: -55), const Pose(hip: Offset(.18, .5), lean: 36, handN: Offset(.52, .5), footN: Offset(.22, .11), footF: Offset(-.45, .14), toeN: -25, toeF: -60)])),
      Mistake('Front knee falls inward', Spot.knee, feel: 'Wobbling and strain inside the knee.', fix: 'Point the knee at your second toe and slow down. Hold a wall if you need to.',
          move: Move([_squatFront(.9, .14, foot: .16), const Pose(hip: Offset(0, .56), torso: .47, handN: Offset(.12, .6), handF: Offset(-.12, .6), footN: Offset(.18, .07), footF: Offset(-.14, .1), kneeN: Offset(-.01, .5), kneeF: Offset(-.13, .2))], front: true)),
    ],
    easier: 'Hold the back of a chair and go halfway down.', harder: 'Hold a dumbbell in each hand.',
  ),
  Exercise(
    id: 'bridge', name: 'Glute bridge', area: Area.legs, muscles: 'Glutes, back of thighs',
    why: 'Wakes up glutes that sleep all day in a chair, and takes work off your lower back.',
    steps: ['Lie on your back, knees bent, heels close to your hips.', 'Tuck your tailbone slightly.', 'Squeeze your glutes and lift until knees, hips and shoulders line up.', 'Lower slowly.'],
    cues: ['Push through your heels', 'Ribs stay down', 'Squeeze at the top'],
    guide: [Spot.knee, Spot.hip, Spot.shoulder],
    move: Move([_bridge(.1), _bridge(.35)], prop: Prop.mat),
    mistakes: [
      Mistake('Arching too high', Spot.back, feel: 'Pinching in the lower back instead of tired glutes.', fix: 'Stop when knees, hips and shoulders make one line. Keep your ribs down.',
          move: Move([_bridge(.1), _bridge(.46, bend: -.1)], prop: Prop.mat)),
      Mistake('Feet too far away', Spot.foot, feel: 'Cramps in the back of the thighs.', fix: 'Bring your heels in until your fingertips almost reach them.',
          move: Move([_bridge(.1, foot: .7), _bridge(.28, foot: .7)], prop: Prop.mat)),
    ],
    easier: 'Lift only halfway and hold for 2 seconds.', harder: 'Use one leg at a time.',
  ),
  Exercise(
    id: 'calf', name: 'Calf raise', area: Area.legs, muscles: 'Calves, ankles', met: 3.5,
    why: 'Strong calves protect your ankles and Achilles tendon when you run, jump or stand all day.',
    steps: ['Stand tall, feet under your hips.', 'Rise onto the balls of your feet.', 'Hold for one second at the top.', 'Lower for a slow count of three.'],
    cues: ['Straight up, not forward', 'Slow on the way down'],
    move: Move([const Pose(hip: _stand, handN: Offset(.04, .87)), const Pose(hip: Offset(.03, 1.0), handN: Offset(.07, .95), footN: Offset(.04, .16), footF: Offset(0, .16), toeN: -40)]),
    mistakes: [
      Mistake('Rolling onto the outer edge', Spot.foot, feel: 'Shaky ankles, tired outer foot.', fix: 'Press down through your big toe and second toe.',
          move: Move([_standFront(), const Pose(hip: Offset(0, .98), handN: Offset(.26, .93), handF: Offset(-.26, .93), footN: Offset(.2, .13), footF: Offset(-.2, .13), kneeN: Offset(.17, .55), kneeF: Offset(-.17, .55))], front: true)),
      Mistake('Tipping forward', Spot.hip, feel: 'You fall into each rep and lose balance.', fix: 'Squeeze your glutes and touch a wall with one finger.',
          move: Move([const Pose(hip: _stand, handN: Offset(.04, .87)), const Pose(hip: Offset(.12, .96), lean: 20, handN: Offset(.3, .95), footN: Offset(.02, .14), footF: Offset(-.02, .14), toeN: -35)])),
    ],
    easier: 'Hold a wall with both hands.', harder: 'Stand on one leg.',
  ),
  Exercise(
    id: 'wallsit', name: 'Wall sit', area: Area.legs, muscles: 'Thighs', met: 3.5,
    why: 'Builds leg stamina without any jumping. Good for small rooms and quiet floors.',
    steps: ['Lean your back flat on a wall.', 'Slide down until your thighs are close to level with the floor.', 'Keep your knees above your ankles.', 'Breathe and hold.'],
    cues: ['Whole back on the wall', 'Weight in the heels', 'Keep breathing'],
    guide: [Spot.hip, Spot.knee, Spot.foot],
    move: Move([const Pose(hip: Offset(0, .5), handN: Offset(.2, .6), footN: Offset(.43, .07), footF: Offset(.41, .07)), const Pose(hip: Offset(0, .49), handN: Offset(.2, .59), footN: Offset(.43, .07), footF: Offset(.41, .07))], beat: 1.6, prop: Prop.wall),
    mistakes: [
      Mistake('Feet too close to the wall', Spot.knee, feel: 'Knees push past the toes and ache.', fix: 'Walk your feet out until your shins are straight up and down.',
          move: Move([const Pose(hip: Offset(0, .46), handN: Offset(.2, .56), footN: Offset(.12, .11), footF: Offset(.1, .11), toeN: -25), const Pose(hip: Offset(0, .45), handN: Offset(.2, .55), footN: Offset(.12, .11), footF: Offset(.1, .11), toeN: -25)], beat: 1.6, prop: Prop.wall)),
      Mistake('Folding forward', Spot.back, feel: 'Hands push on the thighs, back leaves the wall.', fix: 'Slide up a little and press your shoulder blades into the wall.',
          move: Move([const Pose(hip: Offset(0, .5), lean: 32, bend: .08, handN: Offset(.38, .56), footN: Offset(.43, .07), footF: Offset(.41, .07)), const Pose(hip: Offset(0, .49), lean: 35, bend: .08, handN: Offset(.38, .55), footN: Offset(.43, .07), footF: Offset(.41, .07))], beat: 1.6, prop: Prop.wall)),
    ],
    easier: 'Stay higher on the wall.', harder: 'Lift one heel at a time.',
  ),
  Exercise(
    id: 'stepup', name: 'Step-up', area: Area.legs, muscles: 'Thighs, glutes', sides: true, gear: 'Stair or sturdy step', met: 6, level: 2,
    why: 'The closest thing to climbing stairs, hiking and getting off a low sofa.',
    steps: ['Put your whole foot on the step.', 'Lean forward slightly from the hips.', 'Push through that heel to stand up.', 'Lower yourself slowly, do not drop.'],
    cues: ['Top leg does the work', 'Whole foot on the step', 'Quiet landing'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(.02, .88), lean: 16, handN: Offset(.22, .86), footN: Offset(.3, .37), footF: Offset(-.14, .07)), const Pose(hip: Offset(.3, 1.2), lean: 3, handN: Offset(.36, 1.16), footN: Offset(.3, .37), footF: Offset(.16, .52), toeF: -30)], prop: Prop.step),
    mistakes: [
      Mistake('Bouncing off the back foot', Spot.foot, feel: 'The bottom leg gets tired instead of the top one.', fix: 'Lift the toes of your back foot before you push up.',
          move: Move([const Pose(hip: Offset(-.02, .84), lean: 30, handN: Offset(.3, .72), footN: Offset(.3, .37), footF: Offset(-.16, .14), toeF: -45), const Pose(hip: Offset(.26, 1.2), lean: 22, handN: Offset(.5, 1.1), footN: Offset(.3, .37), footF: Offset(-.05, .5), toeF: -70)], beat: .6, prop: Prop.step)),
      Mistake('Only the toes on the step', Spot.knee, feel: 'Pressure at the front of the knee, risk of slipping.', fix: 'Slide your foot in until the heel is on the step.',
          move: Move([const Pose(hip: Offset(-.1, .86), lean: 24, handN: Offset(.2, .75), footN: Offset(.1, .42), footF: Offset(-.24, .07), toeN: -25), const Pose(hip: Offset(.16, 1.2), lean: 16, handN: Offset(.35, 1.1), footN: Offset(.1, .42), footF: Offset(0, .52), toeN: -25, toeF: -30)], prop: Prop.step)),
    ],
    easier: 'Use the lowest stair and hold the rail.', harder: 'Hold dumbbells or drive the free knee up.',
  ),
  Exercise(
    id: 'pushup', name: 'Push-up', area: Area.push, muscles: 'Chest, shoulders, arms, core', level: 2, met: 6,
    why: 'Upper body strength and a strong middle in one move, anywhere.',
    steps: ['Hands a little wider than your shoulders.', 'Make one straight line from head to heels.', 'Lower with elbows pointing back at about 45°.', 'Push the floor away.'],
    cues: ['Move like one board', 'Look slightly ahead', 'Elbows back, not out'],
    guide: [Spot.foot, Spot.hip, Spot.shoulder],
    move: Move([_plank(.56), _plank(.19)], prop: Prop.mat),
    mistakes: [
      Mistake('Hips sag', Spot.back, feel: 'Lower back ache before your arms get tired.', fix: 'Squeeze your glutes and belly. If they give up, drop to your knees.',
          move: Move([_plank(.56, sag: .12, bend: -.07), _plank(.21, sag: .1, bend: -.07)], prop: Prop.mat)),
      Mistake('Hips in the air', Spot.hip, feel: 'It feels easy, and your chest does little work.', fix: 'Lower your hips until ears, hips and heels line up.',
          move: Move([_plank(.52, sag: -.24), _plank(.3, sag: -.26)], prop: Prop.mat)),
      Mistake('Head drops first', Spot.neck, feel: 'A stiff neck, and your nose touches before your chest.', fix: 'Look at a spot just in front of your hands.',
          move: Move([_plank(.56, head: 45), _plank(.27, head: 48)], prop: Prop.mat)),
    ],
    easier: 'Put your hands on a table or do them on your knees.', harder: 'Lower for 4 seconds, or put your feet on a step.',
  ),
  Exercise(
    id: 'press', name: 'Overhead press', area: Area.push, muscles: 'Shoulders, arms, core', gear: 'Dumbbells or bottles', met: 4, level: 2,
    why: 'For putting things on high shelves without straining your back.',
    steps: ['Hold the weights at shoulder height.', 'Squeeze glutes and belly.', 'Press up until your arms are beside your ears.', 'Lower with control.'],
    cues: ['Ribs down', 'Biceps next to ears', 'Glutes tight'],
    guide: [Spot.foot, Spot.hip, Spot.shoulder, Spot.wrist],
    move: Move([const Pose(hip: _stand, handN: Offset(.13, 1.42)), const Pose(hip: _stand, handN: Offset(.02, 1.9))], prop: Prop.dumbbells),
    mistakes: [
      Mistake('Leaning back', Spot.back, feel: 'Pinching in the lower back.', fix: 'Squeeze your glutes, pull the ribs down and use less weight.',
          move: Move([const Pose(hip: Offset(.03, .92), lean: -6, bend: -.05, handN: Offset(.1, 1.42)), const Pose(hip: Offset(.1, .91), lean: -20, bend: -.1, head: 10, handN: Offset(0, 1.86))], prop: Prop.dumbbells)),
      Mistake('Pressing out in front', Spot.shoulder, feel: 'Shoulders burn early and feel pinched.', fix: 'Finish with the weight above the middle of your feet.',
          move: Move([const Pose(hip: _stand, handN: Offset(.16, 1.38)), const Pose(hip: _stand, lean: -4, handN: Offset(.42, 1.7))], prop: Prop.dumbbells)),
    ],
    easier: 'Sit on a chair with a back rest.', harder: 'Press one arm at a time.',
  ),
  Exercise(
    id: 'dip', name: 'Chair dip', area: Area.push, muscles: 'Back of the arms, shoulders', gear: 'Sturdy chair', met: 4, level: 2,
    why: 'Tones the back of the arms using nothing but a chair.',
    steps: ['Hold the edge of a chair that cannot slide.', 'Walk your feet forward and keep hips close to the seat.', 'Bend your elbows straight back.', 'Stop when they reach 90°, then push up.'],
    cues: ['Hips brush the chair', 'Shoulders away from ears', 'Elbows point back'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(.06, .5), handN: Offset(-.09, .46), footN: Offset(.6, .07), footF: Offset(.58, .07)), const Pose(hip: Offset(.06, .28), handN: Offset(-.09, .46), footN: Offset(.6, .07), footF: Offset(.58, .07))], prop: Prop.chair),
    mistakes: [
      Mistake('Hips drift away from the chair', Spot.shoulder, feel: 'Strain at the front of the shoulder.', fix: 'Slide back until your hips almost touch the seat.',
          move: Move([const Pose(hip: Offset(.26, .5), lean: -14, handN: Offset(-.09, .46), footN: Offset(.8, .07), footF: Offset(.78, .07)), const Pose(hip: Offset(.3, .24), lean: -16, handN: Offset(-.09, .46), footN: Offset(.8, .07), footF: Offset(.78, .07))], prop: Prop.chair)),
      Mistake('Going too low', Spot.elbow, feel: 'Shoulders shrug to the ears and feel stretched.', fix: 'Stop when your upper arms are level with the floor.',
          move: Move([const Pose(hip: Offset(.06, .5), handN: Offset(-.09, .46), footN: Offset(.6, .07), footF: Offset(.58, .07)), const Pose(hip: Offset(.08, .13), head: 25, bend: .05, handN: Offset(-.09, .46), footN: Offset(.6, .07), footF: Offset(.58, .07))], prop: Prop.chair)),
    ],
    easier: 'Bend your knees more and keep feet close.', harder: 'Straighten your legs.',
  ),
  Exercise(
    id: 'row', name: 'Bent-over row', area: Area.pull, muscles: 'Upper back, back of shoulders, arms', gear: 'Dumbbells or bottles', met: 4, level: 2,
    why: 'The best answer to hours of leaning toward a screen.',
    steps: ['Push your hips back until your chest faces the floor at an angle.', 'Let the weights hang under your shoulders.', 'Pull your elbows toward your back pockets.', 'Pause, then lower slowly.'],
    cues: ['Long, flat back', 'Elbows to pockets', 'Body stays still'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(-.2, .82), lean: 62, head: -12, handN: Offset(.22, .5)), const Pose(hip: Offset(-.2, .82), lean: 62, head: -12, handN: Offset(.02, .82))], prop: Prop.dumbbells),
    mistakes: [
      Mistake('Rounded back', Spot.back, feel: 'The lower back tires before the upper back.', fix: 'Soften your knees, push your hips further back and lift your breastbone.',
          move: Move([const Pose(hip: Offset(-.16, .84), lean: 74, bend: .13, head: 15, handN: Offset(.3, .42)), const Pose(hip: Offset(-.16, .84), lean: 74, bend: .13, head: 15, handN: Offset(.1, .74))], prop: Prop.dumbbells)),
      Mistake('Swinging the weight up', Spot.hip, feel: 'Your whole body jerks on every rep.', fix: 'Choose a lighter weight that you can pause at the top.',
          move: Move([const Pose(hip: Offset(-.2, .82), lean: 66, handN: Offset(.24, .47)), const Pose(hip: Offset(-.08, .88), lean: 28, handN: Offset(.02, 1.04))], beat: .55, prop: Prop.dumbbells)),
    ],
    easier: 'Rest your free hand on a table and row with one arm.', harder: 'Hold for 2 seconds at the top.',
  ),
  Exercise(
    id: 'curl', name: 'Biceps curl', area: Area.pull, muscles: 'Front of the arms', gear: 'Dumbbells or bottles', met: 3.5,
    why: 'Carrying bags, children and boxes gets easier.',
    steps: ['Stand tall with elbows next to your ribs.', 'Bend only your elbows and lift the weight.', 'Squeeze at the top.', 'Lower all the way, slowly.'],
    cues: ['Elbows are glued to your ribs', 'No swinging', 'Slow on the way down'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: Offset(.05, .86)), const Pose(hip: _stand, handN: Offset(.25, 1.1)), const Pose(hip: _stand, handN: Offset(.17, 1.3)), const Pose(hip: _stand, handN: Offset(.25, 1.1))], beat: .7, smooth: false, prop: Prop.dumbbells),
    mistakes: [
      Mistake('Swinging your back', Spot.back, feel: 'Lower back tightness. The weight is too heavy.', fix: 'Stand with your back against a wall and use less weight.',
          move: Move([const Pose(hip: _stand, lean: 12, handN: Offset(.14, .86)), const Pose(hip: Offset(.06, .92), lean: -4, bend: -.03, handN: Offset(.32, 1.12)), const Pose(hip: Offset(.1, .91), lean: -17, bend: -.08, handN: Offset(.14, 1.32)), const Pose(hip: Offset(.06, .92), lean: -4, handN: Offset(.32, 1.12))], beat: .45, smooth: false, prop: Prop.dumbbells)),
      Mistake('Elbows travel forward', Spot.elbow, feel: 'Shoulders take over and the arms get a break.', fix: 'Hold a small towel under your upper arm so it cannot move.',
          move: Move([const Pose(hip: _stand, handN: Offset(.05, .86)), const Pose(hip: _stand, handN: Offset(.46, 1.18)), const Pose(hip: _stand, handN: Offset(.28, 1.56)), const Pose(hip: _stand, handN: Offset(.46, 1.18))], beat: .7, smooth: false, prop: Prop.dumbbells)),
    ],
    easier: 'One arm at a time, sitting down.', harder: 'Lower for 4 seconds.',
  ),
  Exercise(
    id: 'hinge', name: 'Hip hinge (deadlift)', area: Area.pull, muscles: 'Back of thighs, glutes, back', gear: 'Dumbbells or bottles', met: 5, level: 2,
    why: 'Teaches your hips to lift instead of your spine. It carries over to everything you pick up.',
    steps: ['Stand tall, knees soft.', 'Push your hips back as if closing a drawer behind you.', 'Slide the weights down close to your legs.', 'Stop when you feel the back of your thighs, then drive your hips forward.'],
    cues: ['Hips back, not down', 'Weights brush your legs', 'Back stays long'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: _stand, handN: Offset(.1, .87)), const Pose(hip: Offset(-.24, .8), lean: 68, head: -14, handN: Offset(.13, .45))], prop: Prop.dumbbells, beat: 1.3),
    mistakes: [
      Mistake('Rounded back', Spot.back, feel: 'Pulling in the lower back, now or the next morning.', fix: 'Pull your shoulder blades into your back pockets and stop higher.',
          move: Move([const Pose(hip: _stand, handN: Offset(.1, .87)), const Pose(hip: Offset(-.12, .86), lean: 82, bend: .14, head: 25, handN: Offset(.32, .44))], prop: Prop.dumbbells, beat: 1.3)),
      Mistake('Turning it into a squat', Spot.knee, feel: 'Thighs burn, but the back of your legs feels nothing.', fix: 'Keep your shins straight. Only your hips travel back.',
          move: Move([const Pose(hip: _stand, handN: Offset(.1, .87)), const Pose(hip: Offset(-.22, .5), lean: 30, handN: Offset(.2, .42))], prop: Prop.dumbbells, beat: 1.3)),
      Mistake('Weights far from the body', Spot.shoulder, feel: 'Shoulders and lower back work much harder.', fix: 'Imagine painting your thighs and shins with the weights.',
          move: Move([const Pose(hip: _stand, handN: Offset(.22, .9)), const Pose(hip: Offset(-.2, .82), lean: 62, handN: Offset(.55, .58))], prop: Prop.dumbbells, beat: 1.3)),
    ],
    easier: 'No weight. Touch a wall behind you with your hips.', harder: 'Balance on one leg.',
  ),
  Exercise(
    id: 'plank', name: 'Forearm plank', area: Area.core, muscles: 'Whole core, shoulders',
    why: 'A steady middle protects your back in every other exercise.',
    steps: ['Elbows under your shoulders.', 'Step your feet back and lift your hips.', 'Squeeze glutes and belly.', 'Breathe. Stop when the line breaks.'],
    cues: ['One line, ears to heels', 'Push the floor away', 'Breathe out slowly'],
    guide: [Spot.foot, Spot.hip, Spot.shoulder],
    move: Move([_plank(.32, hand: const Offset(.78, .05)), _plank(.33, hand: const Offset(.78, .05))], beat: 1.6, prop: Prop.mat),
    mistakes: [
      Mistake('Hips sag', Spot.back, feel: 'Pressure in the lower back.', fix: 'Tuck your tailbone, squeeze your glutes. Rest sooner and do more rounds.',
          move: Move([_plank(.34, sag: .11, bend: -.08, hand: const Offset(.78, .05)), _plank(.34, sag: .125, bend: -.08, hand: const Offset(.78, .05))], beat: 1.6, prop: Prop.mat)),
      Mistake('Hips too high', Spot.hip, feel: 'It feels easy and your shoulders carry the load.', fix: 'Lower your hips until your back is flat enough to hold a cup.',
          move: Move([_plank(.32, sag: -.27, hand: const Offset(.74, .05)), _plank(.32, sag: -.28, hand: const Offset(.74, .05))], beat: 1.6, prop: Prop.mat)),
      Mistake('Head hanging', Spot.neck, feel: 'Tight neck.', fix: 'Look at the floor between your fists.',
          move: Move([_plank(.32, head: 38, hand: const Offset(.78, .05)), _plank(.33, head: 42, hand: const Offset(.78, .05))], beat: 1.6, prop: Prop.mat)),
    ],
    easier: 'Drop your knees to the floor.', harder: 'Lift one foot at a time.',
  ),
  Exercise(
    id: 'deadbug', name: 'Dead bug', area: Area.core, muscles: 'Deep core', met: 3,
    why: 'Teaches the core to stay firm while arms and legs move. Kind to the lower back.',
    steps: ['Lie on your back, arms up, knees above hips.', 'Press your lower back gently into the floor.', 'Reach one arm back and the opposite leg out.', 'Return and change sides.'],
    cues: ['Lower back stays down', 'Move slowly', 'Breathe out as you reach'],
    guide: [Spot.hip, Spot.shoulder],
    move: Move([_supine(), _supine(footN: const Offset(.85, .2), footF: const Offset(.42, .54), handF: const Offset(-.95, .24)), _supine(), _supine(handN: const Offset(-.95, .24), handF: const Offset(-.46, .63), footF: const Offset(.85, .2))], prop: Prop.mat, swing: true),
    mistakes: [
      Mistake('Lower back lifts off', Spot.back, feel: 'Your back arches and starts to ache.', fix: 'Lower the leg only as far as your back stays on the floor.',
          move: Move([_supine(), _supine(bend: -.1, footN: const Offset(.86, .12), footF: const Offset(.42, .54), handF: const Offset(-.96, .18)), _supine(), _supine(bend: -.1, handN: const Offset(-.96, .18), handF: const Offset(-.46, .63), footF: const Offset(.86, .12))], prop: Prop.mat, swing: true)),
      Mistake('Rushing', Spot.hip, feel: 'Legs swing and your belly never gets tired.', fix: 'Count to three on the way out and three on the way back.',
          move: Move([_supine(), _supine(footN: const Offset(.8, .32), footF: const Offset(.36, .5), handF: const Offset(-.9, .36)), _supine(), _supine(handN: const Offset(-.9, .36), handF: const Offset(-.46, .63), footF: const Offset(.8, .32), footN: const Offset(.36, .5))], beat: .32, prop: Prop.mat, swing: true)),
    ],
    easier: 'Tap one heel to the floor and keep both arms up.', harder: 'Hold a dumbbell in each hand.',
  ),
  Exercise(
    id: 'birddog', name: 'Bird dog', area: Area.core, muscles: 'Back, glutes, balance', met: 3,
    why: 'Builds a steady spine. Often used as a gentle first step after a stiff back.',
    steps: ['Hands under shoulders, knees under hips.', 'Reach one arm forward and the opposite leg back.', 'Stop when they are level with your body.', 'Hold for two breaths and change.'],
    cues: ['Reach long, not high', 'Hips stay level', 'Look at the floor'],
    guide: [Spot.hip, Spot.shoulder],
    move: Move([_allFours(), _allFours(foot: const Offset(-1.09, .5), hand: const Offset(.74, .6), toe: -100)], beat: 1.4, prop: Prop.mat),
    mistakes: [
      Mistake('Leg too high, back sags', Spot.back, feel: 'Pinching in the lower back.', fix: 'Lower the leg to hip height and pull your belly in.',
          move: Move([_allFours(bend: -.04), _allFours(foot: const Offset(-.98, .92), hand: const Offset(.7, .74), toe: -140, bend: -.12, head: -30)], beat: 1.4, prop: Prop.mat)),
      Mistake('Craning the neck', Spot.neck, feel: 'Stiffness at the back of the neck.', fix: 'Keep your neck long and your eyes on the mat.',
          move: Move([_allFours(head: -45), _allFours(foot: const Offset(-1.09, .5), hand: const Offset(.74, .6), toe: -100, head: -55)], beat: 1.4, prop: Prop.mat)),
    ],
    easier: 'Move only the leg, keep both hands down.', harder: 'Draw small squares with your hand and foot.',
  ),
  Exercise(
    id: 'crunch', name: 'Crunch', area: Area.core, muscles: 'Front of the belly', met: 3.5,
    why: 'Simple belly strength. Small movement, no need to sit all the way up.',
    steps: ['Lie down with knees bent.', 'Rest your fingertips lightly behind your ears.', 'Curl your ribs toward your hips.', 'Lower slowly.'],
    cues: ['Ribs to hips', 'Chin off the chest', 'Elbows wide'],
    move: Move([_supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.6, .2)), _supine(footN: const Offset(.42, .07), toe: 0, lean: -66, bend: .06, handN: const Offset(-.53, .4))], prop: Prop.mat),
    mistakes: [
      Mistake('Pulling on the neck', Spot.neck, feel: 'Neck hurts before the belly works.', fix: 'Leave room for an apple under your chin and keep the hands light.',
          move: Move([_supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.6, .2), head: 15), _supine(footN: const Offset(.42, .07), toe: 0, lean: -70, bend: .04, head: 62, handN: const Offset(-.4, .48))], prop: Prop.mat)),
      Mistake('Throwing yourself up', Spot.hip, feel: 'Hip flexors and lower back take over.', fix: 'Lift only the shoulder blades and slow down.',
          move: Move([_supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.6, .2)), _supine(footN: const Offset(.42, .16), toe: 20, lean: -14, bend: .08, head: 20, handN: const Offset(.02, .72))], beat: .5, prop: Prop.mat)),
    ],
    easier: 'Cross your arms on your chest.', harder: 'Pause for 3 seconds at the top.',
  ),
  Exercise(
    id: 'climber', name: 'Mountain climber', area: Area.cardio, muscles: 'Core, shoulders, heart', met: 8, level: 2,
    why: 'Raises your heart rate and trains the core at the same time.',
    steps: ['Start at the top of a push-up.', 'Pull one knee toward your chest.', 'Switch legs with light feet.', 'Keep your hips level.'],
    cues: ['Hands under shoulders', 'Hips low', 'Light, quick feet'],
    guide: [Spot.hip, Spot.shoulder],
    move: Move([_plank(.56, near: const Offset(-.02, .16)), _plank(.56, far: const Offset(-.02, .16))], beat: .45, prop: Prop.mat),
    mistakes: [
      Mistake('Hips bounce up', Spot.hip, feel: 'It turns into hopping and your belly rests.', fix: 'Slow down until your hips stay as low as in a plank.',
          move: Move([_plank(.54, sag: -.27, near: const Offset(-.1, .16)), _plank(.54, sag: -.18, far: const Offset(-.1, .16))], beat: .45, prop: Prop.mat)),
      Mistake('Hands too far ahead', Spot.shoulder, feel: 'Shoulders and wrists get sore.', fix: 'Stack your shoulders right over your hands.',
          move: Move([_plank(.47, hand: const Offset(.76, .04), near: const Offset(-.02, .14)), _plank(.47, hand: const Offset(.76, .04), far: const Offset(-.02, .14))], beat: .45, prop: Prop.mat)),
    ],
    easier: 'Hands on a table, step instead of jump.', harder: 'Bring each knee to the opposite elbow.',
  ),
  Exercise(
    id: 'jack', name: 'Jumping jack', area: Area.cardio, muscles: 'Whole body, heart', met: 7.5, view: 'front',
    why: 'A fast warm-up that needs no space and no gear.',
    steps: ['Stand with arms at your sides.', 'Jump your feet apart and swing your arms overhead.', 'Land on soft knees.', 'Jump back.'],
    cues: ['Land softly', 'Arms all the way up', 'Keep a steady beat'],
    move: Move([_standFront(feet: .08), _standFront(arms: 1, feet: .2, y: .96, lift: .06), _standFront(arms: 2, feet: .34, y: .85), _standFront(arms: 1, feet: .2, y: .96, lift: .06)], beat: .3, front: true, swing: true, smooth: false),
    mistakes: [
      Mistake('Half arms', Spot.shoulder, feel: 'Your heart rate hardly rises and shoulders stay stiff.', fix: 'Reach until your hands are above your head.',
          move: Move([_standFront(feet: .08), const Pose(hip: Offset(0, .93), handN: Offset(.52, 1.0), handF: Offset(-.52, 1.0), footN: Offset(.2, .11), footF: Offset(-.2, .11)), const Pose(hip: Offset(0, .86), handN: Offset(.62, 1.14), handF: Offset(-.62, 1.14), footN: Offset(.32, .07), footF: Offset(-.32, .07)), const Pose(hip: Offset(0, .93), handN: Offset(.52, 1.0), handF: Offset(-.52, 1.0), footN: Offset(.2, .11), footF: Offset(-.2, .11))], beat: .3, front: true, swing: true, smooth: false)),
      Mistake('Knees drop inward on landing', Spot.knee, feel: 'Loud landings and sore knees.', fix: 'Land quietly on the balls of your feet with knees over toes.',
          move: Move([_standFront(feet: .08), _standFront(arms: 1, feet: .2, y: .96, lift: .06), const Pose(hip: Offset(0, .8), handN: Offset(.2, 1.79), handF: Offset(-.2, 1.79), footN: Offset(.36, .07), footF: Offset(-.36, .07), kneeN: Offset(.08, .42), kneeF: Offset(-.08, .42)), _standFront(arms: 1, feet: .2, y: .96, lift: .06)], beat: .3, front: true, swing: true, smooth: false)),
    ],
    easier: 'Step out to the side instead of jumping.', harder: 'Add a small squat on each landing.',
  ),
  Exercise(
    id: 'knees', name: 'High knees', area: Area.cardio, muscles: 'Heart, hips, core', met: 8,
    why: 'Running without leaving the room.',
    steps: ['Stand tall.', 'Lift one knee to hip height.', 'Swing the opposite arm.', 'Switch quickly and stay on the balls of your feet.'],
    cues: ['Tall body', 'Knees up, feet light', 'Pump your arms'],
    guide: [Spot.hip, Spot.neck],
    move: Move([_run(const Offset(.16, .5), const Offset(0, .07), .92, false, lean: 2, toeN: -20), _run(const Offset(0, .07), const Offset(.16, .5), .92, true, lean: 2, toeF: -20)], beat: .38),
    mistakes: [
      Mistake('Leaning back', Spot.back, feel: 'Lower back tires and knees stay low.', fix: 'Stack your ribs over your hips and look straight ahead.',
          move: Move([_run(const Offset(.3, .5), const Offset(0, .07), .9, false, lean: -18, toeN: 0), _run(const Offset(0, .07), const Offset(.3, .5), .9, true, lean: -18)], beat: .38)),
      Mistake('Heavy, low feet', Spot.foot, feel: 'Loud stomps and tired shins.', fix: 'Slow down, lift the knee first and land softly.',
          move: Move([_run(const Offset(-.1, .2), const Offset(0, .07), .9, false, lean: 14, toeN: -30), _run(const Offset(0, .07), const Offset(-.1, .2), .9, true, lean: 14, toeF: -30)], beat: .38)),
    ],
    easier: 'March in place.', harder: 'Go faster for 20 seconds, rest for 10.',
  ),
  Exercise(
    id: 'rope', name: 'Jump rope', area: Area.cardio, muscles: 'Calves, heart, timing', gear: 'Rope (or pretend)', met: 11, level: 2, view: 'front',
    why: 'Big effort in little time. Great for boxing, badminton and football feet.',
    steps: ['Elbows close to your ribs.', 'Turn the rope with your wrists.', 'Jump just high enough to clear it.', 'Land on the balls of your feet.'],
    cues: ['Tiny jumps', 'Wrists turn, arms rest', 'Soft knees'],
    move: Move([const Pose(hip: Offset(0, .89), handN: Offset(.42, .98), handF: Offset(-.42, .98), footN: Offset(.08, .07), footF: Offset(-.08, .07)), const Pose(hip: Offset(0, 1.0), handN: Offset(.44, 1.08), handF: Offset(-.44, 1.08), footN: Offset(.08, .16), footF: Offset(-.08, .16))], beat: .28, front: true, prop: Prop.rope),
    mistakes: [
      Mistake('Arms swing wide', Spot.shoulder, feel: 'Shoulders burn and the rope gets too short.', fix: 'Hold a small towel under each arm while you practise.',
          move: Move([const Pose(hip: Offset(0, .89), handN: Offset(.68, 1.25), handF: Offset(-.68, 1.25), footN: Offset(.08, .07), footF: Offset(-.08, .07)), const Pose(hip: Offset(0, 1.0), handN: Offset(.7, 1.5), handF: Offset(-.7, 1.5), footN: Offset(.08, .16), footF: Offset(-.08, .16))], beat: .3, front: true, prop: Prop.rope)),
      Mistake('Jumping too high', Spot.knee, feel: 'Hard landings, sore shins and knees.', fix: 'Leave the floor by only 2 or 3 cm.',
          move: Move([const Pose(hip: Offset(0, .74), handN: Offset(.42, .84), handF: Offset(-.42, .84), footN: Offset(.1, .07), footF: Offset(-.1, .07)), const Pose(hip: Offset(0, 1.2), handN: Offset(.46, 1.3), handF: Offset(-.46, 1.3), footN: Offset(.1, .52), footF: Offset(-.1, .52))], beat: .45, front: true, prop: Prop.rope)),
    ],
    easier: 'Jump without a rope.', harder: 'Switch feet as if you were running.',
  ),
  Exercise(
    id: 'run', name: 'Running form', area: Area.cardio, muscles: 'Heart, legs', met: 7,
    why: 'Small changes in stride save your knees and make running feel lighter.',
    steps: ['Lean slightly from the ankles.', 'Take quick, short steps.', 'Land with your foot under your hips.', 'Swing arms forward and back, hands relaxed.'],
    cues: ['Land under your hips', 'Short, quick steps', 'Loose shoulders'],
    guide: [Spot.hip, Spot.neck],
    move: Move(_runCycle(), beat: .2, smooth: false),
    mistakes: [
      Mistake('Overstriding', Spot.foot, feel: 'Heavy heel strikes, sore shins and knees.', fix: 'Take more steps each minute and let your foot land closer.',
          move: Move(_runCycle(reach: .52, lean: -5, y: .82), beat: .27, smooth: false)),
      Mistake('Hunched over', Spot.back, feel: 'Tight neck and short breath.', fix: 'Grow tall, open your chest and look 20 metres ahead.',
          move: Move([for (final p in _runCycle(lean: 28)) Pose(hip: p.hip, lean: p.lean, bend: .1, head: 20, handN: p.handN + const Offset(.14, -.08), handF: p.handF + const Offset(.14, -.08), footN: p.footN, footF: p.footF, toeN: p.toeN, toeF: p.toeF)], beat: .2, smooth: false)),
    ],
    easier: 'Run for 1 minute, walk for 2.', harder: 'Add 6 fast bursts of 20 seconds.',
  ),
  Exercise(
    id: 'jab', name: 'Shadow boxing jab', area: Area.cardio, muscles: 'Shoulders, core, heart', met: 6,
    why: 'Burns energy and stress together. No bag needed.',
    steps: ['Stand sideways, feet wide, knees soft.', 'Keep both fists by your cheeks.', 'Send the front fist straight out and breathe out.', 'Bring it back just as fast.'],
    cues: ['Other hand guards your face', 'Chin down', 'Snap back'],
    move: Move([const Pose(hip: Offset(0, .84), lean: 4, head: 8, handN: Offset(.22, 1.4), handF: Offset(.24, 1.38), footN: Offset(-.28, .1), footF: Offset(.28, .07), toeN: -20, toeF: 0), const Pose(hip: Offset(.05, .84), lean: 9, head: 8, handN: Offset(.24, 1.4), handF: Offset(.68, 1.38), footN: Offset(-.28, .1), footF: Offset(.28, .07), toeN: -20, toeF: 0)], beat: .4),
    mistakes: [
      Mistake('Dropping the guard', Spot.wrist, feel: 'Your resting hand falls to your waist.', fix: 'Touch your cheek with the resting hand on every punch.',
          move: Move([const Pose(hip: Offset(0, .84), lean: 4, handN: Offset(.18, 1.1), handF: Offset(.24, 1.38), footN: Offset(-.28, .1), footF: Offset(.28, .07), toeN: -20, toeF: 0), const Pose(hip: Offset(.05, .84), lean: 9, handN: Offset(.04, .92), handF: Offset(.68, 1.38), footN: Offset(-.28, .1), footF: Offset(.28, .07), toeN: -20, toeF: 0)], beat: .4)),
      Mistake('Falling into the punch', Spot.hip, feel: 'You tip over your front foot.', fix: 'Punch less far. Keep your nose behind your front knee.',
          move: Move([const Pose(hip: Offset(0, .84), lean: 6, handN: Offset(.22, 1.38), handF: Offset(.24, 1.36), footN: Offset(-.28, .1), footF: Offset(.28, .07), toeN: -20, toeF: 0), const Pose(hip: Offset(.2, .8), lean: 34, handN: Offset(.5, 1.2), handF: Offset(.98, 1.22), footN: Offset(-.28, .16), footF: Offset(.28, .07), toeN: -55, toeF: 0)], beat: .4)),
    ],
    easier: 'Slow down and stand still.', harder: 'Step in and out between punches.',
  ),
  Exercise(
    id: 'catcow', name: 'Cat-cow', area: Area.mobility, muscles: 'Spine', met: 2.5,
    why: 'Gentle movement for a back that has been sitting still.',
    steps: ['Hands under shoulders, knees under hips.', 'Breathe out and round your whole back.', 'Breathe in and let your chest open.', 'Move with your breath.'],
    cues: ['Slow breaths', 'Move the whole spine', 'Arms stay straight'],
    move: Move([_allFours(bend: .13, head: 45), _allFours(bend: -.09, head: -30)], beat: 2.2, prop: Prop.mat),
    mistakes: [
      Mistake('Only the head moves', Spot.neck, feel: 'A tired neck, and the back stays stiff.', fix: 'Start from your tailbone and let your head follow last.',
          move: Move([_allFours(head: 60), _allFours(head: -50)], beat: 1, prop: Prop.mat)),
      Mistake('Sitting back on the heels', Spot.hip, feel: 'The stretch moves into your shoulders.', fix: 'Keep your hips above your knees.',
          move: Move([const Pose(hip: Offset(-.42, .4), lean: 80, bend: .12, head: 30, handN: Offset(.21, .04), footN: Offset(-.66, .07), footF: Offset(-.66, .07), toeN: 180), const Pose(hip: Offset(-.46, .36), lean: 80, bend: -.04, handN: Offset(.21, .04), footN: Offset(-.66, .07), footF: Offset(-.66, .07), toeN: 180)], beat: 1.8, prop: Prop.mat)),
    ],
    easier: 'Do it sitting on a chair, hands on knees.', harder: 'Add slow hip circles.',
  ),
  Exercise(
    id: 'hipflexor', name: 'Hip flexor stretch', area: Area.mobility, muscles: 'Front of the hips', sides: true, met: 2.3,
    why: 'Sitting shortens the front of your hips. This gives the length back.',
    steps: ['Kneel on one knee, other foot in front.', 'Tuck your tailbone under.', 'Glide your hips forward a few centimetres.', 'Hold and breathe.'],
    cues: ['Tuck first, then glide', 'Squeeze the back glute', 'Tall chest'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(-.04, .52), handN: Offset(.26, .66), footN: Offset(.38, .07), footF: Offset(-.52, .08), toeF: 180), const Pose(hip: Offset(.08, .47), handN: Offset(.36, .62), footN: Offset(.38, .07), footF: Offset(-.52, .08), toeF: 180)], beat: 2.2, prop: Prop.mat),
    mistakes: [
      Mistake('Arching the lower back', Spot.back, feel: 'You feel it in your back, not in your hip.', fix: 'Come back up, tuck your tailbone and glide less far.',
          move: Move([const Pose(hip: Offset(-.04, .52), lean: -4, handN: Offset(.22, .66), footN: Offset(.38, .07), footF: Offset(-.52, .08), toeF: 180), const Pose(hip: Offset(.12, .43), lean: -22, bend: -.11, handN: Offset(.12, .56), footN: Offset(.38, .07), footF: Offset(-.52, .08), toeF: 180)], beat: 2.2, prop: Prop.mat)),
      Mistake('Collapsing onto the front leg', Spot.hip, feel: 'No stretch in the back hip.', fix: 'Lift your chest and stay upright.',
          move: Move([const Pose(hip: Offset(-.06, .5), lean: 30, bend: .06, handN: Offset(.4, .56), footN: Offset(.38, .07), footF: Offset(-.52, .08), toeF: 180), const Pose(hip: Offset(-.02, .47), lean: 48, bend: .1, handN: Offset(.44, .5), footN: Offset(.38, .07), footF: Offset(-.52, .08), toeF: 180)], beat: 2.2, prop: Prop.mat)),
    ],
    easier: 'Put a pillow under your knee.', harder: 'Raise the arm on the kneeling side.',
  ),
  Exercise(
    id: 'hamstring', name: 'Hamstring stretch', area: Area.mobility, muscles: 'Back of the thighs', sides: true, met: 2.3,
    why: 'Looser hamstrings make bending and lifting more comfortable.',
    steps: ['Put one heel in front, leg straight, toes up.', 'Bend the other knee a little.', 'Fold from your hips with a long back.', 'Stop at a mild stretch and breathe.'],
    cues: ['Hips back', 'Long back', 'Mild pull, never pain'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(-.04, .88), lean: 8, handN: Offset(.08, .88), footN: Offset(.32, .1), footF: Offset(-.06, .07), toeN: 25, toeF: 0), const Pose(hip: Offset(-.2, .78), lean: 54, head: -10, handN: Offset(.1, .6), footN: Offset(.32, .1), footF: Offset(-.06, .07), toeN: 35, toeF: 0)], beat: 2.2),
    mistakes: [
      Mistake('Rounding to reach the toes', Spot.back, feel: 'A pull in the back instead of the leg.', fix: 'Forget your toes. Push your hips back and keep your chest long.',
          move: Move([const Pose(hip: Offset(-.04, .88), lean: 8, handN: Offset(.08, .88), footN: Offset(.32, .1), footF: Offset(-.06, .07), toeN: 25, toeF: 0), const Pose(hip: Offset(-.08, .86), lean: 86, bend: .15, head: 35, handN: Offset(.4, .36), footN: Offset(.32, .1), footF: Offset(-.06, .07), toeN: 25, toeF: 0)], beat: 2.2)),
      Mistake('Bouncing', Spot.knee, feel: 'The muscle tightens to protect itself.', fix: 'Stay still for 20 to 30 seconds and breathe out slowly.',
          move: Move([const Pose(hip: Offset(-.16, .81), lean: 40, handN: Offset(.1, .66), footN: Offset(.32, .1), footF: Offset(-.06, .07), toeN: 30, toeF: 0), const Pose(hip: Offset(-.2, .78), lean: 62, handN: Offset(.16, .52), footN: Offset(.32, .1), footF: Offset(-.06, .07), toeN: 30, toeF: 0)], beat: .28)),
    ],
    easier: 'Sit on the edge of a chair, one leg out.', harder: 'Rest your heel on a low step.',
  ),
  Exercise(
    id: 'child', name: "Child's pose", area: Area.mobility, muscles: 'Back, hips, shoulders', met: 2,
    why: 'A quiet reset for the end of a workout or a long day.',
    steps: ['Kneel and bring your big toes together.', 'Sit back toward your heels.', 'Walk your hands forward and rest your forehead.', 'Breathe into your back.'],
    cues: ['Hips heavy', 'Shoulders melt', 'Slow breaths'],
    move: Move([const Pose(hip: Offset(-.45, .31), lean: 98, bend: .06, head: 12, handN: Offset(.53, .05), footN: Offset(-.56, .09), footF: Offset(-.56, .09), toeN: 180), const Pose(hip: Offset(-.46, .29), lean: 99, bend: .085, head: 12, handN: Offset(.53, .05), footN: Offset(-.56, .09), footF: Offset(-.56, .09), toeN: 180)], beat: 2.6, prop: Prop.mat),
    mistakes: [
      Mistake('Hips floating high', Spot.hip, feel: 'Weight falls into your neck and shoulders.', fix: 'Put a pillow between your hips and heels and let go.',
          move: Move([const Pose(hip: Offset(-.3, .5), lean: 118, bend: .05, head: 10, handN: Offset(.6, .05), footN: Offset(-.6, .07), footF: Offset(-.6, .07), toeN: 180), const Pose(hip: Offset(-.3, .49), lean: 118, bend: .06, head: 10, handN: Offset(.6, .05), footN: Offset(-.6, .07), footF: Offset(-.6, .07), toeN: 180)], beat: 2.6, prop: Prop.mat)),
      Mistake('Shoulders squeezed to the ears', Spot.shoulder, feel: 'Neck stays tight.', fix: 'Bend your elbows a little or rest your arms along your sides.',
          move: Move([const Pose(hip: Offset(-.45, .31), lean: 90, head: -30, handN: Offset(.36, .05), footN: Offset(-.56, .09), footF: Offset(-.56, .09), toeN: 180), const Pose(hip: Offset(-.45, .3), lean: 90, head: -34, handN: Offset(.36, .05), footN: Offset(-.56, .09), footF: Offset(-.56, .09), toeN: 180)], beat: 2.6, prop: Prop.mat)),
    ],
    easier: 'Knees wide and a pillow under your chest.', harder: 'Walk both hands to one side, then the other.',
  ),
  Exercise(
    id: 'liftbox', name: 'Lifting a box', area: Area.everyday, muscles: 'Legs, glutes, back', gear: 'A box or bag', met: 5,
    why: 'Moving day, groceries, parcels at work. This is the exercise you really use.',
    steps: ['Stand close, feet on both sides of the load.', 'Bend hips and knees, back long.', 'Hug the load to your body.', 'Stand up with your legs. Turn with your feet, not your waist.'],
    cues: ['Get close', 'Legs lift', 'Never twist while lifting'],
    guide: [Spot.hip, Spot.neck],
    move: Move([const Pose(hip: Offset(-.3, .5), lean: 48, head: -20, handN: Offset(.24, .3)), const Pose(hip: _stand, handN: Offset(.22, 1.04))], beat: 1.4, prop: Prop.box),
    mistakes: [
      Mistake('Lifting with a bent back', Spot.back, feel: 'The classic "I felt something go" moment.', fix: 'Step closer, bend your knees and lift your chest first.',
          move: Move([const Pose(hip: Offset(-.08, .88), lean: 98, bend: .15, head: 30, handN: Offset(.42, .32)), const Pose(hip: Offset(0, .91), lean: 10, bend: .05, handN: Offset(.32, 1.0))], beat: 1.1, prop: Prop.box)),
      Mistake('Holding it far away', Spot.shoulder, feel: 'The box feels twice as heavy.', fix: 'Pull it against your belly before you stand up.',
          move: Move([const Pose(hip: Offset(-.3, .52), lean: 50, handN: Offset(.5, .36)), const Pose(hip: Offset(-.02, .91), lean: -8, bend: -.05, handN: Offset(.44, 1.18))], beat: 1.4, prop: Prop.box)),
    ],
    easier: 'Split the load into two trips.', harder: 'Practise with a heavier backpack.',
  ),
  Exercise(
    id: 'desk', name: 'Sitting at a desk', area: Area.everyday, muscles: 'Back, neck', gear: 'Chair', met: 1.3,
    why: 'No position is perfect for hours. A good one buys you comfort until the next break.',
    steps: ['Sit back so your hips touch the back of the seat.', 'Feet flat on the floor.', 'Top of the screen near eye level.', 'Elbows by your sides. Get up every 30 to 60 minutes.'],
    cues: ['Ears over shoulders', 'Feet flat', 'Next position is the best position'],
    guide: [Spot.hip, Spot.shoulder, Spot.neck],
    move: Move([const Pose(hip: Offset(0, .5), lean: -2, handN: Offset(.44, .75), footN: Offset(.42, .07), footF: Offset(.38, .07)), const Pose(hip: Offset(0, .5), lean: -1, handN: Offset(.46, .75), footN: Offset(.42, .07), footF: Offset(.38, .07))], beat: 2.4, prop: Prop.desk),
    mistakes: [
      Mistake('Slumped, head forward', Spot.neck, feel: 'Tight neck, headache in the afternoon.', fix: 'Raise the screen and slide your hips to the back of the chair.',
          move: Move([const Pose(hip: Offset(.04, .49), lean: 22, bend: .13, head: 18, handN: Offset(.46, .75), footN: Offset(.42, .07), footF: Offset(.38, .07)), const Pose(hip: Offset(.05, .49), lean: 25, bend: .14, head: 20, handN: Offset(.46, .75), footN: Offset(.42, .07), footF: Offset(.38, .07))], beat: 2.4, prop: Prop.desk)),
      Mistake('Feet tucked under the chair', Spot.knee, feel: 'Stiff knees and hips when you stand up.', fix: 'Put both feet flat. Use a footrest if they do not reach.',
          move: Move([const Pose(hip: Offset(.02, .5), lean: 12, bend: .05, handN: Offset(.46, .75), footN: Offset(.1, .12), footF: Offset(.02, .14), toeN: -45), const Pose(hip: Offset(.02, .5), lean: 13, bend: .05, handN: Offset(.46, .75), footN: Offset(.1, .12), footF: Offset(.02, .14), toeN: -45)], beat: 2.4, prop: Prop.desk)),
    ],
    easier: 'Put a rolled towel behind your lower back.', harder: 'Stand up for every phone call.',
  ),
  Exercise(
    id: 'pelvic', name: 'Pelvic floor breathing', area: Area.everyday, muscles: 'Pelvic floor, deep core', met: 1.5,
    why: 'These muscles support bladder control, core strength and intimate comfort, in every gender.',
    steps: ['Lie down with your knees bent.', 'Breathe in and let your belly rise.', 'Breathe out and gently lift, as if stopping gas.', 'Hold for 3 seconds, then relax fully for 3.'],
    cues: ['Gentle, not hard', 'Relaxing matters as much', 'Keep breathing'],
    move: Move([_supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.12, .2)), _supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.12, .225))], beat: 3, prop: Prop.mat),
    mistakes: [
      Mistake('Squeezing your glutes', Spot.hip, feel: 'Your hips lift and your thighs tighten.', fix: 'Use about a third of your strength. Nothing should move on the outside.',
          move: Move([_bridge(.1), _bridge(.2)], beat: 1.6, prop: Prop.mat)),
      Mistake('Holding your breath', Spot.neck, feel: 'Pressure in the belly, face and neck.', fix: 'Count out loud. You cannot hold your breath while talking.',
          move: Move([_supine(footN: const Offset(.42, .07), toe: 0, handN: const Offset(-.12, .2), head: 10), _supine(footN: const Offset(.42, .07), toe: 0, lean: -84, bend: .03, handN: const Offset(-.12, .22), head: 34)], beat: 1.6, prop: Prop.mat)),
    ],
    easier: 'Only practise the breathing.', harder: 'Do it sitting, then standing.',
  ),
  ..._more,
  ..._extra,
];

final _byId = {for (final e in exercises) e.id: e};
Exercise exerciseOf(String id) => _byId[id]!;
