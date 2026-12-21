/// Link pháp lý hiển thị trong app. Apple yêu cầu màn hình bán gói thuê bao
/// phải có link Điều khoản sử dụng (EULA) và Chính sách quyền riêng tư.
class AppConfig {
  /// Chính sách quyền riêng tư (đăng trên telegra.ph). Dán link này vào
  /// App Store Connect › App Privacy › Privacy Policy URL.
  static const privacyPolicyUrl =
      'https://telegra.ph/Privacy-Policy-Fast--Safe-Internet-Browser-12-21';

  /// Các lựa chọn quyền riêng tư của người dùng (User Privacy Choices URL trong App Store Connect).
  static const privacyChoicesUrl =
      'https://telegra.ph/User-Privacy-Choices--Fast--Safe-Internet-Browser-12-21';

  /// Điều khoản sử dụng riêng của app (có điều khoản gói thuê bao tự gia hạn).
  static const termsUrl = 'https://telegra.ph/Terms-of-Use--Fast--Safe-Internet-Browser-12-21';

  static const appVersion = '2.0.0';
}
