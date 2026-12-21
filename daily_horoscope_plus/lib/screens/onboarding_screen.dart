import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/signs.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'profile_editor.dart';

/// Màn chào lần đầu: nhập tên và ngày sinh để biết cung. Có thể bỏ qua.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset('assets/images/app_icon.png', width: 110, height: 110),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Daily Horoscope Plus',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.gold, fontSize: 28, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                const Text(
                  'Your personal horoscope, love compatibility and lucky numbers, every day.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 15.5, height: 1.4),
                ),
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [for (final s in zodiacSigns) SignBadge(s, size: 44)],
                ),
                const SizedBox(height: 26),
                const ProfileForm(submitLabel: 'Get Started'),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => context.read<ProfileService>().saveProfile(name: ''),
                  child: const Text('Skip for now', style: TextStyle(color: AppColors.muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
