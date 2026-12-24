import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'store_backend.dart';

/// Gói thuê bao PRO (Tuần / Tháng / Năm). App không bán mua đứt.
///
/// Mua trực tiếp qua App Store, không qua dịch vụ trung gian: không cần tài khoản
/// ngoài, không cần khóa API lúc build. Danh sách gói nằm ở [StoreBackend.productIds].
class PremiumService extends ChangeNotifier {
  // ignore: prefer_initializing_formals
  PremiumService({StoreBackend? backend}) : _backend = backend;

  /// Bật để thử giao diện Premium: flutter run --dart-define=FAKE_PREMIUM=true
  static const _fakePremiumFlag = bool.fromEnvironment('FAKE_PREMIUM');

  /// Bản chụp ảnh store tắt giả lập PRO khi mở màn paywall (xem tool/screenshots_test.dart).
  static bool fakeOverride = true;
  static bool get _fakePremium => _fakePremiumFlag && fakeOverride && !kReleaseMode;

  StoreBackend? _backend;
  StreamSubscription<StoreEvent>? _sub;
  AppLifecycleListener? _lifecycle;
  Timer? _expiryTimer;
  Completer<StoreEvent>? _buying;
  DateTime? _grantedAt;

  bool isPremium = false;
  bool busy = false;
  String? activeProductId;
  DateTime? expiresAt;
  List<SubPlan> plans = const [];
  String? lastError;

  /// Đang tải danh sách gói. Tải xong mà vẫn không có gói thì màn PRO báo lỗi + nút thử lại.
  bool loadingPlans = false;

  Future<void> init() async {
    if (_fakePremium) {
      isPremium = true;
      return;
    }
    try {
      final b = _backend ??= StoreBackend.forPlatform();
      if (b == null) return;
      // Nghe giao dịch sớm nhất có thể: gia hạn, Ask to Buy được duyệt, mua từ App Store...
      _sub = b.events.listen(_onEvent, onError: (Object e) => debugPrint('Store event: $e'));
      _lifecycle = AppLifecycleListener(onResume: refresh);
    } catch (e) {
      debugPrint('PremiumService init error: $e');
      return;
    }
    loadPlans();
    await refresh();
  }

  bool _disposed = false;

  /// Cửa hàng có thể trả lời sau khi dịch vụ đã đóng.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _lifecycle?.dispose();
    _expiryTimer?.cancel();
    super.dispose();
  }

  Future<void> loadPlans() async {
    final b = _backend;
    if (b == null || loadingPlans) return;
    loadingPlans = true;
    lastError = null;
    // Báo sau khung hình hiện tại, vì hàm này được gọi cả trong initState.
    Future.microtask(notifyListeners);
    try {
      final list = await b.plans().timeout(const Duration(seconds: 20));
      plans = [...list]..sort((x, y) => x.period.index.compareTo(y.period.index));
      if (plans.isEmpty) lastError = 'products_not_found';
    } on TimeoutException {
      lastError = 'timeout';
    } on StoreUnavailable {
      lastError = 'store_unavailable';
    } on IAPError catch (e) {
      lastError = e.code;
      debugPrint('Store plans error: ${e.message}');
    } on PlatformException catch (e) {
      lastError = e.code;
      debugPrint('Store plans error: $e');
    } catch (e) {
      lastError = 'unknown';
      debugPrint('Store plans error: $e');
    } finally {
      loadingPlans = false;
      notifyListeners();
    }
  }

  /// Hỏi lại cửa hàng xem còn gói nào hiệu lực. Lỗi thì giữ nguyên trạng thái cũ.
  Future<void> refresh() async {
    final b = _backend;
    if (b == null) return;
    try {
      final list = await b.entitlements().timeout(const Duration(seconds: 20));
      if (list.isEmpty) {
        // Ngay sau khi mua, danh sách quyền có thể chưa kịp cập nhật: đừng khóa nhầm.
        final g = _grantedAt;
        if (g != null && DateTime.now().difference(g) < const Duration(minutes: 1)) return;
        _set(null);
      } else {
        // Nhiều quyền cùng lúc (vừa đổi gói): lấy gói còn hạn lâu nhất.
        _set(list.reduce((x, y) {
          final a = x.expiresAt, c = y.expiresAt;
          if (a == null) return x;
          return c == null || c.isAfter(a) ? y : x;
        }));
      }
    } catch (e) {
      debugPrint('Store entitlements error: $e');
    }
  }

  @visibleForTesting
  void debugForgetGrant() => _grantedAt = null;

  void _set(StoreEntitlement? e) {
    if (_disposed) return;
    // Có hoặc mất gói thì quyền dùng thử cũng đổi: tải lại để không mời dùng thử lần hai.
    if (isPremium != (e != null) && plans.isNotEmpty) loadPlans();
    isPremium = e != null;
    activeProductId = e?.productId;
    expiresAt = e?.expiresAt;
    _expiryTimer?.cancel();
    final left = expiresAt?.difference(DateTime.now());
    if (left != null && !left.isNegative) {
      // App đang mở lúc gói hết hạn thì cũng phải kiểm tra lại.
      _expiryTimer = Timer(left + const Duration(seconds: 5), refresh);
    }
    notifyListeners();
  }

  void _onEvent(StoreEvent e) {
    final waiting = _buying;
    if (waiting != null && !waiting.isCompleted) {
      waiting.complete(e);
    } else if (e.status == StoreEventStatus.purchased) {
      // Giao dịch đến ngoài lúc bấm mua có thể là gia hạn nhưng cũng có thể là hoàn tiền,
      // nên hỏi lại quyền hiện có thay vì mở khóa luôn.
      refresh();
    }
  }

  /// Trả về null nếu thành công hoặc người dùng hủy; trả về thông báo nếu chưa mua được.
  Future<String?> buy(SubPlan plan) async {
    final b = _backend;
    if (b == null || plan.product == null) return 'Purchases are not available right now.';
    if (busy) return null;
    busy = true;
    notifyListeners();
    final done = _buying = Completer<StoreEvent>();
    try {
      await b.buy(plan);
      final e = await done.future.timeout(const Duration(minutes: 5));
      switch (e.status) {
        case StoreEventStatus.purchased:
          final ent = e.entitlement!;
          final exp = ent.expiresAt;
          if (exp == null || exp.isAfter(DateTime.now())) {
            _grantedAt = DateTime.now();
            _set(ent);
          } else {
            await refresh();
          }
          return null;
        case StoreEventStatus.cancelled:
          return null;
        case StoreEventStatus.pending:
          return 'Your purchase is waiting for approval. PRO unlocks once it is approved.';
        case StoreEventStatus.failed:
          return e.message?.isNotEmpty == true ? e.message : 'Purchase failed.';
      }
    } on TimeoutException {
      await refresh();
      return isPremium ? null : 'The store did not respond. Please try again.';
    } on PlatformException catch (e) {
      return e.message ?? 'Purchase failed.';
    } catch (e) {
      debugPrint('Purchase error: $e');
      return 'Purchase failed. Please try again.';
    } finally {
      _buying = null;
      busy = false;
      notifyListeners();
    }
  }

  /// Khôi phục giao dịch đã mua (Apple bắt buộc phải có nút này).
  Future<String> restore() async {
    final b = _backend;
    if (b == null) return 'Purchases are not available right now.';
    busy = true;
    notifyListeners();
    try {
      await b.sync(); // có thể hiện hộp đăng nhập Apple ID
      await refresh();
      return isPremium ? 'PRO restored.' : 'No previous purchases found.';
    } catch (e) {
      debugPrint('Restore error: $e');
      // Người dùng hủy đăng nhập vẫn có thể đang có quyền sẵn trên máy.
      await refresh();
      return isPremium ? 'PRO restored.' : 'Restore was not completed. Please try again.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
