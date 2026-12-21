import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/premium_service.dart';
import '../theme.dart';

Future<void> openPaywall(BuildContext context, {String? reason}) => Navigator.push(
      context,
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(reason: reason)),
    );

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, this.reason, this.initialPlan});
  final String? reason;

  /// Gói chọn sẵn: weekly / monthly / annual (dùng khi chụp ảnh review).
  final String? initialPlan;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

/// Một gói thuê bao hiển thị trên màn PRO (lấy từ RevenueCat, hoặc dữ liệu demo).
class _Plan {
  const _Plan({
    required this.type,
    required this.price,
    required this.priceString,
    this.trialDays = 0,
    this.package,
  });

  final PackageType type;
  final double price;
  final String priceString;
  final int trialDays;
  final Package? package;

  bool get hasTrial => trialDays > 0;

  String get title => switch (type) {
        PackageType.weekly => 'Weekly',
        PackageType.monthly => 'Monthly',
        _ => 'Yearly',
      };

  String get unit => switch (type) {
        PackageType.weekly => 'week',
        PackageType.monthly => 'month',
        _ => 'year',
      };

  /// Giá quy ra một tuần, để tính % tiết kiệm.
  double get perWeek => switch (type) {
        PackageType.weekly => price,
        PackageType.monthly => price * 12 / 52,
        _ => price / 52,
      };

  static int _days(PeriodUnit u, int n) => switch (u) {
        PeriodUnit.day => n,
        PeriodUnit.week => n * 7,
        PeriodUnit.month => n * 30,
        PeriodUnit.year => n * 365,
        _ => n,
      };

  static _Plan? fromPackage(Package k) {
    const allowed = [PackageType.weekly, PackageType.monthly, PackageType.annual];
    if (!allowed.contains(k.packageType)) return null; // Chỉ bán thuê bao, không bán mua đứt.
    final p = k.storeProduct;
    var trial = 0;
    final intro = p.introductoryPrice;
    if (intro != null && intro.price == 0) {
      trial = _days(intro.periodUnit, intro.periodNumberOfUnits);
    } else {
      final free = p.defaultOption?.freePhase?.billingPeriod; // Google Play
      if (free != null) trial = _days(free.unit, free.value);
    }
    return _Plan(
      type: k.packageType,
      price: p.price,
      priceString: p.priceString,
      trialDays: trial,
      package: k,
    );
  }

  /// Dữ liệu mẫu để xem giao diện khi chưa nối RevenueCat (chỉ bản debug).
  static const demo = [
    _Plan(type: PackageType.weekly, price: 16.99, priceString: r'$16.99', trialDays: 3),
    _Plan(type: PackageType.monthly, price: 44.99, priceString: r'$44.99'),
    _Plan(type: PackageType.annual, price: 159.99, priceString: r'$159.99'),
  ];
}

class _PaywallScreenState extends State<PaywallScreen> {
  /// Xem thử màn PRO với giá mẫu: flutter run --dart-define=DEMO_PAYWALL=true
  static const _demo = bool.fromEnvironment('DEMO_PAYWALL') && !kReleaseMode;

  _Plan? _selected;

  static const _features = [
    (Icons.style, 'Unlimited tarot readings', 'Love, career, past-present-future and yes/no spreads'),
    (Icons.calendar_month, 'Tomorrow, weekly, monthly & yearly', 'See the bigger picture for all 12 signs'),
    (Icons.brightness_3, 'Your Moon sign & moon calendar', 'Rituals and the next 30 days of moon phases'),
    (Icons.event_available, 'Lucky Days calendar', 'The best days this month for love, work and money'),
    (Icons.favorite, 'Love+ and Career+', 'In-depth daily love, work and money readings'),
    (Icons.diversity_1, 'Full compatibility reports', 'Zodiac & Chinese zodiac matches explained in detail'),
    (Icons.pets, 'Chinese zodiac 2027 forecast', 'What the Year of the Fire Goat brings you'),
    (Icons.tag, 'Numerology deep dive', 'Your life path meaning, strengths and challenges'),
    (Icons.group_add, 'Unlimited loved ones', 'Follow the horoscopes of everyone you care about'),
  ];

  @override
  void initState() {
    super.initState();
    final p = context.read<PremiumService>();
    if (p.offering == null) p.loadOfferings();
  }

  List<_Plan> _plans(PremiumService p) {
    if (_demo) return _Plan.demo;
    final list = [
      for (final k in p.offering?.availablePackages ?? const <Package>[])
        if (_Plan.fromPackage(k) case final plan?) plan,
    ];
    int rank(_Plan k) => switch (k.type) {
          PackageType.weekly => 0,
          PackageType.monthly => 1,
          _ => 2,
        };
    list.sort((a, b) => rank(a).compareTo(rank(b)));
    return list;
  }

  /// % tiết kiệm so với gói tuần.
  int? _saving(_Plan k, List<_Plan> all) {
    final weekly = all.where((p) => p.type == PackageType.weekly).firstOrNull;
    if (weekly == null || k.type == PackageType.weekly || weekly.price <= 0) return null;
    final pct = ((1 - k.perWeek / weekly.perWeek) * 100).round();
    return pct >= 5 ? pct : null;
  }

  /// Dòng nói rõ sẽ bị trừ tiền thế nào (Apple yêu cầu giá phải rõ ràng nhất).
  String _billingLine(_Plan k) => k.hasTrial
      ? '${k.trialDays}-day free trial, then ${k.priceString} per ${k.unit}. '
          'Auto-renews until cancelled.'
      : '${k.priceString} per ${k.unit}. Auto-renews until cancelled.';

  Future<void> _buy(PremiumService p) async {
    final plan = _selected;
    if (plan == null) return;
    if (plan.package == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demo prices only – purchases are disabled.')));
      return;
    }
    final error = await p.buy(plan.package!);
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    } else if (p.isPremium) {
      Navigator.pop(context);
    }
  }

  Future<void> _restore(PremiumService p) async {
    final msg = await p.restore();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    if (p.isPremium) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PremiumService>();
    final plans = _plans(p);
    if (_selected == null || !plans.contains(_selected)) {
      // Mặc định chọn gói có dùng thử miễn phí.
      _selected = plans.where((k) => k.type.name == widget.initialPlan).firstOrNull ??
          plans.where((k) => k.hasTrial).firstOrNull ??
          plans.firstOrNull;
    }
    final sel = _selected;
    final canBuy = !p.isPremium && plans.isNotEmpty && sel != null;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.premium),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.asset('assets/images/app_icon.png', width: 76, height: 76),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Horoscope Plus PRO',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppColors.gold, fontSize: 28, fontWeight: FontWeight.bold),
                        ),
                        if (widget.reason != null) ...[
                          const SizedBox(height: 6),
                          Text(widget.reason!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70)),
                        ],
                        const SizedBox(height: 18),
                        if (p.isPremium)
                          const _Note('You are a PRO member. Thank you!')
                        else if (!p.configured && !_demo)
                          const _Note('Subscriptions are not available right now. Please try again later.')
                        else if (plans.isEmpty)
                          const Center(child: CircularProgressIndicator(color: Colors.white))
                        else
                          for (final k in plans) _planTile(k, _saving(k, plans)),
                        const SizedBox(height: 16),
                        for (final f in _features)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              Icon(f.$1, color: AppColors.gold, size: 22),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text.rich(TextSpan(children: [
                                  TextSpan(
                                      text: '${f.$2}  ',
                                      style: const TextStyle(
                                          color: Colors.white, fontWeight: FontWeight.w600)),
                                  TextSpan(
                                      text: f.$3,
                                      style: const TextStyle(color: Colors.white60, fontSize: 13)),
                                ])),
                              ),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (canBuy)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(children: [
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gold,
                            foregroundColor: Colors.black,
                          ),
                          onPressed: p.busy ? null : () => _buy(p),
                          child: p.busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : Text(sel.hasTrial ? 'Start Free Trial' : 'Subscribe',
                                  style: const TextStyle(
                                      fontSize: 17, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _billingLine(sel),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ]),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    'Payment is charged to your Apple ID account at confirmation of purchase, '
                    'or when the free trial ends. The subscription renews automatically at the '
                    'same price unless it is cancelled at least 24 hours before the end of the '
                    'current period. Manage or cancel anytime in your App Store account settings. '
                    'Any unused part of a free trial is forfeited when you buy a subscription.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _link('Restore Purchases', p.busy ? null : () => _restore(p)),
                  _link('Terms of Use', () => launchUrl(Uri.parse(AppConfig.termsUrl))),
                  _link('Privacy Policy',
                      () => launchUrl(Uri.parse(AppConfig.privacyPolicyUrl))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _planTile(_Plan k, int? saving) {
    final selected = identical(k, _selected);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _selected = k),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: selected ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.gold : Colors.white24,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? AppColors.gold : Colors.white54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(k.title,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      if (k.hasTrial) ...[const SizedBox(width: 8), _badge('${k.trialDays}-DAY FREE TRIAL')],
                      if (saving != null) ...[const SizedBox(width: 8), _badge('SAVE $saving%')],
                    ]),
                    if (k.hasTrial)
                      Text('Free for ${k.trialDays} days, then ${k.priceString} per ${k.unit}',
                          style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                  ],
                ),
              ),
              Text('${k.priceString} / ${k.unit}',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(5)),
        child: Text(text,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
      );

  Widget _link(String text, VoidCallback? onTap) => TextButton(
        onPressed: onTap,
        child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 16)),
      );
}
