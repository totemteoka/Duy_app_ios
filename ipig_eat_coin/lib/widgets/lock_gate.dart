import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/goal_store.dart';
import '../theme.dart';
import 'pig.dart';

/// Hỏi Face ID, vân tay hoặc mật mã của máy. null là máy không có cách khóa nào.
Future<bool?> confirmOwner(String reason) async {
  final auth = LocalAuthentication();
  try {
    if (!await auth.isDeviceSupported()) return null;
    return await auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
  } catch (e) {
    debugPrint('Auth: $e');
    return false;
  }
}

/// Che app khi khóa đang bật: lúc mới mở và mỗi lần quay lại từ nền.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child, this.confirm = confirmOwner});
  final Widget child;
  final Future<bool?> Function(String reason) confirm;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  late final AppLifecycleListener _life;
  late bool _locked = context.read<GoalStore>().lockOn;
  bool _asking = false, _away = false;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      // Che ngay khi rời app để ảnh trong danh sách app đang mở không lộ số tiền.
      onInactive: () => _set(away: true),
      onHide: () {
        if (!_asking && context.read<GoalStore>().lockOn) _set(locked: true);
      },
      onResume: () {
        _set(away: false);
        if (_locked) _unlock();
      },
    );
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  void _set({bool? locked, bool? away}) {
    if (!mounted) return;
    setState(() {
      _locked = locked ?? _locked;
      _away = away ?? _away;
    });
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await widget.confirm('Unlock iPig');
    _asking = false;
    // null: máy đã gỡ mật mã nên không còn gì để hỏi, đừng nhốt người dùng ở ngoài.
    if (ok != false) _set(locked: false);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cover = _locked || (_away && context.watch<GoalStore>().lockOn);
    return Stack(children: [
      ExcludeSemantics(excluding: cover, child: ExcludeFocus(excluding: cover, child: widget.child)),
      if (cover)
        Positioned.fill(
          child: Material(
            child: Container(
              decoration: const BoxDecoration(gradient: AppColors.header),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CustomPaint(size: const Size.square(170), painter: PigPainter(skin: PigSkin.of(0), blink: true)),
                  const SizedBox(height: 24),
                  if (_locked)
                    FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
                        icon: const Icon(Icons.lock_open),
                        label: const Text('Unlock'),
                        onPressed: _unlock),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
