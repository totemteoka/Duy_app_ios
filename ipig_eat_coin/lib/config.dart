/// Link pháp lý hiển thị trong app. Apple yêu cầu màn bán gói thuê bao phải có
/// link Điều khoản sử dụng (EULA) và Chính sách quyền riêng tư.
class AppConfig {
  static const appStoreId = '966437894';

  /// TODO trước khi nộp store: đăng trang trong docs/LEGAL_PAGES.md rồi dán link vào đây.
  /// Để trống thì app ẩn nút Privacy Policy, và Apple sẽ từ chối gói PRO.
  static const privacyPolicyUrl = '';

  /// EULA chuẩn của Apple.
  static const termsUrl = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

  static const supportEmail = 'nicepeople.studio@gmail.com';
  static const appVersion = '2.0.0';
  static const manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';
  static const reviewUrl = 'https://apps.apple.com/app/id$appStoreId?action=write-review';
}
