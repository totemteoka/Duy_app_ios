import 'services/platform.dart';

/// Link pháp lý hiển thị trong app. Apple yêu cầu màn bán gói thuê bao phải có
/// link Điều khoản sử dụng (EULA) và Chính sách quyền riêng tư.
class AppConfig {
  /// TODO: điền Apple ID của app sau khi tạo app trên App Store Connect. Để trống thì ẩn nút đánh giá.
  static const appStoreId = '';

  /// TODO trước khi nộp store: đăng trang trong docs/LEGAL_PAGES.md rồi dán link vào đây.
  /// Để trống thì app ẩn nút Privacy Policy, và Apple sẽ từ chối gói PRO.
  static const privacyPolicyUrl = '';

  /// EULA chuẩn của Apple.
  static String get termsUrl => Phone.android
      ? 'https://play.google.com/about/play-terms/'
      : 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

  static const supportEmail = 'nicepeople.studio@gmail.com';
  static const appVersion = '1.0.0';
  static String get manageSubscriptionsUrl => Phone.android
      ? 'https://play.google.com/store/account/subscriptions?package=com.honghoa.tidysafe'
      : 'https://apps.apple.com/account/subscriptions';
  static const reviewUrl = 'https://apps.apple.com/app/id$appStoreId?action=write-review';
}
