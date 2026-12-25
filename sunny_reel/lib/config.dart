import 'package:flutter/foundation.dart';

/// Link pháp lý hiển thị ở màn PRO. Apple bắt buộc có Điều khoản và Chính sách quyền riêng tư.
class AppConfig {
  /// TODO trước khi nộp store: đăng trang chính sách rồi dán link vào đây. Để trống thì app ẩn nút,
  /// và Apple sẽ từ chối gói PRO.
  static const privacyPolicyUrl = '';

  static bool get android => defaultTargetPlatform == TargetPlatform.android;

  /// EULA chuẩn của Apple.
  static String get termsUrl =>
      android ? 'https://play.google.com/about/play-terms/' : 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';
  static String get manageUrl => android
      ? 'https://play.google.com/store/account/subscriptions?package=com.honghoa.sunnyreel'
      : 'https://apps.apple.com/account/subscriptions';
}
