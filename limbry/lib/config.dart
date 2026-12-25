import 'package:flutter/foundation.dart';

/// Link pháp lý hiển thị trong app. Apple yêu cầu màn bán gói thuê bao phải có
/// link Điều khoản sử dụng (EULA) và Chính sách quyền riêng tư.
class AppConfig {
  /// TODO: điền Apple ID của app sau khi tạo app trên App Store Connect. Để trống thì ẩn nút đánh giá.
  static const appStoreId = '';

  /// TODO trước khi nộp store: đăng trang trong docs/LEGAL_PAGES.md rồi dán link vào đây.
  /// Để trống thì app ẩn nút Privacy Policy, và Apple sẽ từ chối gói PRO.
  static const privacyPolicyUrl = '';

  static bool get android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// EULA chuẩn của Apple.
  static String get termsUrl => android
      ? 'https://play.google.com/about/play-terms/'
      : 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

  static const supportEmail = 'nicepeople.studio@gmail.com';
  static const appVersion = '1.0.0';
  static String get manageSubscriptionsUrl => android
      ? 'https://play.google.com/store/account/subscriptions?package=com.honghoa.limbry'
      : 'https://apps.apple.com/account/subscriptions';
  static const reviewUrl = 'https://apps.apple.com/app/id$appStoreId?action=write-review';

  /// Nguồn của các lời khuyên sức khỏe. Apple (mục 1.4.1) yêu cầu dẫn nguồn ngay trong app.
  static const sources = [
    ('How much to move each week', 'World Health Organization, 2020 guidelines', 'https://www.who.int/publications/i/item/9789240015128'),
    ('Weekly activity for adults', 'CDC', 'https://www.cdc.gov/physical-activity-basics/guidelines/adults.html'),
    ('Healthy diet', 'World Health Organization', 'https://www.who.int/news-room/fact-sheets/detail/healthy-diet'),
    ('How to build a plate', 'Harvard T.H. Chan School of Public Health', 'https://nutritionsource.hsph.harvard.edu/healthy-eating-plate/'),
    ('Daily energy estimate', 'Mifflin and St Jeor, 1990', 'https://pubmed.ncbi.nlm.nih.gov/2305711/'),
    ('Protein and exercise', 'International Society of Sports Nutrition, 2017', 'https://pubmed.ncbi.nlm.nih.gov/28642676/'),
    ('Calories burned (MET values)', 'Compendium of Physical Activities', 'https://pacompendium.com/'),
    ('Sleep for adults', 'CDC', 'https://www.cdc.gov/sleep/about/index.html'),
    ('Training heart rate', 'American Heart Association', 'https://www.heart.org/en/healthy-living/exercise-and-physical-activity/fitness-basics/target-heart-rates'),
    ('Back pain', 'NHS', 'https://www.nhs.uk/conditions/back-pain/'),
    ('Sprains and strains', 'NHS', 'https://www.nhs.uk/conditions/sprains-and-strains/'),
    ('Exercise in pregnancy', 'NHS', 'https://www.nhs.uk/pregnancy/keeping-well/exercise/'),
    ('Breathing for stress', 'NHS', 'https://www.nhs.uk/mental-health/self-help/guides-tools-and-activities/breathing-exercises-for-stress/'),
    ('Less salt', 'World Health Organization', 'https://www.who.int/news-room/fact-sheets/detail/sodium-reduction'),
  ];
}
