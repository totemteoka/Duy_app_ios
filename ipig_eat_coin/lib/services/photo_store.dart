import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Ảnh mục tiêu, chép vào thư mục riêng của app.
class PhotoStore {
  static Directory? _dir;

  static Future<void> init() async {
    try {
      final d = Directory('${(await getApplicationDocumentsDirectory()).path}/photos');
      await d.create(recursive: true);
      _dir = d;
    } catch (e) {
      debugPrint('Photos unavailable: $e');
    }
  }

  static File? file(String? name) {
    final d = _dir;
    return d == null || name == null ? null : File('${d.path}/$name');
  }

  /// Trả về tên file đã lưu, hoặc null nếu người dùng không chọn.
  static Future<String?> pick(ImageSource source) async {
    final d = _dir;
    if (d == null) return null;
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1400, maxHeight: 1400, imageQuality: 85);
    if (x == null) return null;
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File('${d.path}/$name').writeAsBytes(await x.readAsBytes());
    return name;
  }

  static Future<void> delete(String name) async {
    try {
      await file(name)?.delete();
    } catch (e) {
      debugPrint('Photo delete: $e');
    }
  }
}
