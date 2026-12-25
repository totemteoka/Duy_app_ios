import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/premium_service.dart';
import '../services/store_backend.dart';
import '../theme.dart';

Future<void> openPaywall(BuildContext context, {String? reason}) => Navigator.push(
      context,
      MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) =>
              AnnotatedRegion(value: SystemUiOverlayStyle.light, child: PaywallScreen(reason: reason))),
    );

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, this.reason, this.initialPlan});
  final String? reason;

  /// Gói chọn sẵn: weekly / monthly / annual (dùng khi chụp ảnh review).
  final String? initialPlan;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

extension on SubPlan {
  bool get hasTrial => trialDays > 0;

  String get title => switch (period) {
        PlanPeriod.weekly => 'Weekly',
        PlanPeriod.monthly => 'Monthly',
        PlanPeriod.yearly => 'Yearly',
      };

  String get unit => switch (period) {
        PlanPeriod.weekly => 'week',
        PlanPeriod.monthly => 'month',
        PlanPeriod.yearly => 'year',
      };

  /// Giá quy ra một tuần, để tính % tiết kiệm.
  double get perWeek => switch (period) {
        PlanPeriod.weekly => price,
        PlanPeriod.monthly => price * 12 / 52,
        PlanPeriod.yearly => price / 52,
      };
}

/// Dữ liệu mẫu để xem giao diện khi không có cửa hàng (chỉ bản debug).
const _demoPlans = [
  SubPlan(
      id: 'w', period: PlanPeriod.weekly, price: 16.99, priceString: r'$16.99', trialDays: 3),
  SubPlan(id: 'm', period: PlanPeriod.monthly, price: 44.99, priceString: r'$44.99'),
  SubPlan(id: 'y', period: PlanPeriod.yearly, price: 159.99, priceString: r'$159.99'),
];

class _PaywallScreenState extends State<PaywallScreen> {
  /// Xem thử màn PRO với giá mẫu: flutter run --dart-define=DEMO_PAYWALL=true
  static const _demo = bool.fromEnvironment('DEMO_PAYWALL') && !kReleaseMode;

  SubPlan? _selected;

  static const _features = [
    (Icons.accessibility_new, 'Longer Body today', '20 and 30 minute sessions made for each day'),
    (Icons.event_available_outlined, 'All 4-week plans', 'Home strength, fat loss, work and couple plans'),
    (Icons.fitness_center, 'Every workout', 'Legs, upper body, core, intervals and more'),
    (Icons.tune, 'Build your own', 'Mix any moves, times and rounds'),
    (Icons.restaurant_outlined, 'Weekly menu', 'Seven days of meals with a shopping list'),
    (Icons.sports_soccer, 'Beginner sport plans', 'Four weeks for each of 25 sports'),
    (Icons.work_outline, 'Every Life Up career', 'Nurse, builder, chef, coach and dancer'),
  ];

  @override
  void initState() {
    super.initState();
    final p = context.read<PremiumService>();
    if (p.plans.isEmpty) p.loadPlans();
  }

  List<SubPlan> _plans(PremiumService p) => _demo ? _demoPlans : p.plans;

  /// % tiết kiệm so với gói tuần.
  int? _saving(SubPlan k, List<SubPlan> all) {
    final weekly = all.where((p) => p.period == PlanPeriod.weekly).firstOrNull;
    if (weekly == null || k.period == PlanPeriod.weekly || weekly.price <= 0) return null;
    final pct = ((1 - k.perWeek / weekly.perWeek) * 100).round();
    return pct >= 5 ? pct : null;
  }

  /// Dòng nói rõ sẽ bị trừ tiền thế nào (Apple yêu cầu giá phải rõ ràng nhất).
  String _billingLine(SubPlan k) => k.hasTrial
      ? '${k.trialDays}-day free trial, then ${k.priceString} per ${k.unit}. '
          'Auto-renews until cancelled.'
      : '${k.priceString} per ${k.unit}. Auto-renews until cancelled.';

  Future<void> _buy(PremiumService p) async {
    final plan = _selected;
    if (plan == null) return;
    if (plan.product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demo prices only – purchases are disabled.')));
      return;
    }
    final error = await p.buy(plan);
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
    // So theo loại gói: danh sách được tạo lại mỗi lần build nên không so theo đối tượng được.
    // Mặc định chọn gói có dùng thử miễn phí.
    final initial = widget.initialPlan == 'annual' ? 'yearly' : widget.initialPlan;
    _selected = plans.where((k) => k.period == _selected?.period).firstOrNull ??
        plans.where((k) => k.period.name == initial).firstOrNull ??
        plans.where((k) => k.hasTrial).firstOrNull ??
        plans.firstOrNull;
    final sel = _selected;
    final canBuy = !p.isPremium && plans.isNotEmpty && sel != null;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.header),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: Colors.white),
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
                        Center(child: Image.asset('assets/images/logo.png', width: 84, excludeFromSemantics: true)),
                        const SizedBox(height: 12),
                        const Text(
                          'Limbry PRO',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppColors.gold, fontSize: 28, fontWeight: FontWeight.bold),
                        ),
                        if (widget.reason != null) ...[
                          const SizedBox(height: 6),
                          Text(widget.reason!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white)),
                        ],
                        const SizedBox(height: 18),
                        if (p.isPremium)
                          const _Note('You are a PRO member. Thank you!')
                        else if (plans.isEmpty && p.loadingPlans)
                          const Center(child: CircularProgressIndicator(color: Colors.white))
                        else if (plans.isEmpty) ...[
                          _Note(p.lastError == 'store_unavailable'
                              ? (defaultTargetPlatform == TargetPlatform.iOS
                                  ? 'Purchases are turned off on this device. Check Screen Time › '
                                      'Content & Privacy Restrictions › iTunes & App Store Purchases.'
                                  : 'Google Play purchases are not available on this device.')
                              : 'Could not load subscription plans. '
                                  'Please check your connection and try again.'),
                          Center(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54)),
                              onPressed: p.loadPlans,
                              child: const Text('Try Again'),
                            ),
                          ),
                          if (p.lastError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('Code: ${p.lastError}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
                            ),
                        ]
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
                                      style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                                ])),
                              ),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              // Chữ rất to trên máy nhỏ thì phần này cuộn được thay vì tràn khỏi màn.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .55),
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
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
                                      fontSize: 18, fontWeight: FontWeight.bold)),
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
                    'Payment is charged to your ${AppConfig.android ? 'Google Play' : 'Apple ID'} account at confirmation of purchase, '
                    'or when the free trial ends. The subscription renews automatically at the '
                    'same price unless it is cancelled at least 24 hours before the end of the '
                    'current period. Manage or cancel anytime in your ${AppConfig.android ? 'Google Play' : 'App Store'} account settings. '
                    'Any unused part of a free trial is forfeited when you buy a subscription.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  _link('Restore Purchases', p.busy ? null : () => _restore(p)),
                  _link('Terms of Use', () => launchUrl(Uri.parse(AppConfig.termsUrl))),
                  if (AppConfig.privacyPolicyUrl.isNotEmpty)
                    _link('Privacy Policy',
                      () => launchUrl(Uri.parse(AppConfig.privacyPolicyUrl))),
                ],
              ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _planTile(SubPlan k, int? saving) {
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
                    Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(k.title,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                      if (k.hasTrial) _badge('${k.trialDays}-DAY FREE TRIAL'),
                      if (saving != null) _badge('SAVE $saving%'),
                    ]),
                    if (k.hasTrial)
                      Text('Free for ${k.trialDays} days, then ${k.priceString} per ${k.unit}',
                          style: const TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .4),
                child: Text('${k.priceString} / ${k.unit}',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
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
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black)),
      );

  Widget _link(String text, VoidCallback? onTap) => TextButton(
        onPressed: onTap,
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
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
            style: const TextStyle(color: Colors.white, fontSize: 17)),
      );
}

/// Nhãn PRO nhỏ đặt cạnh tính năng trả phí.
class ProBadge extends StatelessWidget {
  const ProBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(6)),
        child: const Text('PRO',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
      );
}
