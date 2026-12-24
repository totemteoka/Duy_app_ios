import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

enum PlanPeriod { weekly, monthly, yearly }

/// Thiết bị không mua hàng được (bị giới hạn, hoặc không có cửa hàng).
class StoreUnavailable implements Exception {}

/// Một gói thuê bao đang bán trên cửa hàng.
class SubPlan {
  const SubPlan({
    required this.id,
    required this.period,
    required this.price,
    required this.priceString,
    this.trialDays = 0,
    this.product,
  });

  final String id;
  final PlanPeriod period;
  final double price;
  final String priceString;

  /// Số ngày dùng thử mà *người dùng này* còn được hưởng (0 nếu đã dùng rồi).
  final int trialDays;

  /// Sản phẩm gốc của cửa hàng; null với dữ liệu mẫu.
  final ProductDetails? product;
}

/// Quyền PRO đang có hiệu lực.
class StoreEntitlement {
  const StoreEntitlement(this.productId, this.expiresAt);
  final String productId;
  final DateTime? expiresAt; // Google Play không cho biết ngày hết hạn trên máy
}

enum StoreEventStatus { purchased, pending, cancelled, failed }

class StoreEvent {
  const StoreEvent(this.status, {this.entitlement, this.message});
  final StoreEventStatus status;
  final StoreEntitlement? entitlement;
  final String? message;
}

/// Lớp mỏng nói chuyện với App Store / Google Play. Tách riêng để thử được logic
/// mua gói mà không cần cửa hàng thật.
abstract class StoreBackend {
  /// Product ID phải trùng từng ký tự với App Store Connect.
  static const productIds = {
    'com.nicepeople.voicechanger.pro.weekly': PlanPeriod.weekly,
    'com.nicepeople.voicechanger.pro.monthly': PlanPeriod.monthly,
    'com.nicepeople.voicechanger.pro.yearly': PlanPeriod.yearly,
  };

  static StoreBackend? forPlatform() {
    if (Platform.isIOS) return AppleBackend();
    if (Platform.isAndroid) return GoogleBackend();
    return null;
  }

  Stream<StoreEvent> get events;
  Future<List<SubPlan>> plans();
  Future<List<StoreEntitlement>> entitlements();

  /// Mở bảng thanh toán. Kết quả mua đến qua [events].
  Future<void> buy(SubPlan plan);

  /// Đồng bộ lại với tài khoản cửa hàng (nút Restore Purchases).
  Future<void> sync();
}

/// Phần chung: nhận giao dịch, xác nhận với cửa hàng rồi báo lên trên.
abstract class _PluginBackend implements StoreBackend {
  final InAppPurchase _iap = InAppPurchase.instance;

  @override
  late final Stream<StoreEvent> events = _iap.purchaseStream
      .asyncExpand((list) => Stream.fromIterable(list))
      .asyncMap(_convert)
      .asBroadcastStream();

  DateTime? _expiry(PurchaseDetails p) => null;

  Future<StoreEvent> _convert(PurchaseDetails p) async {
    // Phải xác nhận mọi giao dịch: Apple sẽ gửi lại mãi, còn Google tự hoàn tiền sau 3 ngày.
    if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
      try {
        await _iap.completePurchase(p);
      } catch (_) {
        // Chưa xác nhận được (mất mạng) thì lần mở app sau cửa hàng gửi lại.
      }
    }
    return switch (p.status) {
      PurchaseStatus.purchased || PurchaseStatus.restored => StoreEvent(
          StoreEventStatus.purchased,
          entitlement: StoreEntitlement(p.productID, _expiry(p))),
      PurchaseStatus.pending => const StoreEvent(StoreEventStatus.pending),
      PurchaseStatus.canceled => const StoreEvent(StoreEventStatus.cancelled),
      PurchaseStatus.error => StoreEvent(StoreEventStatus.failed, message: p.error?.message),
    };
  }

  Future<List<ProductDetails>> _query() async {
    // Máy không mua được (bị chặn trong Thời gian sử dụng, không có Google Play...) thì báo ngay.
    final ok = await _iap.isAvailable().timeout(const Duration(seconds: 8), onTimeout: () => false);
    if (!ok) throw StoreUnavailable();
    final r = await _iap.queryProductDetails(StoreBackend.productIds.keys.toSet());
    if (r.productDetails.isEmpty && r.error != null) throw r.error!;
    return r.productDetails;
  }
}

/// App Store (StoreKit 2). Apple tự xác minh chữ ký giao dịch ngay trên máy.
class AppleBackend extends _PluginBackend {
  static DateTime? _ms(String? v) {
    final n = int.tryParse(v ?? '');
    return n == null ? null : DateTime.fromMillisecondsSinceEpoch(n);
  }

  @override
  DateTime? _expiry(PurchaseDetails p) =>
      p is SK2PurchaseDetails ? _ms(p.expirationDate) : null;

  @override
  Future<List<SubPlan>> plans() async {
    final out = <SubPlan>[];
    for (final p in await _query()) {
      final period = StoreBackend.productIds[p.id];
      if (period == null || p is! AppStoreProduct2Details) continue;
      var trial = 0;
      // Thư viện gộp cả ưu đãi giới thiệu vào danh sách promotionalOffers.
      for (final o in p.sk2Product.subscription?.promotionalOffers ?? const <SK2SubscriptionOffer>[]) {
        if (o.type == SK2SubscriptionOfferType.introductory &&
            o.paymentMode == SK2SubscriptionOfferPaymentMode.freeTrial) {
          trial = o.periodCount * o.period.value * _unitDays(o.period.unit);
        }
      }
      if (trial > 0) {
        // Người đã dùng thử rồi thì không được quảng cáo "3-day free trial" nữa.
        try {
          if (!await SK2Product.isIntroductoryOfferEligible(p.id)) trial = 0;
        } catch (_) {
          trial = 0;
        }
      }
      out.add(SubPlan(
          id: p.id,
          period: period,
          price: p.rawPrice,
          priceString: p.price,
          trialDays: trial,
          product: p));
    }
    return out;
  }

  static int _unitDays(SK2SubscriptionPeriodUnit u) => switch (u) {
        SK2SubscriptionPeriodUnit.day => 1,
        SK2SubscriptionPeriodUnit.week => 7,
        SK2SubscriptionPeriodUnit.month => 30,
        SK2SubscriptionPeriodUnit.year => 365,
      };

  /// currentEntitlements đã loại gói hết hạn và gói bị hoàn tiền, đọc được cả khi mất mạng.
  @override
  Future<List<StoreEntitlement>> entitlements() async => [
        for (final t in await SK2Transaction.currentEntitlements())
          if (StoreBackend.productIds.containsKey(t.productId))
            StoreEntitlement(t.productId, _ms(t.expirationDate)),
      ];

  @override
  Future<void> buy(SubPlan plan) async {
    // Còn giao dịch cũ chưa xác nhận thì thư viện từ chối mua lại cùng gói.
    for (final t in await SK2Transaction.unfinishedTransactions()) {
      await SK2Transaction.finish(int.parse(t.id));
    }
    await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: plan.product!));
  }

  @override
  Future<void> sync() => AppStore().sync();
}

/// Google Play. Dành cho bản Android sau này, chưa thử với gói thật.
class GoogleBackend extends _PluginBackend {
  static int _isoDays(String iso) {
    final m = RegExp(r'^P(?:(\d+)Y)?(?:(\d+)M)?(?:(\d+)W)?(?:(\d+)D)?$').firstMatch(iso);
    if (m == null) return 0;
    int g(int i) => int.parse(m.group(i) ?? '0');
    return g(1) * 365 + g(2) * 30 + g(3) * 7 + g(4);
  }

  @override
  Future<List<SubPlan>> plans() async {
    final best = <String, SubPlan>{};
    for (final p in await _query()) {
      final period = StoreBackend.productIds[p.id];
      if (period == null || p is! GooglePlayProductDetails || p.subscriptionIndex == null) continue;
      // Google trả mỗi ưu đãi thành một dòng; giá thật nằm ở chặng cuối cùng.
      final phases =
          p.productDetails.subscriptionOfferDetails![p.subscriptionIndex!].pricingPhases;
      final PricingPhaseWrapper full = phases.last;
      final free = phases.first.priceAmountMicros == 0 ? _isoDays(phases.first.billingPeriod) : 0;
      final plan = SubPlan(
          id: p.id,
          period: period,
          price: full.priceAmountMicros / 1000000,
          priceString: full.formattedPrice,
          trialDays: free,
          product: p);
      final old = best[p.id];
      if (old == null || plan.trialDays > old.trialDays) best[p.id] = plan;
    }
    return best.values.toList();
  }

  @override
  Future<List<StoreEntitlement>> entitlements() async {
    final add = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final r = await add.queryPastPurchases();
    if (r.error != null) throw r.error!;
    return [
      for (final p in r.pastPurchases)
        if (StoreBackend.productIds.containsKey(p.productID) &&
            p.billingClientPurchase.purchaseState == PurchaseStateWrapper.purchased)
          StoreEntitlement(p.productID, null),
    ];
  }

  @override
  Future<void> buy(SubPlan plan) async {
    final p = plan.product! as GooglePlayProductDetails;
    final ok = await _iap.buyNonConsumable(
        purchaseParam: GooglePlayPurchaseParam(productDetails: p, offerToken: p.offerToken));
    if (!ok) throw Exception('Google Play could not open the purchase screen.');
  }

  @override
  Future<void> sync() async {}
}
