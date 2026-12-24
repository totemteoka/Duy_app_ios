import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/device.dart';
import '../services/vault_store.dart';
import '../theme.dart';

/// Ảnh lấy qua iOS, được Flutter giữ trong bộ nhớ đệm như mọi ảnh khác.
class DeviceImage extends ImageProvider<DeviceImage> {
  const DeviceImage(this.id, this.size, this._load);

  factory DeviceImage.photo(Device d, String id, int size) => DeviceImage(id, size, () => d.thumb(id, size));
  factory DeviceImage.file(Device d, String path, int size, {required bool isVideo}) =>
      DeviceImage(path, size, () => d.fileImage(path, size, isVideo: isVideo));

  final String id;
  final int size;
  final Future<Uint8List?> Function() _load;

  @override
  Future<DeviceImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(DeviceImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_decode(key, decode));

  Future<ImageInfo> _decode(DeviceImage key, ImageDecoderCallback decode) async {
    try {
      final bytes = await _load();
      if (bytes == null || bytes.isEmpty) throw StateError('No image');
      final codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
      return ImageInfo(image: (await codec.getNextFrame()).image);
    } catch (_) {
      // Đừng nhớ lần lỗi: có mạng lại thì ảnh trên iCloud tải được.
      PaintingBinding.instance.imageCache.evict(key);
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is DeviceImage && other.id == id && other.size == size;
  @override
  int get hashCode => Object.hash(id, size);
}

class Picture extends StatelessWidget {
  const Picture(this.image, {super.key, this.fit = BoxFit.cover, this.label});
  final ImageProvider image;
  final BoxFit fit;
  final String? label;

  @override
  Widget build(BuildContext context) => Image(
        image: image,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        semanticLabel: label,
        frameBuilder: (_, child, frame, _) => frame == null ? const ColoredBox(color: Color(0x14000000)) : child,
        errorBuilder: (_, _, _) => const ColoredBox(
            color: Color(0x14000000), child: Center(child: Icon(Icons.image_not_supported_outlined, color: AppColors.muted))),
      );
}

String mediaLabel(Media m) =>
    '${m.isVideo ? 'Video' : m.isScreenshot ? 'Screenshot' : 'Photo'}, ${dateText(m.created)}, ${sizeText(m.bytes)}';

/// Một ô trong lưới. Chạm ô để xem lớn, chạm dấu tròn để chọn.
class MediaTile extends StatelessWidget {
  const MediaTile({super.key, required this.media, this.selected, this.onSelect, this.onOpen, this.badge});
  final Media media;
  final bool? selected;
  final VoidCallback? onSelect, onOpen;
  final String? badge;

  @override
  Widget build(BuildContext context) => _Tile(
        image: DeviceImage.photo(context.read<Device>(), media.id, 360),
        label: mediaLabel(media),
        text: media.isVideo ? '${lengthText(media.durationMs)} · ${sizeText(media.bytes)}' : sizeText(media.bytes),
        favorite: media.isFavorite,
        badge: badge,
        selected: selected,
        onSelect: onSelect,
        onOpen: onOpen,
      );
}

class VaultTile extends StatelessWidget {
  const VaultTile({super.key, required this.item, this.selected, this.onSelect, this.onOpen});
  final VaultItem item;
  final bool? selected;
  final VoidCallback? onSelect, onOpen;

  @override
  Widget build(BuildContext context) => _Tile(
        image: DeviceImage.file(context.read<Device>(), context.read<VaultStore>().pathOf(item.file), 360,
            isVideo: item.isVideo),
        label: '${item.isVideo ? 'Video' : 'Photo'} in vault',
        text: item.isVideo ? lengthText(item.durationMs) : null,
        selected: selected,
        onSelect: onSelect,
        onOpen: onOpen,
      );
}

class _Tile extends StatelessWidget {
  const _Tile(
      {required this.image, required this.label, this.text, this.favorite = false, this.badge, this.selected, this.onSelect, this.onOpen});
  final ImageProvider image;
  final String label;
  final String? text, badge;
  final bool favorite;
  final bool? selected;
  final VoidCallback? onSelect, onOpen;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(fit: StackFit.expand, children: [
          Semantics(
            button: true,
            label: label,
            child: GestureDetector(onTap: onOpen ?? onSelect, child: Picture(image)),
          ),
          if (text != null) Positioned(left: 5, bottom: 5, child: IgnorePointer(child: _Tag(text!))),
          if (badge != null)
            Positioned(left: 5, top: 5, child: IgnorePointer(child: _Tag(badge!, color: AppColors.mint, ink: AppColors.ink))),
          if (favorite)
            const Positioned(
                right: 6, bottom: 6, child: IgnorePointer(child: Icon(Icons.favorite, size: 17, color: Colors.white))),
          if (selected != null)
            Positioned(
              right: 0,
              top: 0,
              child: Semantics(
                button: true,
                checked: selected,
                label: 'Select $label',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onSelect,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 25,
                        height: 25,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected! ? AppColors.blue : Colors.black26,
                            border: Border.all(color: Colors.white, width: 2)),
                        child: selected! ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.color = Colors.black54, this.ink = Colors.white});
  final String text;
  final Color color, ink;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

const mediaGrid = SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 150, mainAxisSpacing: 6, crossAxisSpacing: 6);
