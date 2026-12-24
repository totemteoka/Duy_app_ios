// Chạy test trên máy ảo/điện thoại Android, dùng khi Windows chặn flutter_tester.exe:
//   flutter run -d <thiết bị> -t tool/device_tests.dart
// Thêm --dart-define=NATIVE=true để chạy phần nhận diện và video thật (xem tool/native_tests.dart),
// hoặc NATIVE=beauty cho phần làm đẹp (tool/beauty_tests.dart), NATIVE=scene cho nền và người (tool/scene_tests.dart),
// NATIVE=motion cho camera và ảnh động (tool/motion_tests.dart), NATIVE=clip cho làm đẹp video (tool/clip_tests.dart).
import 'dart:io';

import '../test/engine_test.dart' as engine;
import '../test/features_test.dart' as features;
import '../test/paywall_test.dart' as paywall;
import '../test/subscription_scenarios_test.dart' as subs;
import 'beauty_tests.dart' as beauty;
import 'clip_tests.dart' as clip;
import 'motion_tests.dart' as motion;
import 'native_tests.dart' as native;
import 'scene_tests.dart' as scene;

void main() {
  var only = const String.fromEnvironment('NATIVE');
  // NATIVE=file: đọc tên bộ test từ suite.txt trên máy, để một bản build chạy được mọi bộ.
  if (only == 'file') {
    only = File('/sdcard/Android/data/com.honghoa.blurcensor/files/suite.txt').readAsStringSync().trim();
  }
  if (only == 'beauty') return beauty.main();
  if (only == 'scene') return scene.main();
  if (only == 'motion') return motion.main();
  if (only == 'clip') return clip.main();
  if (only == 'true') return native.main();
  // subs: riêng các kịch bản mua gói (chậm nhất); quick: phần còn lại; để trống: tất cả.
  if (only == 'subs') {
    paywall.main();
    return subs.main();
  }
  engine.main();
  features.main();
  paywall.main();
  if (only != 'quick') subs.main();
}
