import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import 'challenge_card.dart';
import 'film.dart';
import 'pro/paywall_screen.dart';
import 'pro/premium_service.dart';
import 'reel_screen.dart';
import 'reel_store.dart';
import 'soundtrack.dart';
import 'style.dart';
import 'title_card.dart';
import 'week_store.dart';

/// Các cảnh của bảy ngày qua, cũ trước mới sau. Không có thì lấy những cảnh gần nhất.
List<Shot> weekShots(List<Shot> all, DateTime now) {
  final own = [for (final s in all) if (!s.isMovie) s]..sort((a, b) => b.at.compareTo(a.at));
  final fresh = own.where((s) => now.difference(s.at) < const Duration(days: 7));
  return (fresh.isEmpty ? own.take(8) : fresh.take(MovieScreen.most)).toList().reversed.toList();
}

/// Phim mùa hè: app chọn sẵn cảnh trong tuần, người dùng đặt tên, chọn nhạc rồi bấm dựng.
class MovieScreen extends StatefulWidget {
  const MovieScreen({super.key, required this.reel});
  final ReelStore reel;
  static const most = 24;

  @override
  State<MovieScreen> createState() => _MovieScreenState();
}

class _MovieScreenState extends State<MovieScreen> {
  late final List<Shot> _picked = weekShots(widget.reel.shots, DateTime.now());
  final _title = TextEditingController(text: 'Our sunny week');
  Tune _tune = Tune.all.first;
  bool _projector = true, _busy = false;
  VideoPlayerController? _player;

  TitleCard get _card {
    if (_picked.isEmpty) return TitleCard(_title.text.trim(), '');
    final days = [for (final s in _picked) s.at]..sort();
    return TitleCard(_title.text.trim(), spanText(days.first, days.last));
  }

  @override
  void dispose() {
    _player?.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _hush() async {
    final old = _player;
    _player = null;
    await old?.dispose();
  }

  /// Chọn bài nào thì nghe thử bài đó.
  Future<void> _choose(Tune t) async {
    if (t.pro && !context.read<PremiumService>().isPremium) {
      unawaited(_hush());
      await openPaywall(context, reason: '${t.name} comes with PRO.');
      return;
    }
    setState(() => _tune = t);
    await _hush();
    if (t.file == null || !mounted || _tune != t) return;
    final p = _player = VideoPlayerController.asset('assets/audio/${t.file}.wav');
    try {
      await p.initialize();
      if (mounted && _player == p) await p.play();
    } catch (e) {
      debugPrint('Tune: $e');
    }
  }

  Future<void> _make() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await _hush();
    try {
      final made = await widget.reel.add(
          'mp4', (to) => Film.movie([for (final s in _picked) s.file.path], to, card: _card, tune: _tune, projector: _projector),
          movie: true);
      if (!mounted) return;
      await countShot(context, made, ShotKind.movie);
      if (mounted) Navigator.pop(context, made);
    } catch (e) {
      debugPrint('Movie: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, 'The movie could not be made. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<PremiumService>().isPremium, tall = MediaQuery.orientationOf(context) == Orientation.portrait;
    final own = [for (final s in widget.reel.shots) if (!s.isMovie) s];
    const head = TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Tint.line);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SafeArea(
          child: _busy
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CircularProgressIndicator(color: Tint.orange),
                  SizedBox(height: 12),
                  Text('Splicing your movie', style: head),
                ]))
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(children: [
                      PaperTag(label: 'Back', onTap: () => Navigator.pop(context), child: const Icon(Icons.arrow_back)),
                      const SizedBox(width: 10),
                      const Expanded(
                          child: Text('Summer movie',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Tint.line))),
                      PaperTag(
                          color: _picked.isEmpty ? Tint.shade : Tint.sun,
                          onTap: _picked.isEmpty ? null : _make,
                          child: Text('Make it  (${_picked.length})')),
                    ]),
                  ),
                  Expanded(
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 20), children: [
                      Flex(direction: tall ? Axis.vertical : Axis.horizontal, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                            width: 240, height: 180,
                            decoration: BoxDecoration(border: Border.all(color: Tint.line, width: 2.5)),
                            child: CustomPaint(painter: _card)),
                        const SizedBox.square(dimension: 18),
                        Flexible(
                          flex: tall ? 0 : 1, fit: tall ? FlexFit.loose : FlexFit.tight,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            TextField(
                                controller: _title,
                                maxLength: 40,
                                textCapitalization: TextCapitalization.sentences,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder(), isDense: true, counterText: '')),
                            const SizedBox(height: 10),
                            const Text('Music', style: head),
                            Wrap(children: [
                              for (final t in Tune.all)
                                PaperTag(
                                    color: t == _tune ? Tint.sun : Tint.paper,
                                    onTap: () => _choose(t),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      Text(t.name),
                                      if (t.pro && !pro) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.lock, size: 15)),
                                    ])),
                              PaperTag(
                                  color: _projector ? Tint.sun : Tint.paper,
                                  onTap: () => setState(() => _projector = !_projector),
                                  child: Text(_projector ? 'Projector sound on' : 'Projector sound off')),
                            ]),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      const Text('Your week is already picked. Tap to take a shot out, tap again to put it at the end.', style: head),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 150,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: own.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final s = own[i];
                            return SizedBox(
                              width: 165,
                              child: ShotCard(
                                key: ValueKey(s.file.path),
                                shot: s, tilt: 0, number: _picked.indexOf(s) + 1,
                                onTap: () {
                                  if (!_picked.contains(s) && _picked.length >= MovieScreen.most) {
                                    return toast(context, 'A movie holds ${MovieScreen.most} shots.');
                                  }
                                  setState(() => _picked.remove(s) ? null : _picked.add(s));
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ]),
                  ),
                ]),
        ),
      ),
    );
  }
}
