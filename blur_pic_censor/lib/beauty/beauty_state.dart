import 'dart:convert';

import 'package:flutter/widgets.dart';

enum BeautyGroup { skin, face, eyes, lips, makeup }

const lipColors = [
  Color(0xFFD9707A), Color(0xFFE0457B), Color(0xFFC4122F), Color(0xFFF07A5F), Color(0xFFB5525C),
  Color(0xFF8E2A3C), Color(0xFFA9604C), Color(0xFFF08FB0), Color(0xFF6E1F3A), Color(0xFFD1495B),
];
const blushColors = [Color(0xFFF08A8A), Color(0xFFF56FA0), Color(0xFFF7966B), Color(0xFFD9665F), Color(0xFFC77BA6)];
const shadowColors = [
  Color(0xFFA9745B), Color(0xFFD98A8A), Color(0xFFC46A3F), Color(0xFF6B4A3E), Color(0xFF8C6BB1),
  Color(0xFF3F4756), Color(0xFFC9A24B), Color(0xFF5B8A72), Color(0xFF4A78B5),
];
const lensColors = [
  Color(0xFF9A6A3C), Color(0xFF8D949C), Color(0xFF4F8FD0), Color(0xFF5FA36A), Color(0xFFC9A36A), Color(0xFF8C6FC0),
];
const browColors = [Color(0xFF3B2A22), Color(0xFF5E4030), Color(0xFF1E1A1A), Color(0xFF8A6242)];

/// Từng mục chỉnh cho một khuôn mặt. Giá trị 0..1, hoặc -1..1 nếu [signed].
enum BeautyTool {
  smooth(BeautyGroup.skin, 'Smooth', free: true),
  spots(BeautyGroup.skin, 'Blemishes'),
  bright(BeautyGroup.skin, 'Brighten', free: true),
  circles(BeautyGroup.skin, 'Dark circles'),
  matte(BeautyGroup.skin, 'Matte'),
  glow(BeautyGroup.skin, 'Glow'),
  tone(BeautyGroup.skin, 'Rosy / Warm', signed: true),
  tan(BeautyGroup.skin, 'Tan'),

  slim(BeautyGroup.face, 'Slim', signed: true),
  jaw(BeautyGroup.face, 'V-line', signed: true),
  cheekbones(BeautyGroup.face, 'Cheekbones', signed: true),
  smallFace(BeautyGroup.face, 'Small face'),
  chin(BeautyGroup.face, 'Chin', signed: true),
  forehead(BeautyGroup.face, 'Forehead', signed: true),
  noseSlim(BeautyGroup.face, 'Slim nose', signed: true),
  noseLength(BeautyGroup.face, 'Nose length', signed: true),
  noseTip(BeautyGroup.face, 'Nose tip', signed: true),

  eyeSize(BeautyGroup.eyes, 'Bigger', signed: true),
  eyeBright(BeautyGroup.eyes, 'Sparkle', free: true),
  eyeLift(BeautyGroup.eyes, 'Lift', signed: true),
  eyeGap(BeautyGroup.eyes, 'Distance', signed: true),
  lens(BeautyGroup.eyes, 'Lenses', colors: lensColors),
  lashes(BeautyGroup.eyes, 'Lashes'),
  liner(BeautyGroup.eyes, 'Eyeliner'),
  shadow(BeautyGroup.eyes, 'Eyeshadow', colors: shadowColors),
  shimmer(BeautyGroup.eyes, 'Shimmer'),

  lipstick(BeautyGroup.lips, 'Lipstick', free: true, colors: lipColors),
  gloss(BeautyGroup.lips, 'Gloss'),
  teeth(BeautyGroup.lips, 'White teeth', free: true),
  lipFull(BeautyGroup.lips, 'Fuller', signed: true),
  lipWidth(BeautyGroup.lips, 'Width', signed: true),
  smile(BeautyGroup.lips, 'Smile', signed: true),

  blush(BeautyGroup.makeup, 'Blush', colors: blushColors),
  contour(BeautyGroup.makeup, 'Contour'),
  highlight(BeautyGroup.makeup, 'Highlight'),
  brows(BeautyGroup.makeup, 'Brows', colors: browColors),
  browLift(BeautyGroup.makeup, 'Brow lift', signed: true),
  freckles(BeautyGroup.makeup, 'Freckles');

  const BeautyTool(this.group, this.label, {this.signed = false, this.free = false, this.colors = const []});
  final BeautyGroup group;
  final String label;
  final bool signed, free;
  final List<Color> colors;

  bool get reshapes => const {
        slim, jaw, cheekbones, smallFace, chin, forehead, noseSlim, noseLength, noseTip, //
        eyeSize, eyeLift, eyeGap, lipFull, lipWidth, smile, browLift,
      }.contains(this);
}

/// Số màu đầu mỗi bảng dùng miễn phí (với mục miễn phí).
const freeColors = 3;

typedef Setting = (double value, int color);

/// Một phong cách làm sẵn, hoặc do người dùng lưu.
class BeautyLook {
  const BeautyLook(this.name, this.swatch, this.set, {this.free = false, this.mine = false});
  final String name;

  /// Hai màu đại diện trên ô chọn.
  final (Color, Color) swatch;
  final Map<BeautyTool, Setting> set;
  final bool free, mine;

  String encode() => jsonEncode({
        'n': name, 's': [for (final e in set.entries) [e.key.name, e.value.$1, e.value.$2]],
      });

  static BeautyLook? decode(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final byName = {for (final t in BeautyTool.values) t.name: t};
      final set = <BeautyTool, Setting>{};
      for (final e in j['s'] as List) {
        // Mục đã bỏ ở bản sau thì lờ đi.
        final t = byName[(e as List)[0]];
        if (t != null) set[t] = ((e[1] as num).toDouble().clamp(-1, 1), (e[2] as int).clamp(0, 99));
      }
      return BeautyLook(j['n'] as String, mineSwatch(set), set, mine: true);
    } catch (_) {
      return null;
    }
  }

  static (Color, Color) mineSwatch(Map<BeautyTool, Setting> s) => (
        blushColors[(s[BeautyTool.blush]?.$2 ?? 0) % blushColors.length],
        lipColors[(s[BeautyTool.lipstick]?.$2 ?? 0) % lipColors.length],
      );
}

const _base = {
  BeautyTool.smooth: (.55, 0), BeautyTool.spots: (.9, 0), BeautyTool.circles: (.5, 0), BeautyTool.eyeBright: (.35, 0),
  BeautyTool.teeth: (.5, 0),
};

final beautyLooks = [
  BeautyLook('Natural', (Color(0xFFF3C7B1), Color(0xFFD9707A)), free: true, {
    BeautyTool.smooth: (.45, 0), BeautyTool.spots: (.8, 0), BeautyTool.bright: (.2, 0), BeautyTool.eyeBright: (.3, 0),
    BeautyTool.teeth: (.4, 0), BeautyTool.lipstick: (.3, 0),
  }),
  BeautyLook('Fresh', (Color(0xFFFAD9C8), Color(0xFFF08FB0)), free: true, {
    ..._base, BeautyTool.bright: (.35, 0), BeautyTool.glow: (.3, 0), BeautyTool.blush: (.25, 0), BeautyTool.lipstick: (.25, 7),
  }),
  BeautyLook('Seoul', (Color(0xFFFFE3DC), Color(0xFFF07A5F)), {
    ..._base, BeautyTool.smooth: (.7, 0), BeautyTool.bright: (.5, 0), BeautyTool.tone: (-.35, 0), BeautyTool.glow: (.55, 0),
    BeautyTool.jaw: (.35, 0), BeautyTool.slim: (.25, 0), BeautyTool.eyeSize: (.3, 0), BeautyTool.blush: (.35, 2),
    BeautyTool.shadow: (.3, 1), BeautyTool.liner: (.35, 0), BeautyTool.lashes: (.35, 0), BeautyTool.brows: (.3, 1),
    BeautyTool.lipstick: (.55, 3), BeautyTool.gloss: (.6, 0),
  }),
  BeautyLook('Doll', (Color(0xFFFFD3E0), Color(0xFFE0457B)), {
    ..._base, BeautyTool.smooth: (.8, 0), BeautyTool.bright: (.55, 0), BeautyTool.tone: (-.5, 0), BeautyTool.glow: (.4, 0),
    BeautyTool.jaw: (.55, 0), BeautyTool.slim: (.35, 0), BeautyTool.chin: (-.2, 0), BeautyTool.eyeSize: (.6, 0),
    BeautyTool.noseSlim: (.4, 0), BeautyTool.lens: (.5, 1), BeautyTool.blush: (.55, 1), BeautyTool.shadow: (.45, 1),
    BeautyTool.shimmer: (.7, 0), BeautyTool.liner: (.55, 0), BeautyTool.lashes: (.7, 0), BeautyTool.lipstick: (.65, 1),
    BeautyTool.gloss: (.7, 0),
  }),
  BeautyLook('Glam', (Color(0xFFC99A6B), Color(0xFFC4122F)), {
    ..._base, BeautyTool.smooth: (.7, 0), BeautyTool.matte: (.4, 0), BeautyTool.contour: (.55, 0),
    BeautyTool.highlight: (.6, 0), BeautyTool.cheekbones: (.2, 0), BeautyTool.jaw: (.3, 0), BeautyTool.lipFull: (.3, 0),
    BeautyTool.shadow: (.6, 3), BeautyTool.shimmer: (.6, 0), BeautyTool.liner: (.8, 0), BeautyTool.lashes: (.85, 0),
    BeautyTool.brows: (.5, 0), BeautyTool.blush: (.3, 3), BeautyTool.lipstick: (.8, 2),
  }),
  BeautyLook('Bridal', (Color(0xFFFBE6DA), Color(0xFFD9707A)), {
    ..._base, BeautyTool.smooth: (.7, 0), BeautyTool.bright: (.4, 0), BeautyTool.glow: (.6, 0), BeautyTool.highlight: (.45, 0),
    BeautyTool.contour: (.2, 0), BeautyTool.jaw: (.25, 0), BeautyTool.eyeSize: (.2, 0), BeautyTool.shadow: (.4, 6),
    BeautyTool.shimmer: (.55, 0), BeautyTool.liner: (.45, 0), BeautyTool.lashes: (.6, 0), BeautyTool.brows: (.35, 1),
    BeautyTool.blush: (.4, 0), BeautyTool.lipstick: (.6, 0), BeautyTool.gloss: (.35, 0),
  }),
  BeautyLook('Office', (Color(0xFFE8C3AE), Color(0xFFB5525C)), {
    ..._base, BeautyTool.matte: (.4, 0), BeautyTool.bright: (.2, 0), BeautyTool.contour: (.2, 0), BeautyTool.brows: (.35, 0),
    BeautyTool.liner: (.3, 0), BeautyTool.lashes: (.3, 0), BeautyTool.shadow: (.25, 0), BeautyTool.blush: (.2, 3),
    BeautyTool.lipstick: (.55, 4),
  }),
  BeautyLook('Sun-kissed', (Color(0xFFD08A56), Color(0xFFA9604C)), {
    ..._base, BeautyTool.smooth: (.45, 0), BeautyTool.tan: (.5, 0), BeautyTool.tone: (.3, 0), BeautyTool.glow: (.5, 0),
    BeautyTool.highlight: (.5, 0), BeautyTool.freckles: (.55, 0), BeautyTool.blush: (.5, 2), BeautyTool.shadow: (.35, 2),
    BeautyTool.lashes: (.4, 0), BeautyTool.brows: (.35, 1), BeautyTool.lipstick: (.5, 6), BeautyTool.gloss: (.4, 0),
  }),
  BeautyLook('Smoky', (Color(0xFF4A4F5C), Color(0xFF8E2A3C)), {
    ..._base, BeautyTool.smooth: (.65, 0), BeautyTool.matte: (.5, 0), BeautyTool.contour: (.5, 0), BeautyTool.eyeLift: (.35, 0),
    BeautyTool.shadow: (.85, 5), BeautyTool.liner: (.95, 0), BeautyTool.lashes: (.8, 0), BeautyTool.brows: (.5, 2),
    BeautyTool.lens: (.4, 1), BeautyTool.blush: (.2, 3), BeautyTool.lipstick: (.65, 5),
  }),
  BeautyLook('Retro', (Color(0xFFF1CDB0), Color(0xFFC4122F)), {
    ..._base, BeautyTool.smooth: (.65, 0), BeautyTool.matte: (.45, 0), BeautyTool.bright: (.25, 0), BeautyTool.liner: (.9, 0),
    BeautyTool.lashes: (.55, 0), BeautyTool.brows: (.55, 0), BeautyTool.eyeLift: (.25, 0), BeautyTool.blush: (.25, 0),
    BeautyTool.lipstick: (.9, 2),
  }),
  BeautyLook('Berry', (Color(0xFFD9A0C0), Color(0xFF6E1F3A)), {
    ..._base, BeautyTool.smooth: (.65, 0), BeautyTool.bright: (.25, 0), BeautyTool.shadow: (.5, 4), BeautyTool.shimmer: (.4, 0),
    BeautyTool.liner: (.55, 0), BeautyTool.lashes: (.55, 0), BeautyTool.contour: (.3, 0), BeautyTool.blush: (.45, 4),
    BeautyTool.lipstick: (.75, 8),
  }),
];

/// Các chỉnh sửa của một khuôn mặt: phong cách làm nền, [own] là phần người dùng tự kéo đè lên.
@immutable
class FaceEdit {
  const FaceEdit({this.look, this.amount = 1, this.own = const {}});
  final BeautyLook? look;
  final double amount;
  final Map<BeautyTool, Setting> own;

  double value(BeautyTool t) => own[t]?.$1 ?? (look?.set[t]?.$1 ?? 0) * amount;
  int color(BeautyTool t) => own[t]?.$2 ?? look?.set[t]?.$2 ?? 0;
  Color paint(BeautyTool t) => t.colors[color(t) % t.colors.length];
  bool get isEmpty => BeautyTool.values.every((t) => value(t) == 0);

  FaceEdit withLook(BeautyLook? l) => FaceEdit(look: l);
  FaceEdit withAmount(double a) => FaceEdit(look: look, amount: a, own: own);
  FaceEdit put(BeautyTool t, {double? value, int? color}) =>
      FaceEdit(look: look, amount: amount, own: {...own, t: (value ?? this.value(t), color ?? this.color(t))});

  /// Giảm mọi mục xuống còn [k] phần, để lớp làm đẹp hiện lên và tan đi êm trong video.
  FaceEdit faded(double k) => k >= 1
      ? this
      : FaceEdit(own: {for (final e in flatten().entries) e.key: (e.value.$1 * k, e.value.$2)});

  /// Những mục PRO đang thực sự dùng.
  bool get usesPro =>
      (look != null && !look!.free && amount > 0) ||
      own.entries.any((e) => e.value.$1 != 0 && (!e.key.free || (e.key.colors.isNotEmpty && e.value.$2 >= freeColors)));

  Map<BeautyTool, Setting> flatten() => {
        for (final t in BeautyTool.values) if (value(t) != 0) t: (value(t), color(t)),
      };
}

/// Nước ảnh, áp cho cả tấm.
enum PhotoTool {
  light('Brightness', free: true, signed: true),
  contrast('Contrast', free: true, signed: true),
  highlights('Highlights', signed: true),
  shadows('Shadows', signed: true),
  warm('Warmth', free: true, signed: true),
  tint('Tint', signed: true),
  saturation('Saturation', free: true, signed: true),
  vibrance('Vibrance', signed: true),
  clarity('Clarity', signed: true),
  sharpen('Sharpen'),
  dreamy('Dreamy'),
  fade('Fade'),
  grain('Film grain'),
  vignette('Vignette'),
  background('Portrait blur'),
  spotlight('Face light');

  const PhotoTool(this.label, {this.free = false, this.signed = false});
  final String label;
  final bool free, signed;
}

/// Bộ lọc: các mức chỉnh có sẵn, thêm màu ngả của vùng tối và vùng sáng.
class PhotoFilter {
  const PhotoFilter(this.name, this.set, {this.dark = _none, this.hot = _none, this.free = false});
  static const _none = (0.0, 0.0, 0.0);
  final String name;
  final Map<PhotoTool, double> set;
  final (double, double, double) dark, hot;
  final bool free;
}

const photoFilters = [
  PhotoFilter('Clear', free: true, {PhotoTool.light: .12, PhotoTool.contrast: .12, PhotoTool.vibrance: .25, PhotoTool.clarity: .25}),
  PhotoFilter('Milk', free: true, {PhotoTool.light: .25, PhotoTool.contrast: -.15, PhotoTool.saturation: -.12, PhotoTool.shadows: .25},
      hot: (.02, .015, .02)),
  PhotoFilter('Peach', free: true, {PhotoTool.light: .12, PhotoTool.warm: .2, PhotoTool.tint: .25, PhotoTool.vibrance: .15},
      hot: (.035, .008, 0)),
  PhotoFilter('Tokyo', {PhotoTool.light: .2, PhotoTool.contrast: -.1, PhotoTool.warm: -.25, PhotoTool.saturation: -.1, PhotoTool.fade: .25},
      dark: (0, .015, .035)),
  PhotoFilter('Golden', {PhotoTool.warm: .6, PhotoTool.light: .08, PhotoTool.contrast: .1, PhotoTool.dreamy: .25, PhotoTool.vibrance: .15},
      hot: (.05, .025, -.02)),
  PhotoFilter('Film', {PhotoTool.contrast: .15, PhotoTool.fade: .4, PhotoTool.grain: .35, PhotoTool.warm: .15, PhotoTool.saturation: -.1},
      dark: (-.01, .015, .02), hot: (.03, .02, -.02)),
  PhotoFilter('Kodachrome', {PhotoTool.contrast: .35, PhotoTool.warm: .3, PhotoTool.saturation: .15, PhotoTool.grain: .15},
      dark: (.01, 0, .015), hot: (.03, .015, -.03)),
  PhotoFilter('Cinema', {PhotoTool.contrast: .25, PhotoTool.saturation: -.1, PhotoTool.vignette: .3},
      dark: (-.03, .01, .04), hot: (.045, .015, -.03)),
  PhotoFilter('Rose', {PhotoTool.tint: .5, PhotoTool.light: .12, PhotoTool.dreamy: .3, PhotoTool.contrast: -.05},
      dark: (.02, 0, .015), hot: (.03, 0, .015)),
  PhotoFilter('Sakura', {PhotoTool.light: .25, PhotoTool.tint: .4, PhotoTool.contrast: -.2, PhotoTool.fade: .2, PhotoTool.vibrance: .2}),
  PhotoFilter('Forest', {PhotoTool.warm: -.05, PhotoTool.tint: -.35, PhotoTool.contrast: .1, PhotoTool.saturation: -.15, PhotoTool.fade: .2},
      dark: (-.01, .02, .01)),
  PhotoFilter('Ocean', {PhotoTool.warm: -.45, PhotoTool.contrast: .15, PhotoTool.vibrance: .3, PhotoTool.clarity: .2},
      dark: (-.02, 0, .03)),
  PhotoFilter('Night', {PhotoTool.shadows: .45, PhotoTool.highlights: -.4, PhotoTool.contrast: .15, PhotoTool.warm: -.15, PhotoTool.dreamy: .35},
      dark: (.01, -.005, .03)),
  PhotoFilter('Studio', {PhotoTool.spotlight: .6, PhotoTool.contrast: .12, PhotoTool.clarity: .15, PhotoTool.background: .35}),
  PhotoFilter('Mono', {PhotoTool.saturation: -1, PhotoTool.contrast: .25, PhotoTool.clarity: .2}),
  PhotoFilter('Noir', {PhotoTool.saturation: -1, PhotoTool.contrast: .6, PhotoTool.grain: .4, PhotoTool.vignette: .5}),
];

@immutable
class PhotoLook {
  const PhotoLook({this.filter, this.amount = 1, this.own = const {}});
  final PhotoFilter? filter;
  final double amount;
  final Map<PhotoTool, double> own;

  /// Mức tự kéo được cộng thêm vào bộ lọc, nên đổi bộ lọc không mất phần đã chỉnh.
  double value(PhotoTool t) =>
      ((own[t] ?? 0) + (filter?.set[t] ?? 0) * amount).clamp(t.signed ? -1.0 : 0.0, 1.0);
  bool get isEmpty => PhotoTool.values.every((t) => value(t) == 0);
  bool get usesPro =>
      (filter != null && !filter!.free && amount > 0) || own.entries.any((e) => e.value != 0 && !e.key.free);

  PhotoLook withFilter(PhotoFilter? f) => PhotoLook(filter: f, own: own);
  PhotoLook withAmount(double a) => PhotoLook(filter: filter, amount: a, own: own);
  PhotoLook put(PhotoTool t, double v) => PhotoLook(filter: filter, amount: amount, own: {...own, t: v});
}

@immutable
class BeautyState {
  const BeautyState({this.faces = const {}, this.photo = const PhotoLook()});
  final Map<int, FaceEdit> faces;
  final PhotoLook photo;
  FaceEdit face(int i) => faces[i] ?? const FaceEdit();
  bool get isEmpty => photo.isEmpty && faces.values.every((f) => f.isEmpty);
  bool get usesPro => photo.usesPro || faces.values.any((f) => f.usesPro);
  BeautyState withFace(int i, FaceEdit e) => BeautyState(faces: {...faces, i: e}, photo: photo);
  BeautyState withPhoto(PhotoLook p) => BeautyState(faces: faces, photo: p);
}
