import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Gói thuê bao PRO (Tuần / Tháng / Năm) của Daily Horoscope Plus, chạy qua RevenueCat. App không bán mua đứt.
///
/// RevenueCat kiểm tra hóa đơn với Apple/Google và cho biết gói còn hạn hay
/// không, nên app không cần server riêng. Khóa API truyền vào lúc build:
///   flutter build ipa --dart-define=RC_IOS_KEY=appl_xxx
///   flutter build appbundle --dart-define=RC_ANDROID_KEY=goog_xxx
class PremiumService extends ChangeNotifier {
  /// Tên "entitlement" tạo trong RevenueCat; mọi gói đều mở khóa entitlement này.
  static const entitlementId = 'premium';

  static const _iosKey = String.fromEnvironment('RC_IOS_KEY');
  static const _androidKey = String.fromEnvironment('RC_ANDROID_KEY');

  /// Bật để thử giao diện Premium khi chưa có khóa RevenueCat:
  ///   flutter run --dart-define=FAKE_PREMIUM=true
  static const _fakePremiumFlag = bool.fromEnvironment('FAKE_PREMIUM');

  /// Bản chụp ảnh store tắt giả lập PRO khi mở màn paywall (xem lib/shot_mode.dart).
  static bool fakeOverride = true;
  static bool get _fakePremium => _fakePremiumFlag && fakeOverride && !kReleaseMode;

  bool configured = false;
  bool isPremium = false;
  bool busy = false;
  String? activeProductId;
  DateTime? expiresAt;
  Offering? offering;
  String? lastError;

  String get _apiKey {
    if (kIsWeb) return '';
    if (Platform.isIOS || Platform.isMacOS) return _iosKey;
    if (Platform.isAndroid) return _androidKey;
    return '';
  }

  Future<void> init() async {
    if (_fakePremium) {
      isPremium = true;
      return;
    }
    if (_apiKey.isEmpty) {
      debugPrint('PremiumService: chưa có khóa RevenueCat, IAP tạm tắt.');
      return;
    }
    try {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.warn);
      await Purchases.configure(PurchasesConfiguration(_apiKey));
      configured = true;
      Purchases.addCustomerInfoUpdateListener(_apply);
      _apply(await Purchases.getCustomerInfo());
      loadOfferings();
    } catch (e) {
      lastError = '$e';
      debugPrint('PremiumService init error: $e');
    }
  }

  Future<void> loadOfferings() async {
    if (!configured) return;
    try {
      final offerings = await Purchases.getOfferings();
      offering = offerings.current;
      notifyListeners();
    } catch (e) {
      lastError = '$e';
      notifyListeners();
    }
  }

  void _apply(CustomerInfo info) {
    final ent = info.entitlements.active[entitlementId];
    isPremium = ent != null;
    activeProductId = ent?.productIdentifier;
    expiresAt = ent?.expirationDate == null ? null : DateTime.tryParse(ent!.expirationDate!);
    notifyListeners();
  }

  /// Trả về null nếu thành công hoặc người dùng hủy; trả về thông báo lỗi nếu thất bại.
  Future<String?> buy(Package package) async {
    if (!configured) return 'Purchases are not available right now.';
    busy = true;
    notifyListeners();
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      _apply(result.customerInfo);
      return null;
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) return null;
      return e.message ?? 'Purchase failed.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Khôi phục giao dịch đã mua (Apple bắt buộc phải có nút này).
  Future<String> restore() async {
    if (!configured) return 'Purchases are not available right now.';
    busy = true;
    notifyListeners();
    try {
      _apply(await Purchases.restorePurchases());
      return isPremium ? 'PRO restored.' : 'No previous purchases found.';
    } on PlatformException catch (e) {
      return e.message ?? 'Restore failed.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
