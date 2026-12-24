// Chạy test trên máy ảo/điện thoại Android, dùng khi Windows chặn flutter_tester.exe:
//   flutter run -d 127.0.0.1:5555 -t tool/device_tests.dart
// Thêm --dart-define=SUITE=goal, app, features, content hoặc subs để chạy riêng một phần.
import 'package:flutter_test/flutter_test.dart';

import '../test/app_test.dart' as app;
import '../test/content_test.dart' as content;
import '../test/features_test.dart' as features;
import '../test/goal_test.dart' as goal;
import '../test/subscription_scenarios_test.dart' as subs;

Future<void> main() async {
  // Đợi cửa sổ xoay dọc và có kích thước, nếu không khung hình đầu bị bỏ và mọi test giao diện đều hỏng.
  final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
  while (view.physicalSize.isEmpty || view.physicalSize.width > view.physicalSize.height) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await Future<void>.delayed(const Duration(seconds: 1));
  const only = String.fromEnvironment('SUITE');
  if (only.isEmpty || only == 'goal') goal.main();
  if (only.isEmpty || only == 'app') app.main();
  if (only.isEmpty || only == 'content') content.main();
  if (only.isEmpty || only == 'features') features.main();
  if (only.isEmpty || only == 'subs') subs.main();
}
