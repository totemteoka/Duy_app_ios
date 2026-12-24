import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../models/edit_state.dart';
import '../services/vision.dart';
import 'effects.dart';
import 'renderer.dart';

/// Tấm ảnh đang sửa cùng các dữ liệu tính ra từ nó.
class Photo {
  Photo(this.image) : effects = EffectBank(image);
  final ui.Image image;
  final EffectBank effects;

  /// Độ đục = mức thuộc về nền. null khi chưa tách chủ thể.
  ui.Image? backgroundMask;

  Size get size => Size(image.width.toDouble(), image.height.toDouble());

  /// Cạnh dài tối đa khi mở ảnh (12 MP). Ảnh 48 MP để nguyên sẽ chiếm gần 200 MB bộ nhớ.
  static const maxSide = 4096;

  static Future<Photo> open(String path) async {
    final buf = await ui.ImmutableBuffer.fromFilePath(path);
    final codec = await ui.instantiateImageCodecWithSize(buf, getTargetSize: (w, h) {
      if (w <= maxSide && h <= maxSide) return const ui.TargetImageSize();
      return w >= h ? const ui.TargetImageSize(width: maxSide) : const ui.TargetImageSize(height: maxSide);
    });
    final frame = await codec.getNextFrame();
    codec.dispose();
    return Photo(frame.image);
  }

  void dispose() {
    effects.dispose();
    backgroundMask?.dispose();
    image.dispose();
  }
}

enum ExportFormat { jpeg, png }

/// Xuất ra file tạm. File được mã hóa lại từ điểm ảnh nên không còn vị trí GPS, ngày giờ
/// hay thông tin máy ảnh của ảnh gốc.
Future<String> exportPhoto(Photo photo, EditState s,
    {double maxSide = double.infinity, ExportFormat format = ExportFormat.jpeg}) async {
  final img = await renderDocument(photo, s, maxSide: maxSide);
  try {
    final dir = Directory('${(await getTemporaryDirectory()).path}/export');
    await dir.create(recursive: true);
    final name = '${dir.path}/BlurPic_${DateTime.now().microsecondsSinceEpoch}';
    if (format == ExportFormat.jpeg) {
      final raw = await img.toByteData();
      if (raw != null &&
          await Vision.instance.encodeJpeg(raw.buffer.asUint8List(), img.width, img.height, '$name.jpg')) {
        return '$name.jpg';
      }
    }
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    await File('$name.png').writeAsBytes(png!.buffer.asUint8List());
    return '$name.png';
  } finally {
    img.dispose();
  }
}

/// Xóa ảnh đã xuất và ảnh chụp tạm từ các lần trước.
Future<void> clearTemp() async {
  final cache = await getTemporaryDirectory();
  final old = <FileSystemEntity>[Directory('${cache.path}/export')];
  // Bản sao do trình chọn ảnh, video tạo ra: iOS để thẳng trong tmp, Android để trong thư mục tên UUID.
  try {
    if (Platform.isIOS) {
      old.addAll(await Directory.systemTemp.list().where((e) => e is File).toList());
    } else {
      final uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
      old.addAll(await cache.list().where((e) => e is Directory && uuid.hasMatch(e.uri.pathSegments.lastWhere((p) => p.isNotEmpty))).toList());
    }
  } catch (_) {}
  for (final e in old) {
    try {
      if (await e.exists()) await e.delete(recursive: true);
    } catch (_) {}
  }
}
