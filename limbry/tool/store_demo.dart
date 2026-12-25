// ignore_for_file: invalid_use_of_visible_for_testing_member
// App thật với cửa hàng giả lập, để tự tay bấm thử đủ kịch bản của 3 gói. Không nằm trong bản phát hành.
//   flutter run -t tool/store_demo.dart
// Nút tròn bên trái: gia hạn, hết hạn, hoàn tiền, duyệt mua.
import 'dart:async';

import 'package:limbry/game/life.dart';
import 'package:limbry/main.dart';
import 'package:limbry/services/app_store.dart';
import 'package:limbry/services/premium_service.dart';
import 'package:limbry/services/store_backend.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../test/sim_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final data = AppStore()..load(), life = LifeStore()..load();
  final store = SimStore();
  final asking = ValueNotifier<(SubPlan, Completer<StoreEventStatus>)?>(null);
  PlanPeriod? waiting;
  store.ask = (plan) async {
    final c = Completer<StoreEventStatus>();
    asking.value = (plan, c);
    final r = await c.future;
    asking.value = null;
    waiting = r == StoreEventStatus.pending ? plan.period : null;
    return r;
  };
  final p = PremiumService(backend: store)..init();
  runApp(Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(children: [
      LimbryApp(store: data, life: life, premium: p),
      ValueListenableBuilder(
        valueListenable: asking,
        builder: (_, a, _) => a == null
            ? const SizedBox()
            : _panel('SIM STORE: ${a.$1.period.name} ${a.$1.priceString}'
                '${a.$1.trialDays > 0 ? ' (free ${a.$1.trialDays} days)' : ''}', {
                'Sim Pay': () => a.$2.complete(StoreEventStatus.purchased),
                'Sim Cancel': () => a.$2.complete(StoreEventStatus.cancelled),
                'Sim Ask to Buy': () => a.$2.complete(StoreEventStatus.pending),
                'Sim Decline': () => a.$2.complete(StoreEventStatus.failed),
              }),
      ),
      ListenableBuilder(
        listenable: p,
        builder: (_, _) => Align(
          alignment: Alignment.bottomLeft,
          child: _panel('SIM: ${p.activeProductId?.split('.').last ?? 'free'} ${p.expiresAt?.toString().substring(0, 10) ?? ''}', {
            if (waiting != null) 'Sim Approve': () => store.grant(waiting!),
            if (p.isPremium) ...{
              'Sim Renew': store.renew,
              'Sim Refund': () {
                p.debugForgetGrant();
                store.refund();
              },
              'Sim Expire': () {
                p.debugForgetGrant();
                store.expire();
                p.refresh();
              },
            },
          }),
        ),
      ),
    ]),
  ));
}

Widget _panel(String title, Map<String, VoidCallback> actions) => Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: Material(
        type: MaterialType.canvas,
        color: const Color(0xFFFFF3C4),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            Wrap(children: [
              for (final e in actions.entries)
                TextButton(onPressed: e.value, child: Text(e.key, style: const TextStyle(color: Color(0xFF7A1F47)))),
            ]),
          ]),
        ),
      ),
    );
