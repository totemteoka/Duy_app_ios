import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/format.dart';
import '../services/device.dart';
import '../services/platform.dart';
import '../services/premium_service.dart';
import '../services/vault_store.dart';
import '../theme.dart';
import 'paywall_screen.dart';

/// Sao lưu cả két ra một file có mật khẩu, và lấy lại từ file đó.
/// Tạo bản sao lưu cần PRO; khôi phục thì ai cũng được, vì đó là đồ của họ.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  String? _busy;
  double _progress = 0;

  void _step(double p) {
    if (mounted) setState(() => _progress = p);
  }

  Future<void> _run(String title, Future<String?> Function() job) async {
    setState(() {
      _busy = title;
      _progress = 0;
    });
    String? say;
    try {
      say = await job();
    } catch (e) {
      debugPrint('Backup: $e');
      say = errorText(e);
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (say != null) toast(context, say);
  }

  Future<void> _backup() async {
    final v = context.read<VaultStore>();
    if (!context.read<PremiumService>().isPremium) {
      return openPaywall(context, reason: 'Backing up your vault is part of PRO. Restoring a backup is always free.');
    }
    final password = await showDialog<String>(context: context, builder: (_) => const _PasswordDialog(create: true));
    if (password == null || !mounted) return;
    await _run('Backing up your vault', () async {
      final r = await v.backup(password, _step);
      if (r == null) return null;
      return r.missing == 0
          ? 'Backup saved (${sizeText(r.bytes)}).'
          : 'Backup saved, but ${plural(r.missing, 'item')} could not be read and ${r.missing == 1 ? 'is' : 'are'} not in it.';
    });
  }

  Future<void> _restore() async {
    final v = context.read<VaultStore>();
    String? uri;
    await _run('Choose your backup', () async {
      uri = await v.chooseBackup();
      return null;
    });
    if (uri == null || !mounted) return;
    final password = await showDialog<String>(context: context, builder: (_) => const _PasswordDialog(create: false));
    if (password == null || !mounted) return;
    await _run('Restoring your vault', () async {
      final r = await v.restore(uri!, password, _step);
      return r.items + r.notes == 0
          ? 'Everything in this backup is already in your vault.'
          : 'Restored ${plural(r.items, 'item')} and ${plural(r.notes, 'note')}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultStore>();
    final empty = v.items.isEmpty && v.notes.isEmpty;
    Widget heading(String s) =>
        Text(s, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink));
    const small = TextStyle(color: AppColors.muted, height: 1.4);
    return PopScope(
      canPop: _busy == null,
      child: Scaffold(
        appBar: AppBar(title: const Text('Vault backup')),
        body: _busy != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    heading(_busy!),
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                        value: _progress == 0 ? null : _progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
                    const SizedBox(height: 12),
                    const Text('Keep TidySafe open until it is done.', style: small),
                  ]),
                ),
              )
            : Narrow(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      heading('Back up'),
                      const SizedBox(height: 6),
                      Text(
                          'Saves everything in your vault to one encrypted file. Choose where it goes: '
                          '${Phone.android ? 'a computer, a memory card or a cloud drive' : 'iCloud Drive, another cloud or a connected drive'}. '
                          'A file kept only on this phone is lost if the phone is.',
                          style: small),
                      const SizedBox(height: 8),
                      Text(v.backupAt == null ? 'No backup yet' : 'Last backup: ${dateText(v.backupAt!)}',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                          icon: const Icon(Icons.lock_outline),
                          label: Text(empty ? 'Nothing to back up' : 'Create backup'),
                          onPressed: empty ? null : _backup),
                    ]),
                  ),
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      heading('Restore'),
                      const SizedBox(height: 6),
                      const Text('Adds what is missing from a backup. Nothing already in your vault is changed or removed.', style: small),
                      const SizedBox(height: 14),
                      OutlinedButton(onPressed: _restore, child: const Text('Choose a backup file')),
                    ]),
                  ),
                ]),
              ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.create});
  final bool create;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  static const _min = 8;
  final _one = TextEditingController(), _two = TextEditingController();
  final _second = FocusNode();
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _one.dispose();
    _two.dispose();
    _second.dispose();
    super.dispose();
  }

  void _done() {
    final p = _one.text;
    if (widget.create && p.length < _min) return setState(() => _error = 'Use at least $_min characters.');
    if (widget.create && p != _two.text) return setState(() => _error = 'The passwords do not match.');
    if (p.isEmpty) return setState(() => _error = 'Enter the password.');
    Navigator.pop(context, p);
  }

  Widget _field(TextEditingController c, String label, {bool eye = false}) => TextField(
        controller: c,
        focusNode: eye ? null : _second,
        textInputAction: eye && widget.create ? TextInputAction.next : TextInputAction.done,
        obscureText: _hide,
        autofocus: eye,
        autocorrect: false,
        enableSuggestions: false,
        // Tự chuyển ô: để mặc định thì con trỏ dừng ở nút hiện mật khẩu.
        onEditingComplete: eye && widget.create ? _second.requestFocus : _done,
        decoration: InputDecoration(
            labelText: label,
            suffixIcon: eye
                ? IconButton(
                    tooltip: _hide ? 'Show password' : 'Hide password',
                    icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide))
                : null),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.create ? 'Choose a backup password' : 'Backup password'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.create
                ? 'You need it to restore. TidySafe cannot recover it, so write it down somewhere safe.'
                : 'Enter the password you chose when you made this backup.'),
            const SizedBox(height: 8),
            _field(_one, 'Password', eye: true),
            if (widget.create) _field(_two, 'Repeat password'),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _done, child: Text(widget.create ? 'Continue' : 'Restore')),
        ],
      );
}
