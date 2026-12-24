import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../services/device.dart';
import '../services/history_store.dart';
import '../services/platform.dart';
import '../services/premium_service.dart';
import '../theme.dart';
import 'paywall_screen.dart';

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => screen));

Future<void> openLink(BuildContext context, String url) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) toast(context, 'Could not open $url');
}

/// Mở trang của app trong Cài đặt để bật lại quyền.
Future<void> openAppSettings(BuildContext context) =>
    Phone.android ? PhoneDevice.openSettings() : openLink(context, 'app-settings:');

/// Hỏi xem được làm bao nhiêu trong số [want]. 0 là dừng (người dùng hủy hoặc đã hết lượt).
Future<int> allowance(BuildContext context, FreeUse use, int want, String thing) async {
  if (context.read<PremiumService>().isPremium) return want;
  final left = context.read<HistoryStore>().left(use);
  if (want <= left) return want;
  if (left == 0) {
    await openPaywall(context,
        reason: 'You have used today\'s free ${plural(use.perDay, thing)}. Go PRO for no limits, or come back tomorrow.');
    return 0;
  }
  final pick = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('${plural(left, thing)} left today'),
      content: Text('You picked ${plural(want, thing)}. The free version handles ${use.perDay} a day.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Do the first $left')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Get PRO')),
      ],
    ),
  );
  if (pick == null) return 0;
  if (!pick) return left;
  if (!context.mounted) return 0;
  await openPaywall(context);
  return context.mounted && context.read<PremiumService>().isPremium ? want : 0;
}

/// Tính lượt miễn phí sau khi việc đã xong. PRO thì không cần đếm.
Future<void> spend(BuildContext context, FreeUse use, int n) async {
  if (!context.read<PremiumService>().isPremium) await context.read<HistoryStore>().use(use, n);
}

/// Xóa ảnh có kiểm tra lượt. Trả về các mục đã xóa.
Future<List<Media>> deleteMedia(BuildContext context, List<Media> items) async {
  if (items.isEmpty) return const [];
  final store = context.read<CleanerStore>();
  final n = await allowance(context, FreeUse.photos, items.length, 'deletion');
  if (n == 0 || !context.mounted) return const [];
  final list = items.take(n).toList();
  final bytes = list.fold(0, (s, m) => s + m.bytes);
  try {
    if (!await store.delete(list)) return const [];
  } catch (e) {
    if (context.mounted) toast(context, errorText(e));
    return const [];
  }
  if (!context.mounted) return list;
  await spend(context, FreeUse.photos, list.length);
  if (!context.mounted) return list;
  toast(context,
      'Deleted ${plural(list.length, 'item')} (${sizeText(bytes)}).${Phone.afterDelete}');
  return list;
}
