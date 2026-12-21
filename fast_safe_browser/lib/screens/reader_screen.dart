import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../services/app_state.dart';

/// Một đoạn nội dung lấy từ trang web.
class ReaderBlock {
  const ReaderBlock(this.type, this.text);
  final String type; // h, p, q, li
  final String text;

  Map<String, String> toJson() => {'t': type, 'x': text};
}

enum _ReaderTheme {
  light(Color(0xFFFFFFFF), Color(0xFF1D1D1F)),
  sepia(Color(0xFFF6EEDC), Color(0xFF4B3A26)),
  dark(Color(0xFF121212), Color(0xFFE3E3E3));

  const _ReaderTheme(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

/// Chế độ đọc: hiện bài viết gọn gàng, chỉnh cỡ chữ và màu nền, đọc to (Text-to-Speech)
/// và lưu bài để đọc khi không có mạng.
///
/// Khi người dùng bấm "Open web page", màn hình đóng lại và trả về địa chỉ trang.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.title,
    required this.site,
    required this.url,
    required this.blocks,
    this.onShare,
    this.offline = false,
  });

  factory ReaderScreen.fromSaved(ReadingItem item) => ReaderScreen(
        title: item.title,
        site: item.site,
        url: item.url,
        blocks: [for (final b in item.blocks) ReaderBlock(b['t'] ?? 'p', b['x'] ?? '')],
        offline: true,
      );

  final String title;
  final String site;
  final String url;
  final List<ReaderBlock> blocks;
  final VoidCallback? onShare;

  /// Mở từ danh sách đọc sau (có nút mở lại trang gốc).
  final bool offline;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  static const _kSize = 'reader_font',
      _kTheme = 'reader_theme',
      _kSerif = 'reader_serif',
      _kRate = 'reader_tts_rate';
  double _size = 19;
  _ReaderTheme _theme = _ReaderTheme.light;
  bool _serif = true;
  SharedPreferences? _prefs;

  late final List<ReaderBlock> _blocks = [
    for (final b in widget.blocks)
      if (!(b.type == 'h' && b.text == widget.title)) b,
  ];
  late final List<GlobalKey> _keys = [for (final _ in _blocks) GlobalKey()];

  // Đọc to.
  final _tts = FlutterTts();
  bool _listening = false; // thanh điều khiển đang hiện
  bool _speaking = false;
  int _current = 0;
  double _rate = 1.0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _prefs = p;
        _size = p.getDouble(_kSize) ?? _size;
        _theme = _ReaderTheme.values.firstWhere((t) => t.name == p.getString(_kTheme),
            orElse: () => _ReaderTheme.light);
        _serif = p.getBool(_kSerif) ?? true;
        _rate = p.getDouble(_kRate) ?? 1.0;
      });
    });
    _tts.setCompletionHandler(() {
      if (!mounted || !_speaking) return;
      if (_current < _blocks.length - 1) {
        _speakAt(_current + 1);
      } else {
        setState(() => _speaking = false);
      }
    });
    _tts.setErrorHandler((_) {
      if (mounted) setState(() => _speaking = false);
    });
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  void _setSize(double v) {
    setState(() => _size = v.clamp(14, 32));
    _prefs?.setDouble(_kSize, _size);
  }

  int get _minutes {
    final words = widget.blocks.fold<int>(0, (n, b) => n + b.text.split(' ').length);
    return (words / 230).ceil().clamp(1, 999);
  }

  // ---------------- Đọc to ----------------

  Future<void> _startListening() async {
    setState(() => _listening = true);
    await _tts.awaitSpeakCompletion(false);
    await _speakAt(_current);
  }

  Future<void> _speakAt(int i) async {
    if (_blocks.isEmpty) return;
    i = i.clamp(0, _blocks.length - 1);
    setState(() {
      _current = i;
      _speaking = true;
    });
    final ctx = _keys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          alignment: 0.2, duration: const Duration(milliseconds: 300));
    }
    // TTS đọc 0.5 là tốc độ bình thường trên cả iOS và Android.
    await _tts.setSpeechRate(0.5 * _rate);
    final text = _blocks[i].text;
    await _tts.speak(text.length > 3900 ? text.substring(0, 3900) : text);
  }

  Future<void> _pause() async {
    await _tts.stop();
    setState(() => _speaking = false);
  }

  Future<void> _closePlayer() async {
    await _tts.stop();
    setState(() {
      _speaking = false;
      _listening = false;
    });
  }

  Future<void> _cycleRate() async {
    const rates = [0.75, 1.0, 1.25, 1.5, 2.0];
    final next = rates[(rates.indexOf(_rate) + 1) % rates.length];
    setState(() => _rate = next);
    _prefs?.setDouble(_kRate, next);
    if (_speaking) {
      await _tts.stop();
      await _speakAt(_current);
    }
  }

  // ---------------- Đọc sau ----------------

  Future<void> _toggleSaved(AppState app) async {
    final messenger = ScaffoldMessenger.of(context);
    if (app.isSaved(widget.url)) {
      await app.removeReading(widget.url);
      messenger.showSnackBar(const SnackBar(content: Text('Removed from Reading list')));
    } else {
      await app.addReading(ReadingItem(
        title: widget.title,
        site: widget.site,
        url: widget.url,
        blocks: [for (final b in widget.blocks) b.toJson()],
      ));
      messenger.showSnackBar(
          const SnackBar(content: Text('Saved to Reading list. Available offline.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = _theme.fg;
    final family = _serif ? 'serif' : null;
    final app = context.watch<AppState>();
    final saved = app.isSaved(widget.url);
    return Scaffold(
      backgroundColor: _theme.bg,
      appBar: AppBar(
        backgroundColor: _theme.bg,
        foregroundColor: fg,
        title: Text(widget.site, style: TextStyle(color: fg.withValues(alpha: 0.7), fontSize: 15)),
        actions: [
          IconButton(
            tooltip: 'Smaller text',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => _setSize(_size - 1),
          ),
          IconButton(
            tooltip: 'Larger text',
            icon: const Icon(Icons.text_increase),
            onPressed: () => _setSize(_size + 1),
          ),
          PopupMenuButton<Object>(
            icon: const Icon(Icons.palette_outlined),
            onSelected: (v) {
              setState(() {
                if (v is _ReaderTheme) _theme = v;
                if (v == 'font') _serif = !_serif;
              });
              _prefs?.setString(_kTheme, _theme.name);
              _prefs?.setBool(_kSerif, _serif);
            },
            itemBuilder: (_) => [
              for (final t in _ReaderTheme.values)
                PopupMenuItem(
                  value: t,
                  child: Row(children: [
                    CircleAvatar(radius: 9, backgroundColor: t.bg,
                        child: CircleAvatar(radius: 3, backgroundColor: t.fg)),
                    const SizedBox(width: 12),
                    Text(t.name[0].toUpperCase() + t.name.substring(1)),
                    if (t == _theme) ...[const Spacer(), const Icon(Icons.check, size: 18)],
                  ]),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'font',
                child: Text(_serif ? 'Use sans-serif font' : 'Use serif font'),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Listen',
            icon: const Icon(Icons.headphones_outlined),
            onPressed: _listening ? null : _startListening,
          ),
          IconButton(
            tooltip: saved ? 'Remove from Reading list' : 'Save for later',
            icon: Icon(saved ? Icons.bookmark_added : Icons.bookmark_add_outlined),
            onPressed: () => _toggleSaved(app),
          ),
          if (widget.offline)
            IconButton(
              tooltip: 'Open web page',
              icon: const Icon(Icons.public),
              onPressed: () => Navigator.pop(context, widget.url),
            )
          else if (widget.onShare != null)
            IconButton(icon: const Icon(Icons.ios_share), onPressed: widget.onShare),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          // Dựng sẵn toàn bộ bài (không dùng ListView lười) để tự cuộn tới đoạn đang đọc.
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 8, 22, _listening ? 120 : 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.title,
                    style: TextStyle(
                        color: fg,
                        fontFamily: family,
                        fontSize: _size + 9,
                        height: 1.25,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('$_minutes min read${widget.offline ? ' · Saved offline' : ''}',
                    style: TextStyle(color: fg.withValues(alpha: 0.55), fontSize: 14)),
                const SizedBox(height: 20),
                for (var i = 0; i < _blocks.length; i++)
                  GestureDetector(
                    key: _keys[i],
                    onDoubleTap: _listening ? () => _speakAt(i) : null,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _listening && i == _current
                            ? Colors.amber.withValues(alpha: 0.22)
                            : null,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: _block(_blocks[i], fg, family),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomSheet: _listening ? _player(fg) : null,
    );
  }

  Widget _player(Color fg) => Material(
        color: _theme == _ReaderTheme.dark ? const Color(0xFF1F1F1F) : const Color(0xFFF1F1F4),
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(children: [
              IconButton(
                tooltip: 'Close',
                icon: Icon(Icons.close, color: fg),
                onPressed: _closePlayer,
              ),
              Expanded(
                child: Text(
                  'Paragraph ${_current + 1} of ${_blocks.length}',
                  style: TextStyle(color: fg.withValues(alpha: 0.7)),
                ),
              ),
              IconButton(
                tooltip: 'Previous',
                icon: Icon(Icons.skip_previous, color: fg),
                onPressed: () => _speakAt(_current - 1),
              ),
              IconButton.filled(
                tooltip: _speaking ? 'Pause' : 'Play',
                iconSize: 30,
                icon: Icon(_speaking ? Icons.pause : Icons.play_arrow),
                onPressed: _speaking ? _pause : () => _speakAt(_current),
              ),
              IconButton(
                tooltip: 'Next',
                icon: Icon(Icons.skip_next, color: fg),
                onPressed: () => _speakAt(_current + 1),
              ),
              TextButton(
                onPressed: _cycleRate,
                child: Text('${_rate}x', style: TextStyle(color: fg, fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
        ),
      );

  Widget _block(ReaderBlock b, Color fg, String? family) {
    final base = TextStyle(color: fg, fontFamily: family, fontSize: _size, height: 1.6);
    switch (b.type) {
      case 'h':
        return Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text(b.text,
              style: base.copyWith(fontSize: _size + 3, fontWeight: FontWeight.bold, height: 1.3)),
        );
      case 'q':
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.only(left: 14),
          decoration: BoxDecoration(
              border: Border(left: BorderSide(color: fg.withValues(alpha: 0.4), width: 3))),
          child: Text(b.text, style: base.copyWith(fontStyle: FontStyle.italic)),
        );
      case 'li':
        return Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('•  ', style: base),
            Expanded(child: Text(b.text, style: base)),
          ]),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(b.text, style: base),
        );
    }
  }
}
