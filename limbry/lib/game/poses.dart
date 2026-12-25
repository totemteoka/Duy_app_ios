import 'dart:ui';

import '../models/pose.dart';

/// Tư thế đời thường của nhân vật trong game, nhìn thẳng.
const _l = Offset(.11, .07), _r = Offset(-.11, .07);

const idle = Move([
  Pose(hip: Offset(0, .92), handN: Offset(.27, .9), handF: Offset(-.27, .9), footN: _l, footF: _r),
  Pose(hip: Offset(0, .925), torso: .508, handN: Offset(.28, .92), handF: Offset(-.28, .92), footN: _l, footF: _r),
], beat: 1.4, front: true);

const wave = Move([
  Pose(hip: Offset(0, .92), handN: Offset(.42, 1.78), handF: Offset(-.27, .9), footN: _l, footF: _r),
  Pose(hip: Offset(0, .92), handN: Offset(.56, 1.7), handF: Offset(-.27, .9), footN: _l, footF: _r),
], beat: .35, front: true);

const cheer = Move([
  Pose(hip: Offset(0, .84), handN: Offset(.34, 1.62), handF: Offset(-.34, 1.62), footN: Offset(.17, .07), footF: Offset(-.17, .07)),
  Pose(hip: Offset(0, 1.06), handN: Offset(.42, 1.98), handF: Offset(-.42, 1.98), footN: Offset(.2, .22), footF: Offset(-.2, .22)),
], beat: .36, front: true);

const tired = Move([
  Pose(hip: Offset(0, .86), handN: Offset(.2, .62), handF: Offset(-.2, .62), footN: Offset(.18, .07), footF: Offset(-.18, .07)),
  Pose(hip: Offset(0, .84), handN: Offset(.2, .6), handF: Offset(-.2, .6), footN: Offset(.18, .07), footF: Offset(-.18, .07)),
], beat: .8, front: true);

/// Đi bộ thong thả, nhìn nghiêng.
const stroll = Move([
  Pose(hip: Offset(0, .9), lean: 2, handN: Offset(.2, .96), handF: Offset(-.16, .92), footN: Offset(-.2, .13), footF: Offset(.24, .07), toeN: -30, toeF: 8),
  Pose(hip: Offset(0, .92), lean: 2, handN: Offset(.04, .88), handF: Offset(.06, .88), footN: Offset(.02, .16), footF: Offset(0, .07), toeN: -12, toeF: 0),
  Pose(hip: Offset(0, .9), lean: 2, handN: Offset(-.16, .92), handF: Offset(.2, .96), footN: Offset(.24, .07), footF: Offset(-.2, .13), toeN: 8, toeF: -30),
  Pose(hip: Offset(0, .92), lean: 2, handN: Offset(.06, .88), handF: Offset(.04, .88), footN: Offset(0, .07), footF: Offset(.02, .16), toeN: 0, toeF: -12),
], beat: .32, smooth: false);

/// Đứng nhìn nhau, một tay đưa ra nắm tay người kia.
const holdHands = Move([
  Pose(hip: Offset(0, .91), lean: 2, handN: Offset(.44, 1.06), handF: Offset(.4, 1.02), footN: Offset(.05, .07), footF: Offset(-.05, .07)),
  Pose(hip: Offset(.01, .915), lean: 4, head: 4, handN: Offset(.44, 1.08), handF: Offset(.4, 1.04), footN: Offset(.05, .07), footF: Offset(-.05, .07)),
], beat: 1.5);

const danceA = Move([
  Pose(hip: Offset(-.05, .88), handN: Offset(.48, 1.5), handF: Offset(-.5, 1.1), footN: _l, footF: Offset(-.16, .07)),
  Pose(hip: Offset(.05, .9), handN: Offset(.5, 1.1), handF: Offset(-.46, 1.55), footN: Offset(.16, .07), footF: _r),
], beat: .55, front: true);
