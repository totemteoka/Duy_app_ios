import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';
import 'package:share_plus/share_plus.dart';

import '../services/download_service.dart';
import '../services/lock_service.dart';

/// Danh sách file đang tải và đã tải.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<DownloadService>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final dl = context.watch<DownloadService>();
    final empty = dl.active.isEmpty && dl.files.isEmpty;
    return WideScaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: empty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.download_for_offline_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'No downloads yet.\nTap a link to a file (PDF, ZIP, MP3, MP4…) '
                    'or long-press any link and choose "Download link".',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ]),
              ),
            )
          : ListView(children: [
              for (final t in dl.active) _taskTile(dl, t),
              if (dl.files.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text('${dl.files.length} files · ${formatBytes(dl.usedBytes)}',
                      style: Theme.of(context).textTheme.labelLarge),
                ),
              for (final f in dl.files) _fileTile(dl, f),
            ]),
    );
  }

  Widget _taskTile(DownloadService dl, DownloadTask t) {
    final failed = t.status == DownloadStatus.failed;
    return ListTile(
      leading: Icon(failed ? Icons.error_outline : Icons.downloading,
          color: failed ? Colors.redAccent : null),
      title: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: failed
          ? Text(t.error ?? 'Download failed')
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 6),
              LinearProgressIndicator(value: t.progress),
              const SizedBox(height: 4),
              Text(t.total > 0
                  ? '${formatBytes(t.received)} of ${formatBytes(t.total)}'
                  : formatBytes(t.received)),
            ]),
      trailing: IconButton(
        tooltip: failed ? 'Dismiss' : 'Cancel',
        icon: const Icon(Icons.close),
        onPressed: () => failed ? dl.dismiss(t) : dl.cancel(t),
      ),
    );
  }

  Widget _fileTile(DownloadService dl, DownloadedFile f) {
    return ListTile(
      leading: Icon(_iconFor(f.name)),
      title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${formatBytes(f.size)} · ${_date(f.modified)}'),
      onTap: () => _open(f),
      trailing: PopupMenuButton<String>(
        onSelected: (v) async {
          if (v == 'share') {
            await context.read<LockService>().withoutAutoLock(() =>
                SharePlus.instance.share(ShareParams(files: [XFile(f.file.path)])));
          } else if (v == 'delete') {
            await dl.delete(f);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'share', child: Text('Share')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }

  Future<void> _open(DownloadedFile f) async {
    final messenger = ScaffoldMessenger.of(context);
    final res = await context
        .read<LockService>()
        .withoutAutoLock(() => OpenFilex.open(f.file.path));
    if (res.type != ResultType.done) {
      messenger.showSnackBar(
          const SnackBar(content: Text('No app found to open this file. Try Share instead.')));
    }
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static IconData _iconFor(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (ext == 'pdf') return Icons.picture_as_pdf_outlined;
    if (['mp3', 'm4a', 'wav', 'flac', 'aac', 'ogg'].contains(ext)) return Icons.audio_file_outlined;
    if (['mp4', 'mov', 'm4v', 'avi', 'mkv', 'webm'].contains(ext)) return Icons.video_file_outlined;
    if (['zip', 'rar', '7z', 'gz', 'tar'].contains(ext)) return Icons.folder_zip_outlined;
    if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'].contains(ext)) return Icons.image_outlined;
    return Icons.insert_drive_file_outlined;
  }
}
