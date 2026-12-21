import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../services/lock_service.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import '../widgets/pattern_lock.dart';

/// Màn hình mở khóa, hiện mỗi khi mở app hoặc quay lại từ nền.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _error = false;
  int _fails = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  Future<void> _tryBiometric() async {
    final premium = context.read<PremiumService>().isPremium;
    if (!premium) return;
    await context.read<LockService>().tryBiometricUnlock();
  }

  void _onPattern(List<int> p) {
    final ok = context.read<LockService>().tryUnlock(p);
    if (!ok) {
      setState(() {
        _error = true;
        _fails++;
      });
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _error = false);
      });
    }
  }

  Future<void> _forgot() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forgot your pattern?'),
        content: const Text(
          'To protect your privacy, the only way to reset the pattern is to erase all app data: '
          'bookmarks, history, cookies and the pattern itself. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Erase all', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final appState = context.read<AppState>();
    final lock = context.read<LockService>();
    await clearWebsiteData();
    await appState.eraseAll();
    await lock.disable();
  }

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<LockService>();
    final premium = context.watch<PremiumService>().isPremium;
    return Material(
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.shieldGradient),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.asset('assets/images/app_icon.png', width: 88, height: 88),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _error ? 'Wrong pattern, try again' : 'Draw pattern to unlock',
                      style: TextStyle(
                        color: _error ? Colors.redAccent : Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 32),
                    PatternLock(onCompleted: _onPattern, showError: _error),
                    const SizedBox(height: 24),
                    if (premium && lock.biometricEnabled && lock.biometricAvailable)
                      TextButton.icon(
                        onPressed: _tryBiometric,
                        icon: const Icon(Icons.fingerprint, color: Colors.white),
                        label: const Text('Use Face ID / Touch ID',
                            style: TextStyle(color: Colors.white)),
                      ),
                    if (_fails >= 3)
                      TextButton(
                        onPressed: _forgot,
                        child: const Text('Forgot pattern?',
                            style: TextStyle(color: Colors.white70)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Màn hình đặt mẫu mới: vẽ 2 lần giống nhau, tối thiểu 4 điểm.
class SetPatternScreen extends StatefulWidget {
  const SetPatternScreen({super.key});

  @override
  State<SetPatternScreen> createState() => _SetPatternScreenState();
}

class _SetPatternScreenState extends State<SetPatternScreen> {
  List<int>? _first;
  String _message = 'Draw a new pattern (at least 4 dots)';
  bool _error = false;

  Future<void> _onPattern(List<int> p) async {
    if (_first == null) {
      if (p.length < 4) {
        setState(() {
          _message = 'Connect at least 4 dots';
          _error = true;
        });
        return;
      }
      setState(() {
        _first = p;
        _message = 'Draw the pattern again to confirm';
        _error = false;
      });
      return;
    }
    if (_first!.join() == p.join()) {
      await context.read<LockService>().setPattern(p);
      if (mounted) Navigator.pop(context, true);
    } else {
      setState(() {
        _first = null;
        _message = 'Patterns don\'t match. Start over';
        _error = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Set pattern')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.shieldGradient),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _error ? Colors.redAccent : Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 32),
                    PatternLock(onCompleted: _onPattern, showError: _error),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Xóa cookie, cache và dữ liệu web của mọi trang.
Future<void> clearWebsiteData() async {
  await WebViewCookieManager().clearCookies();
  final c = WebViewController();
  await c.clearCache();
  await c.clearLocalStorage();
}
