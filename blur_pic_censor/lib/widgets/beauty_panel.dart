import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../beauty/beauty_engine.dart';
import '../beauty/beauty_state.dart';
import '../beauty/face_mesh.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import 'effect_panel.dart';
import 'tiles.dart';

enum BeautyTab {
  looks('Looks', Icons.auto_awesome),
  skin('Skin', Icons.face_retouching_natural, BeautyGroup.skin),
  face('Face', Icons.face, BeautyGroup.face),
  eyes('Eyes', Icons.visibility_outlined, BeautyGroup.eyes),
  lips('Lips', Icons.sentiment_satisfied_alt, BeautyGroup.lips),
  makeup('Makeup', Icons.brush_outlined, BeautyGroup.makeup),
  filters('Filters', Icons.photo_filter),
  adjust('Adjust', Icons.tune);

  const BeautyTab(this.label, this.icon, [this.group]);
  final String label;
  final IconData icon;
  final BeautyGroup? group;
  bool get needsFace => this != filters && this != adjust;
}

/// Mục đang mở trong bảng làm đẹp.
class PanelPick {
  PanelPick(this.tab);
  BeautyTab tab;
  final tool = <BeautyGroup, BeautyTool>{};
  PhotoTool photoTool = PhotoTool.light;

  void choose(BeautyTool t) {
    tool[t.group] = t;
    tab = BeautyTab.values.firstWhere((x) => x.group == t.group);
  }
}

/// Ô chọn phong cách: chính khuôn mặt [face] trong [source] sau khi áp [look].
ui.Image lookPicture(BeautyEngine engine, ui.Image source, BeautyFace face, BeautyLook look) {
  final g = face.at(Size(source.width.toDouble(), source.height.toDouble()));
  final small = scaleImage(source, math.max(source.width, source.height) * math.min(1, 200 / g.unit));
  final s = face.at(Size(small.width.toDouble(), small.height.toDouble()));
  final img = engine.render(small, [face], BeautyState(faces: {0: FaceEdit(look: look)}), null);
  small.dispose();
  final box = Rect.fromCenter(center: s.center, width: s.unit * 1.5, height: s.unit * 1.5);
  try {
    return drawImage(const Size(180, 180), (c) =>
        c.drawImageRect(img, box, const Rect.fromLTWH(0, 0, 180, 180), Paint()..filterQuality = FilterQuality.medium));
  } finally {
    img.dispose();
  }
}

/// Ô chọn bộ lọc, đưa ra từng ô một để không chặn thao tác. Dừng khi [alive] trả về false.
Future<void> filterPictures(BeautyEngine engine, ui.Image source, List<BeautyFace> faces, ui.Image? people,
    {required bool Function() alive, required void Function(String name, ui.Image image) put}) async {
  final small = scaleImage(source, 260), size = Size(small.width.toDouble(), small.height.toDouble());
  final input = engine.prepare(small, faces, people);
  for (final f in photoFilters) {
    if (!alive()) break;
    put(f.name, drawImage(size, (c) => input.paint(c, size, PhotoLook(filter: f))));
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
  input.dispose();
  small.dispose();
}

/// Bảng công cụ làm đẹp, dùng chung cho ảnh và video.
class BeautyPanel extends StatelessWidget {
  const BeautyPanel({super.key, required this.pick, required this.onPick, required this.edit, required this.photo,
      required this.onFace, required this.onPhoto, required this.onEnd, required this.lookPics, required this.filterPics,
      this.ready = true, this.note, this.noFace, this.hasPeople = false, this.spotlight = true, this.mine = const [],
      this.onSaveLook, this.onForget});
  final PanelPick pick;
  final VoidCallback onPick, onEnd;
  final FaceEdit edit;
  final PhotoLook photo;

  /// [live]: đang kéo dở, chưa phải một bước để hoàn tác.
  final void Function(FaceEdit Function(FaceEdit e) f, bool live) onFace;
  final void Function(PhotoLook p, bool live) onPhoto;
  final Map<String, ui.Image> lookPics, filterPics;
  final bool ready, hasPeople, spotlight;

  /// [noFace]: lời báo khi không có mặt nào để chỉnh.
  final String? note, noFace;
  final List<BeautyLook> mine;
  final VoidCallback? onSaveLook;
  final void Function(BeautyLook l)? onForget;

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium, tab = pick.tab;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (note != null && tab.needsFace)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(note!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ),
      const SizedBox(height: 8),
      SizedBox(
        height: 188,
        child: switch (tab) {
          _ when !ready => null,
          _ when tab.needsFace && noFace != null => Center(
              child: Text(noFace!, style: const TextStyle(color: AppColors.muted))),
          BeautyTab.looks => _looks(pro),
          BeautyTab.filters => _filters(pro),
          BeautyTab.adjust => _adjust(pro),
          _ => _tools(tab.group!, pro),
        },
      ),
      const Divider(height: 1),
      SizedBox(
        height: 60,
        child: ScrollRow([
          for (final t in BeautyTab.values)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                pick.tab = t;
                onPick();
              },
              child: Container(
                width: 66,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(t.icon, size: 22, color: tab == t ? AppColors.accent : Colors.white70),
                  const SizedBox(height: 3),
                  Text(t.label, style: TextStyle(fontSize: 11.5, color: tab == t ? AppColors.accent : AppColors.muted)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }

  Widget _amount(String label, double value, void Function(double v, bool live) set, {bool signed = false}) => Row(children: [
        Expanded(
          child: LabeledSlider(
            label: label,
            value: value * 100,
            min: signed ? -100 : 0,
            max: 100,
            // Dính về 0 cho dễ trả lại như cũ.
            onChanged: (v) => set(signed && v.abs() < 4 ? 0 : v / 100, true),
            onChangeEnd: onEnd,
          ),
        ),
        SizedBox(width: 44, child: Text('${(value * 100).round()}', style: const TextStyle(fontSize: 13, color: AppColors.muted))),
      ]);

  Widget _looks(bool pro) => Column(children: [
        SizedBox(
          height: 112,
          child: ScrollRow([
            ChoiceTile(label: 'Original', selected: edit.isEmpty, onTap: () => onFace((_) => const FaceEdit(), false),
                child: const Icon(Icons.block, color: AppColors.muted)),
            if (onSaveLook != null)
              ChoiceTile(label: 'Save mine', selected: false, onTap: onSaveLook!, child: const Icon(Icons.add, color: AppColors.accent)),
            for (final l in [...mine, ...beautyLooks])
              ChoiceTile(
                label: l.name,
                selected: edit.look?.name == l.name,
                locked: !l.free && !pro,
                onTap: () => onFace((e) => e.withLook(l), false),
                onLongPress: l.mine && onForget != null ? () => onForget!(l) : null,
                child: lookPics[l.name] == null
                    ? DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [l.swatch.$1, l.swatch.$2])))
                    : RawImage(image: lookPics[l.name], fit: BoxFit.cover),
              ),
          ]),
        ),
        if (edit.look != null)
          _amount('Strength', edit.amount, (v, live) => onFace((e) => e.withAmount(v), live))
        else
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('Pick a style, then fine-tune it in the other tabs.',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ),
      ]);

  Widget _tools(BeautyGroup group, bool pro) {
    final all = BeautyTool.values.where((t) => t.group == group).toList();
    final t = pick.tool[group] ?? all.first;
    return Column(children: [
      SizedBox(
        height: 84,
        child: ScrollRow([
          for (final x in all)
            DialTile(label: x.label, value: edit.value(x), selected: t == x, locked: !x.free && !pro, onTap: () {
              pick.tool[group] = x;
              onPick();
              // Mục có màu thì chạm vào là thấy ngay.
              if (x.colors.isNotEmpty && edit.value(x) == 0) onFace((e) => e.put(x, value: .6), false);
            }),
        ]),
      ),
      _amount(t.label, edit.value(t), (v, live) => onFace((e) => e.put(t, value: v), live), signed: t.signed),
      if (t.colors.isNotEmpty)
        SizedBox(
          height: 52,
          child: ScrollRow([
            for (final (i, c) in t.colors.indexed)
              GestureDetector(
                onTap: () => onFace((e) => e.put(t, value: e.value(t) == 0 ? .6 : null, color: i), false),
                child: Container(
                  width: 36,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: edit.color(t) == i && edit.value(t) > 0 ? Colors.white : Colors.white24,
                        width: edit.color(t) == i && edit.value(t) > 0 ? 3 : 1),
                  ),
                  child: t.free && i >= freeColors && !pro ? const Icon(Icons.lock, size: 13, color: Colors.white) : null,
                ),
              ),
          ]),
        ),
    ]);
  }

  Widget _filters(bool pro) => Column(children: [
        SizedBox(
          height: 112,
          child: ScrollRow([
            ChoiceTile(label: 'Original', selected: photo.filter == null,
                onTap: () => onPhoto(photo.withFilter(null), false),
                child: const Icon(Icons.block, color: AppColors.muted)),
            for (final f in photoFilters)
              ChoiceTile(
                label: f.name,
                selected: photo.filter == f,
                locked: !f.free && !pro,
                onTap: () => onPhoto(photo.withFilter(f), false),
                child: filterPics[f.name] == null
                    ? const SizedBox()
                    : RawImage(image: filterPics[f.name], fit: BoxFit.cover),
              ),
          ]),
        ),
        if (photo.filter != null)
          _amount('Strength', photo.amount, (v, live) => onPhoto(photo.withAmount(v), live)),
      ]);

  Widget _adjust(bool pro) {
    final own = photo.own[pick.photoTool] ?? 0;
    return Column(children: [
      SizedBox(
        height: 84,
        child: ScrollRow([
          for (final x in PhotoTool.values)
            if (x != PhotoTool.background || hasPeople)
              if (x != PhotoTool.spotlight || spotlight)
                DialTile(label: x.label, value: photo.own[x] ?? 0, selected: pick.photoTool == x, locked: !x.free && !pro,
                    onTap: () {
                      pick.photoTool = x;
                      onPick();
                    }),
        ]),
      ),
      _amount(pick.photoTool.label, own, (v, live) => onPhoto(photo.put(pick.photoTool, v), live),
          signed: pick.photoTool.signed),
    ]);
  }
}
