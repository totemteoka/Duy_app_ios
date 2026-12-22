/// Link pháp lý hiển thị trong app. Apple yêu cầu màn hình bán gói thuê bao
/// phải có link Điều khoản sử dụng (EULA) và Chính sách quyền riêng tư.
///
/// Đã đăng: 3 trang trong docs/LEGAL_PAGES.md trên telegra.ph.
class AppConfig {
  static const appStoreId = '952171239';

  /// Chính sách quyền riêng tư. Dán vào App Store Connect › App Privacy › Privacy Policy URL.
  static const privacyPolicyUrl = 'https://telegra.ph/Privacy-Policy--Daily-Horoscope-Plus-12-21';

  /// User Privacy Choices URL trong App Store Connect.
  static const privacyChoicesUrl =
      'https://telegra.ph/User-Privacy-Choices--Daily-Horoscope-Plus-12-21';

  /// Điều khoản sử dụng (có điều khoản gói thuê bao tự gia hạn).
  static const termsUrl = 'https://telegra.ph/Terms-of-Use--Daily-Horoscope-Plus-12-21';

  /// Email hỗ trợ. TODO: thay bằng email thật của tài khoản Nice People.
  static const supportEmail = 'nicepeople.studio@gmail.com';

  static const appVersion = '2.0.1';

  static const manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';
  static const reviewUrl = 'https://apps.apple.com/app/id$appStoreId?action=write-review';
  static const appUrl = 'https://apps.apple.com/app/id$appStoreId';
}
