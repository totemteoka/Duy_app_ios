import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../widgets/adaptive.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/lock_service.dart';
import '../utils/bookmark_import.dart';

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key, this.folder = ''});

  /// Thư mục đang xem; rỗng = ngoài cùng.
  final String folder;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final root = folder.isEmpty;
    final items = app.bookmarks.where((b) => b.folder == folder).toList();
    final folders = root ? app.folders : const <String>[];
    return WideScaffold(
      appBar: AppBar(
        title: Text(root ? 'Bookmarks' : folder),
        actions: [
          if (root)
            PopupMenuButton<String>(
              onSelected: (v) {
                switch (v) {
                  case 'folder':
                    _newFolder(context);
                  case 'import':
                    importBookmarksFromFile(context);
                  case 'export':
                    exportBookmarks(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'folder',
                    child: ListTile(leading: Icon(Icons.create_new_folder_outlined), title: Text('New folder'))),
                PopupMenuItem(
                    value: 'import',
                    child: ListTile(leading: Icon(Icons.file_download_outlined), title: Text('Import bookmarks'))),
                PopupMenuItem(
                    value: 'export',
                    child: ListTile(leading: Icon(Icons.file_upload_outlined), title: Text('Export bookmarks'))),
              ],
            ),
        ],
      ),
      body: items.isEmpty && folders.isEmpty
          ? _Empty(
              icon: root ? Icons.favorite_border : Icons.folder_open,
              text: root
                  ? 'No bookmarks yet.\nTap ♥ on any page to save it here,\n'
                      'or import bookmarks from another browser.'
                  : 'This folder is empty.\nLong-press a bookmark and choose "Move to folder".',
            )
          : ListView(
              children: [
                for (final f in folders)
                  ListTile(
                    leading: const Icon(Icons.folder, color: Colors.amber),
                    title: Text(f),
                    subtitle: Text('${app.bookmarks.where((b) => b.folder == f).length} bookmarks'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final url = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(builder: (_) => BookmarksScreen(folder: f)),
                      );
                      if (url != null && context.mounted) Navigator.pop(context, url);
                    },
                    onLongPress: () => _folderMenu(context, f),
                  ),
                if (folders.isNotEmpty && items.isNotEmpty) const Divider(height: 1),
                for (final b in items)
                  Dismissible(
                    key: ValueKey(b.url),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: Colors.red,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (_) => app.removeBookmark(b.url),
                    child: ListTile(
                      leading: const Icon(Icons.bookmark, color: Colors.redAccent),
                      title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(b.url, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.pop(context, b.url),
                      onLongPress: () => _bookmarkMenu(context, b),
                    ),
                  ),
              ],
            ),
    );
  }

  void _bookmarkMenu(BuildContext context, Bookmark b) {
    final app = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(b.url, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Edit'),
            onTap: () {
              Navigator.pop(ctx);
              _edit(context, b);
            },
          ),
          ListTile(
            leading: const Icon(Icons.drive_file_move_outline),
            title: const Text('Move to folder'),
            onTap: () {
              Navigator.pop(ctx);
              _move(context, b);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Delete'),
            onTap: () {
              Navigator.pop(ctx);
              app.removeBookmark(b.url);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _move(BuildContext context, Bookmark b) async {
    final app = context.read<AppState>();
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Move to folder'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const ListTile(leading: Icon(Icons.bookmarks_outlined), title: Text('Bookmarks (top level)')),
          ),
          for (final f in app.folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f),
              child: ListTile(leading: const Icon(Icons.folder, color: Colors.amber), title: Text(f)),
            ),
          SimpleDialogOption(
            onPressed: () async {
              final name = await _askName(ctx, 'New folder', '');
              if (name != null && ctx.mounted) {
                await app.addFolder(name);
                if (ctx.mounted) Navigator.pop(ctx, name);
              }
            },
            child: const ListTile(leading: Icon(Icons.create_new_folder_outlined), title: Text('New folder…')),
          ),
        ],
      ),
    );
    if (target != null) await app.moveBookmark(b, target);
  }

  Future<void> _newFolder(BuildContext context) async {
    final app = context.read<AppState>();
    final name = await _askName(context, 'New folder', '');
    if (name != null) await app.addFolder(name);
  }

  void _folderMenu(BuildContext context, String f) {
    final app = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(f, style: const TextStyle(fontWeight: FontWeight.bold))),
          ListTile(
            leading: const Icon(Icons.drive_file_rename_outline),
            title: const Text('Rename'),
            onTap: () async {
              Navigator.pop(ctx);
              final name = await _askName(context, 'Rename folder', f);
              if (name != null) await app.renameFolder(f, name);
            },
          ),
          ListTile(
            leading: const Icon(Icons.folder_delete_outlined),
            title: const Text('Delete folder'),
            subtitle: const Text('Bookmarks inside are kept'),
            onTap: () {
              Navigator.pop(ctx);
              app.removeFolder(f);
            },
          ),
        ]),
      ),
    );
  }

  static Future<String?> _askName(BuildContext context, String title, String initial) async {
    final c = TextEditingController(text: initial);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Folder name'),
          onSubmitted: (t) => Navigator.pop(ctx, t.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    return v == null || v.isEmpty ? null : v;
  }

  Future<void> _edit(BuildContext context, Bookmark b) async {
    final title = TextEditingController(text: b.title);
    final url = TextEditingController(text: b.url);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit bookmark'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
            TextField(
              controller: url,
              decoration: const InputDecoration(labelText: 'Address'),
              keyboardType: TextInputType.url,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().updateBookmark(b, title.text.trim(), url.text.trim());
    }
  }
}

/// Xuất bookmark ra file HTML (định dạng Netscape, mở được bằng Safari / Chrome / Firefox).
Future<void> exportBookmarks(BuildContext context) async {
  final app = context.read<AppState>();
  final lock = context.read<LockService>();
  final messenger = ScaffoldMessenger.of(context);
  if (app.bookmarks.isEmpty) {
    messenger.showSnackBar(const SnackBar(content: Text('No bookmarks to export')));
    return;
  }
  final html = buildBookmarkFile(app.bookmarks, app.folders);
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}safe_browser_bookmarks.html');
  await file.writeAsString(html);
  await lock.withoutAutoLock(() => SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'text/html')],
        subject: 'Safe Browser bookmarks',
      )));
}

/// Nhập bookmark từ file HTML xuất ra từ Safari, Chrome, Firefox...
Future<void> importBookmarksFromFile(BuildContext context) async {
  final app = context.read<AppState>();
  final lock = context.read<LockService>();
  final messenger = ScaffoldMessenger.of(context);

  final files = await lock.withoutAutoLock(() => FilePicker.pickFiles(type: FileType.any));
  if (files.isEmpty) return;

  final bytes = await files.first.xFile.readAsBytes();

  final items = parseBookmarkFile(utf8.decode(bytes, allowMalformed: true));
  if (items.isEmpty) {
    messenger.showSnackBar(const SnackBar(
      content: Text('No bookmarks found. Choose an HTML bookmarks file exported from your browser.'),
    ));
    return;
  }
  final added = await app.importBookmarks(items);
  messenger.showSnackBar(SnackBar(content: Text('Imported $added bookmarks')));
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
}
