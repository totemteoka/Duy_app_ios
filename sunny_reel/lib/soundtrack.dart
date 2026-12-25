import 'dart:math';
import 'dart:typed_data';

class Tune {
  const Tune(this.name, this.file, {this.pro = true});
  final String name;
  final String? file;
  final bool pro;
  static const all = [
    Tune('Beach walk', 'beach_walk', pro: false),
    Tune('Music box', 'music_box'),
    Tune('Slow sunset', 'slow_sunset'),
    Tune('No music', null, pro: false),
  ];
}

const _head = 44, _rate = 22050;

/// Lặp nhạc và tiếng máy chiếu cho đủ [ms], to dần lúc vào và nhỏ dần lúc hết. Vào và ra đều là WAV mono 16 bit.
Uint8List mixWav(Uint8List? tune, Uint8List? projector, int ms) {
  final n = _rate * ms ~/ 1000;
  final out = ByteData(_head + n * 2);
  void text(int at, String s) => [for (var i = 0; i < s.length; i++) out.setUint8(at + i, s.codeUnitAt(i))];
  text(0, 'RIFF');
  out.setUint32(4, 36 + n * 2, Endian.little);
  text(8, 'WAVEfmt ');
  out.setUint32(16, 16, Endian.little);
  out.setUint16(20, 1, Endian.little);
  out.setUint16(22, 1, Endian.little);
  out.setUint32(24, _rate, Endian.little);
  out.setUint32(28, _rate * 2, Endian.little);
  out.setUint16(32, 2, Endian.little);
  out.setUint16(34, 16, Endian.little);
  text(36, 'data');
  out.setUint32(40, n * 2, Endian.little);
  ByteData? body(Uint8List? w) => w == null ? null : ByteData.sublistView(w, _head);
  final a = body(tune), b = body(projector);
  for (var i = 0; i < n; i++) {
    final fade = min(1.0, min(i / (_rate * .3), (n - i) / (_rate * 1.6)));
    var v = 0.0;
    if (a != null) v += a.getInt16(i * 2 % a.lengthInBytes, Endian.little) * .7;
    if (b != null) v += b.getInt16(i * 2 % b.lengthInBytes, Endian.little) * .8;
    out.setInt16(_head + i * 2, (v * fade).round().clamp(-32768, 32767), Endian.little);
  }
  return out.buffer.asUint8List();
}
