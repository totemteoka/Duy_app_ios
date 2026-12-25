import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Tiếng bíp khi tập. Phát chồng lên nhạc của người dùng, không tắt nhạc của họ.
class Beeper {
  final _players = <String, AudioPlayer>{};
  bool _ready = false;

  Future<void> play(String name) async {
    try {
      if (!_ready) {
        _ready = true;
        await AudioPlayer.global.setAudioContext(
            AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers, respectSilence: false).build());
      }
      final p = _players[name] ??= AudioPlayer();
      await p.stop();
      await p.play(AssetSource('audio/$name.wav'));
    } catch (e) {
      debugPrint('Beep: $e');
    }
  }

  void dispose() {
    for (final p in _players.values) {
      p.dispose();
    }
  }
}
