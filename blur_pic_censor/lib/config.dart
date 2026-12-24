/// Link và thông tin liên hệ. Apple yêu cầu màn hình bán gói thuê bao phải có link
/// Điều khoản sử dụng (EULA) và Chính sách quyền riêng tư.
class AppConfig {
  static const appStoreId = '992043277';
  static const appName = 'Blur Pic & Censor My Photo';

  /// Dán link trang đã đăng (nội dung: docs/LEGAL_PAGES.md) TRƯỚC KHI NỘP APP.
  /// Để trống thì app mở bản chính sách có sẵn bên trong app.
  static const privacyPolicyUrl = '';

  /// EULA chuẩn của Apple. Có thể thay bằng trang riêng trong docs/LEGAL_PAGES.md.
  static const termsUrl = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

  static const supportEmail = 'honghoa82.ios@gmail.com';
  static const appVersion = '2.0.0';

  static const manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';
  static const appUrl = 'https://apps.apple.com/app/id$appStoreId';
  static const reviewUrl = '$appUrl?action=write-review';
}
