import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

/// Ảnh và video người dùng chọn từ album, chiếu trên máy quay: bản nét trong màn hình lật, bản mờ phía sau.
/// Dùng bộ chọn của hệ điều hành nên app không cần quyền đọc cả album.
class Album extends ChangeNotifier {
  List<String> _paths = [];
  int _at = 0;
  VideoPlayerController? player;

  bool get isOpen => _paths.isNotEmpty;
  String get path => _paths[_at];
  String get counter => '${_at + 1}/${_paths.length}';
  bool get isVideo => isVideoPath(path);

  static bool isVideoPath(String p) => const {'mp4', 'mov', 'm4v', '3gp', 'webm', 'mkv', 'avi'}.contains(p.split('.').last.toLowerCase());

  /// true nếu người dùng có chọn.
  Future<bool> pick() async {
    final files = await ImagePicker().pickMultipleMedia();
    if (files.isEmpty) return false;
    await openFiles([for (final f in files) f.path]);
    return true;
  }

  Future<void> openFiles(List<String> paths) async {
    _paths = paths;
    _at = 0;
    await _show();
  }

  Future<void> step(int by) async {
    _at = (_at + by) % _paths.length;
    await _show();
  }

  Future<void> _show() async {
    final old = player, now = path;
    player = null;
    notifyListeners();
    await old?.dispose();
    if (!isOpen || path != now || !isVideo) return;
    final p = VideoPlayerController.file(File(now));
    try {
      await p.initialize();
      await p.setLooping(true);
    } catch (e) {
      debugPrint('Album: $e');
    }
    // Trong lúc mở, người dùng có thể đã chuyển sang tấm khác hoặc đóng album.
    if (!isOpen || path != now || player != null) return p.dispose();
    player = p;
    if (p.value.isInitialized) await p.play();
    notifyListeners();
  }

  void toggle() {
    final p = player;
    if (p == null) return;
    // isPlaying đổi ngay khi gọi, không chờ máy phát.
    p.value.isPlaying ? p.pause() : p.play();
  }

  /// [keep] khi còn đang tráng: chưa xóa bản tạm.
  Future<void> close({bool keep = false}) async {
    final gone = _paths, old = player;
    _paths = [];
    player = null;
    notifyListeners();
    await old?.dispose();
    if (keep) return;
    // Bộ chọn chép ra bản tạm; chỉ xóa đúng các bản đó, không đụng ảnh gốc.
    final tmp = (await getTemporaryDirectory()).path;
    for (final p in gone) {
      if (p.startsWith('$tmp/')) File(p).delete().ignore();
    }
  }

  /// Hình đang chiếu. null khi video chưa sẵn sàng.
  Widget? picture(BoxFit fit) {
    if (!isOpen) return null;
    if (!isVideo) {
      return Image.file(File(path),
          fit: fit, cacheWidth: 1600, gaplessPlayback: true,
          errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white70, size: 80)));
    }
    final p = player;
    if (p == null || !p.value.isInitialized) return null;
    return FittedBox(fit: fit, clipBehavior: Clip.hardEdge, child: SizedBox.fromSize(size: p.value.size, child: VideoPlayer(p)));
  }

  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }
}
