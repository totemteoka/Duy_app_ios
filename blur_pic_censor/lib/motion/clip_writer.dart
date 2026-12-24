import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'motion_look.dart';
import 'motion_scene.dart';

/// Ghi ảnh động thành video MP4. Phía máy: FrameWriter.kt (Android), FramesChannel.swift (iOS).
class ClipWriter {
  static ClipWriter instance = ClipWriter();
  static const _ch = MethodChannel('blur_pic_censor/frames');
  static const fps = 30;

  Future<void> start(String path, int w, int h) => _ch.invokeMethod('start', {'path': path, 'width': w, 'height': h, 'fps': fps});
  Future<void> add(Uint8List rgba) => _ch.invokeMethod('add', rgba);

  /// Nối lặp lại [loops] lần. Không phải nén lại nên video dài cũng xong ngay.
  Future<void> finish(int loops) => _ch.invokeMethod('finish', {'loops': loops});
  Future<void> abort() => _ch.invokeMethod('abort');

  /// Trả về đường dẫn file, hoặc null nếu [cancelled].
  Future<String?> export(MotionScene scene, MotionLook look,
      {int loops = 1, required void Function(double p) onProgress, required bool Function() cancelled}) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/export');
    await dir.create(recursive: true);
    final path = '${dir.path}/LivePhoto_${DateTime.now().microsecondsSinceEpoch}.mp4';
    final total = (MotionScene.seconds * fps).round();
    await start(path, scene.photo.width, scene.photo.height);
    try {
      Future<void>? last;
      for (var i = 0; i < total; i++) {
        if (cancelled()) {
          await last;
          await abort();
          return null;
        }
        final img = scene.render(look, i / total);
        final ByteData data;
        try {
          data = (await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
        } finally {
          img.dispose();
        }
        // Khung trước được nén trong lúc khung này đang vẽ.
        await last;
        last = add(data.buffer.asUint8List());
        last.ignore();
        onProgress((i + 1) / total);
      }
      await last;
      await finish(loops);
      return path;
    } catch (_) {
      await abort();
      rethrow;
    }
  }
}
