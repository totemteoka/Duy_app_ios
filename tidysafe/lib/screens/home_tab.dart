import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../models/media.dart';
import '../services/cleaner_store.dart';
import '../services/device.dart';
import '../services/platform.dart';
import '../theme.dart';
import 'actions.dart';
import 'chats_screen.dart';
import 'pile_screen.dart';
import 'swipe_screen.dart';

/// Mời cho xem ảnh, dùng chung cho các tab cần thư viện ảnh.
class AccessNote extends StatelessWidget {
  const AccessNote({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CleanerStore>();
    final denied = s.access == Access.denied;
    return EmptyNote(
      icon: Icons.photo_library_outlined,
      title: denied ? 'Photos access is off' : 'See what is taking up space',
      text: denied
          ? 'Turn on Photos for TidySafe in Settings to find what you can clean up.'
          : 'TidySafe looks for duplicates, blurry shots and large videos. '
              'Everything happens on this device, and nothing is deleted without your OK.',
      action: denied ? 'Open Settings' : 'Continue',
      onAction: denied ? () => openAppSettings(context) : s.askAndScan,
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CleanerStore>();
    final review = s.reviewBytes;
    return RefreshIndicator(
      onRefresh: () async => s.access.ok && !s.scanning ? s.scan() : s.refreshDisk(),
      child: Narrow(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          _Storage(total: s.diskTotal, free: s.diskFree),
          const SizedBox(height: 12),
          if (!s.access.ok)
            const SizedBox(height: 380, child: AccessNote())
          else ...[
            if (s.access == Access.limited)
              Panel(
                padding: EdgeInsets.zero,
                child: ToolRow(
                    icon: Icons.visibility_outlined,
                    color: const Color(0xFFB45309),
                    title: 'Only some photos are shared',
                    subtitle: 'Tap to share more, so nothing is missed',
                    onTap: () async {
                      await s.device.choosePhotos();
                      await s.scan();
                    }),
              ),
            if (s.scanning)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Checking your photos',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                      value: s.progress == 0 ? null : s.progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
                  const SizedBox(height: 8),
                  const Text('The first check takes longest. Later ones only look at new photos.',
                      style: TextStyle(color: AppColors.muted)),
                ]),
              )
            else if (s.error != null)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s.error!, style: const TextStyle(color: AppColors.danger)),
                  const SizedBox(height: 10),
                  OutlinedButton(onPressed: s.scan, child: const Text('Try again')),
                ]),
              )
            else if (s.scanned)
              Panel(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(review > 0 ? sizeText(review) : 'All tidy',
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.ink)),
                      Text(
                          review > 0
                              ? 'worth reviewing in ${countText(s.all.length)} photos and videos'
                              : 'Nothing to clean in ${countText(s.all.length)} photos and videos',
                          style: const TextStyle(color: AppColors.muted)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                      icon: const Icon(Icons.swipe_outlined),
                      label: const Text('Swipe'),
                      onPressed: () => push(context, const MonthsScreen())),
                ]),
              ),
            if (s.scanned)
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  // iPhone chỉ nhận ra ảnh chat khi app chat có album riêng; không có thì đừng nói là đã tìm.
                  if (Phone.android || s.chats.isNotEmpty) _chats(context, s.chats),
                  for (final p in Pile.values)
                    ToolRow(
                      icon: p.icon,
                      color: p.color,
                      title: p.title,
                      subtitle: (s.piles[p] ?? []).isEmpty
                          ? 'Nothing found'
                          : '${plural(s.piles[p]!.length, p.grouped ? 'extra copy' : 'item').replaceAll('copys', 'copies')}'
                              ' · ${sizeText(s.bytesOf(p))}',
                      onTap: (s.piles[p] ?? []).isEmpty ? null : () => push(context, PileScreen(pile: p)),
                    ),
                ]),
              ),
          ],
        ]),
      ),
    );
  }
}

Widget _chats(BuildContext context, List<Media> list) => ToolRow(
      icon: Icons.forum_outlined,
      color: const Color(0xFF15803D),
      title: 'Chat photos and videos',
      subtitle: list.isEmpty
          ? 'Nothing found'
          : '${plural(list.length, 'item')} · ${sizeText(list.fold(0, (n, m) => n + m.bytes))}',
      onTap: list.isEmpty ? null : () => push(context, const ChatsScreen()),
    );

class _Storage extends StatelessWidget {
  const _Storage({required this.total, required this.free});
  final int total, free;

  @override
  Widget build(BuildContext context) {
    final used = total > 0 ? (1 - free / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: AppColors.header, borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        SizedBox(
          width: 92,
          height: 92,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
                value: used, strokeWidth: 10, strokeCap: StrokeCap.round, color: AppColors.mint, backgroundColor: Colors.white24),
            Center(
                child: Text('${(used * 100).round()}%',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
          ]),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(total > 0 ? '${sizeText(free)} free' : 'Storage',
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(total > 0 ? '${sizeText(total - free)} of ${sizeText(total)} used' : 'Checking…',
                style: const TextStyle(color: Colors.white, fontSize: 15)),
          ]),
        ),
      ]),
    );
  }
}
