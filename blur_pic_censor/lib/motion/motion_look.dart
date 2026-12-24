import 'package:flutter/foundation.dart';

/// Các cử động. [needsFace]: chỉ có khi trong ảnh có khuôn mặt.
enum MotionTool {
  blink('Blink', free: true),
  smile('Smile'),
  wink('Wink'),
  tilt('Head tilt'),
  turn('Look around'),
  breathe('Breathe', free: true),
  hair('Hair in the wind'),
  camera('Camera move', free: true, needsFace: false);

  const MotionTool(this.label, {this.free = false, this.needsFace = true});
  final String label;
  final bool free, needsFace;
}

enum MotionFx {
  none('None', free: true),
  sparkles('Sparkles', free: true),
  hearts('Hearts'),
  petals('Petals'),
  bokeh('Soft lights'),
  snow('Snow'),
  bubbles('Bubbles'),
  confetti('Confetti');

  const MotionFx(this.label, {this.free = false});
  final String label;
  final bool free;
}

@immutable
class MotionLook {
  const MotionLook(this.set, {this.fx = MotionFx.none, this.fxAmount = .6});
  final Map<MotionTool, double> set;
  final MotionFx fx;
  final double fxAmount;

  double value(MotionTool t) => set[t] ?? 0;
  bool get isEmpty => fx == MotionFx.none && set.values.every((v) => v == 0);
  bool get usesPro => (!fx.free && fxAmount > 0) || set.entries.any((e) => e.value > 0 && !e.key.free);
  MotionLook put(MotionTool t, double v) => MotionLook({...set, t: v}, fx: fx, fxAmount: fxAmount);
  MotionLook withFx(MotionFx f, [double? amount]) => MotionLook(set, fx: f, fxAmount: amount ?? fxAmount);
}

class Mood {
  const Mood(this.name, this.look);
  final String name;
  final MotionLook look;
  bool get free => !look.usesPro;

  /// Không cần khuôn mặt vẫn thấy chuyển động.
  bool get anyPhoto => look.value(MotionTool.camera) >= .8 || look.fx != MotionFx.none;
}

const moods = [
  Mood('Alive', MotionLook({MotionTool.blink: 1, MotionTool.breathe: .7, MotionTool.camera: .35})),
  Mood('Glitter', MotionLook({MotionTool.blink: 1, MotionTool.breathe: .6, MotionTool.camera: .3}, fx: MotionFx.sparkles)),
  Mood('Sweet smile', MotionLook({MotionTool.smile: .8, MotionTool.blink: 1, MotionTool.tilt: .4, MotionTool.breathe: .6})),
  Mood('Wink', MotionLook({MotionTool.wink: 1, MotionTool.smile: .6, MotionTool.tilt: .5, MotionTool.breathe: .5})),
  Mood('Shy', MotionLook({MotionTool.tilt: .8, MotionTool.smile: .5, MotionTool.turn: .7, MotionTool.blink: 1, MotionTool.breathe: .5})),
  Mood('Breeze', MotionLook({MotionTool.hair: .8, MotionTool.blink: 1, MotionTool.turn: .4, MotionTool.breathe: .6}, fx: MotionFx.petals)),
  Mood('In love', MotionLook({MotionTool.smile: .7, MotionTool.wink: 1, MotionTool.tilt: .4, MotionTool.breathe: .5}, fx: MotionFx.hearts)),
  Mood('City night', MotionLook({MotionTool.camera: .8, MotionTool.blink: 1, MotionTool.hair: .4, MotionTool.breathe: .6}, fx: MotionFx.bokeh)),
  Mood('Winter', MotionLook({MotionTool.hair: .5, MotionTool.blink: 1, MotionTool.breathe: 1, MotionTool.camera: .3}, fx: MotionFx.snow)),
  Mood('Party', MotionLook({MotionTool.smile: .8, MotionTool.blink: 1, MotionTool.tilt: .6, MotionTool.breathe: .5}, fx: MotionFx.confetti)),
  Mood('3D photo', MotionLook({MotionTool.camera: 1, MotionTool.turn: .5, MotionTool.blink: 1})),
];
