import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';

import '../services/app_state.dart';
import 'reader_screen.dart';

/// Bài viết đã lưu để đọc sau, đọc được cả khi không có mạng.
/// Trả về địa chỉ trang nếu người dùng chọn mở trang gốc.
class ReadingListScreen extends StatelessWidget {
  const ReadingListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = app.readingList;
    return WideScaffold(
      appBar: AppBar(title: const Text('Reading list')),
      body: items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.auto_stories_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Your Reading list is empty.\nOpen an article in Reader view and tap '
                    'the bookmark icon to save it. Saved articles work offline.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ]),
              ),
            )
          : ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final it = items[i];
                return Dismissible(
                  key: ValueKey(it.url),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Colors.red,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) => app.removeReading(it.url),
                  child: ListTile(
                    leading: const Icon(Icons.article_outlined),
                    title: Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${it.site} · ${it.minutes} min read'),
                    trailing: const Icon(Icons.offline_pin_outlined, size: 20),
                    onTap: () async {
                      final url = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(builder: (_) => ReaderScreen.fromSaved(it)),
                      );
                      if (url != null && context.mounted) Navigator.pop(context, url);
                    },
                  ),
                );
              },
            ),
    );
  }
}
