import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../beauty/face_mesh.dart';
import '../beauty/face_outline.dart';
import '../engine/effects.dart' show imageFromRgba;

/// Một khung hình từ camera, đã xoay đứng và soi gương nếu là camera trước.
class CameraFrame {
  CameraFrame(this.image, this.faces);
  final ui.Image image;
  final List<BeautyFace> faces;
}

class CameraInfo {
  const CameraInfo({this.front = true, this.both = true, this.flash = false, this.zoom = 1});

  /// Đang dùng camera trước; [both] nếu máy có cả hai mặt.
  final bool front, both, flash;
  final double zoom;
}

/// 'denied': chưa được phép dùng camera; 'none': máy không có camera; còn lại là lỗi khác.
class CameraFailure implements Exception {
  const CameraFailure(this.code);
  final String code;
  @override
  String toString() => 'CameraFailure($code)';
}

/// Camera của máy. Phía máy: CameraChannel.kt (Android), CameraChannel.swift (iOS).
class CameraFeed {
  static CameraFeed instance = CameraFeed();
  static const _ch = MethodChannel('blur_pic_censor/camera');

  /// [video]: sắp quay video (iPhone phải mở camera ở chế độ khác thì hình mới đủ nét).
  Future<CameraInfo> open({required bool front, bool video = false}) async {
    try {
      final r = (await _ch.invokeMapMethod<String, Object?>('open', {'front': front, 'video': video}))!;
      return CameraInfo(front: r['front']! as bool, both: r['both']! as bool, flash: r['flash']! as bool,
          zoom: (r['zoom']! as num).toDouble());
    } on PlatformException catch (e) {
      throw CameraFailure(e.code);
    } on MissingPluginException {
      throw const CameraFailure('none');
    }
  }

  /// Khung hình kế tiếp, hoặc null khi camera vừa đóng. [faces]: dò cả lưới mặt.
  Future<CameraFrame?> next({required bool faces}) async {
    final r = await _ch.invokeMapMethod<String, Object?>('next', {'faces': faces});
    if (r == null) return null;
    final bytes = r['bytes']! as Uint8List, w = r['width']! as int, h = r['height']! as int;
    final size = Size(w.toDouble(), h.toDouble());
    final found = [
      for (final f in r['faces']! as List)
        if (meshFrom(f, size) case final mesh?) BeautyFace.measure(mesh, bytes, w, h),
    ];
    return CameraFrame(await imageFromRgba(bytes, w, h), found);
  }

  /// Chụp ảnh nét đủ cỡ vào [path]. [flash]: 'off', 'auto' hoặc 'on'.
  Future<void> shoot(String path, {String flash = 'off'}) => _ch.invokeMethod('shoot', {'path': path, 'flash': flash});

  /// Bắt đầu quay video vào [path]; khung ngắm vẫn chạy. Trả về false nếu quay được nhưng không có tiếng.
  Future<bool> record(String path) async => await _ch.invokeMethod<bool>('record', {'path': path}) ?? true;

  /// Dừng quay. Trả về true nếu file cần lật lại cho giống lúc ngắm, null nếu không quay được gì.
  Future<bool?> stopRecording() => _ch.invokeMethod<bool>('stopRecording');
  Future<void> zoom(double ratio) => _ch.invokeMethod('zoom', {'ratio': ratio});
  Future<void> focus(Offset at) => _ch.invokeMethod('focus', {'x': at.dx, 'y': at.dy});
  Future<void> close() => _ch.invokeMethod('close');
  Future<void> openSettings() => _ch.invokeMethod('settings');
}

/// Làm êm lưới mặt giữa các khung: đứng yên thì giữ chặt cho khỏi rung, cử động nhanh thì theo ngay.
class FaceSmoother {
  List<BeautyFace> _last = const [];

  List<BeautyFace> call(List<BeautyFace> now) {
    final out = <BeautyFace>[];
    for (final f in now) {
      BeautyFace? near;
      var best = .12;
      for (final o in _last) {
        final d = (o.points[4] - f.points[4]).distance;
        if (d < best) {
          best = d;
          near = o;
        }
      }
      out.add(near == null ? f : _mix(near, f));
    }
    return _last = out;
  }

  static BeautyFace _mix(BeautyFace a, BeautyFace b) {
    var moved = 0.0;
    for (final i in const [4, 10, 152, 234, 454, 61, 291]) {
      moved += (a.points[i] - b.points[i]).distance / 7;
    }
    final wide = (b.points[454] - b.points[234]).distance + 1e-6;
    final k = (moved / wide * 14).clamp(.3, 1.0);
    // Mí mắt và môi chớp mở nhanh dù đầu đứng yên, nên điểm nào đi xa thì điểm đó được theo sát hơn.
    Offset mix(Offset p, Offset q) => Offset.lerp(p, q, ((q - p).distance / wide * 22).clamp(k, 1.0))!;
    return BeautyFace([for (var i = 0; i < b.points.length; i++) mix(a.points[i], b.points[i])],
        irises: [for (final (i, p) in b.irises.indexed) i < a.irises.length ? mix(a.irises[i], p) : p],
        skin: Color.lerp(a.skin, b.skin, .15)!);
  }

  void reset() => _last = const [];
}
