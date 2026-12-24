import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/format.dart';
import '../services/device.dart';
import '../services/vault_store.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'viewer_screen.dart';

/// Xem một giấy tờ đã quét: lật trang, đổi tên, gửi đi, xóa.
class DocScreen extends StatefulWidget {
  const DocScreen({super.key, required this.id});
  final String id;

  @override
  State<DocScreen> createState() => _DocScreenState();
}

class _DocScreenState extends State<DocScreen> {
  int _at = 0;
  bool _busy = false;

  Future<void> _rename(VaultItem i) async {
    final v = context.read<VaultStore>();
    final name = await showDialog<String>(context: context, builder: (_) => _NameDialog(i.name!));
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await v.rename(i.id, name);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  Future<void> _share(VaultItem i, BuildContext button) async {
    final v = context.read<VaultStore>();
    // iPad cần biết bảng chia sẻ mọc ra từ nút nào.
    final box = button.findRenderObject() as RenderBox?;
    final from = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    Directory? copy;
    if (!await confirm(context, 'Share this scan?',
            'The PDF you send is not locked. Anyone who gets it can open it.', 'Share', danger: false) ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      final name = i.name!.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
      // Bản chép mang tên dễ đọc, xóa ngay khi gửi xong. File trong két chỉ có mã số.
      copy = Directory('${(await getTemporaryDirectory()).path}/share');
      await copy.create(recursive: true);
      await v.device.protect(copy.path);
      final f = await File(v.pathOf(i.file)).copy('${copy.path}/$name.pdf');
      await v.away(() => SharePlus.instance
          .share(ShareParams(files: [XFile(f.path, mimeType: 'application/pdf')], sharePositionOrigin: from)));
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      copy?.delete(recursive: true).ignore();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete(VaultItem i) async {
    final v = context.read<VaultStore>(), nav = Navigator.of(context);
    if (!await confirm(context, 'Delete this scan?', 'It is erased from the vault for good. This cannot be undone.', 'Delete')) {
      return;
    }
    try {
      await v.remove([i]);
      nav.pop();
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultStore>(), d = context.read<Device>();
    final i = v.docs.where((i) => i.id == widget.id).firstOrNull;
    if (i == null) return const Scaffold(backgroundColor: Colors.black);
    final path = v.pathOf(i.file);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(i.name!, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(tooltip: 'Rename', icon: const Icon(Icons.edit_outlined), onPressed: () => _rename(i)),
          Builder(
              builder: (button) => IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: _busy ? null : () => _share(i, button))),
          IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(i)),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView.builder(
              itemCount: i.pages,
              onPageChanged: (n) => setState(() => _at = n),
              itemBuilder: (_, n) =>
                  BigPicture(image: DeviceImage('$path#$n', 2200, () => d.pdfPage(path, n, 2200)), label: 'Page ${n + 1}'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('Page ${_at + 1} of ${i.pages} · ${sizeText(i.bytes)}', style: const TextStyle(color: Colors.white)),
          ),
        ]),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.name);
  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.name)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, _text.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rename scan'),
        content: TextField(
            controller: _text,
            autofocus: true,
            maxLength: 60,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _done()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _done, child: const Text('Save')),
        ],
      );
}
