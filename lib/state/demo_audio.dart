// StreamAudioSource is marked experimental; this file goes when real audio arrives.
// ignore_for_file: experimental_member_use
import 'dart:math';
import 'dart:typed_data';
import 'package:just_audio/just_audio.dart';

/// Generates a short beat as a WAV in memory so the prototype makes sound
/// without any audio assets. Replace with real CDN URLs in production.
class DemoSource extends StreamAudioSource {
  DemoSource(this.seed, this.seconds, {this.bpm = 0}) : super(tag: seed);
  final int seed, seconds, bpm;
  static final Map<String, Uint8List> _cache = {};
  static const _sr = 22050;

  Uint8List _build() {
    final key = '$seed:$seconds:$bpm';
    final hit = _cache[key];
    if (hit != null) return hit;
    final r = Random(seed);
    final tempo = bpm > 0 ? bpm : 82 + r.nextInt(50);
    final beat = 60 / tempo;
    final n = _sr * seconds;
    final scale = [0, 3, 5, 7, 10, 12];
    final root = 43 + r.nextInt(7);
    final pattern = List.generate(8, (_) => scale[r.nextInt(scale.length)]);
    final data = ByteData(44 + n * 2);
    void s(int o, String v) { for (var i = 0; i < v.length; i++) { data.setUint8(o + i, v.codeUnitAt(i)); } }
    s(0, 'RIFF'); data.setUint32(4, 36 + n * 2, Endian.little); s(8, 'WAVEfmt ');
    data.setUint32(16, 16, Endian.little); data.setUint16(20, 1, Endian.little); data.setUint16(22, 1, Endian.little);
    data.setUint32(24, _sr, Endian.little); data.setUint32(28, _sr * 2, Endian.little);
    data.setUint16(32, 2, Endian.little); data.setUint16(34, 16, Endian.little);
    s(36, 'data'); data.setUint32(40, n * 2, Endian.little);
    var noise = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i / _sr;
      final bt = t / beat;
      final inBeat = (bt - bt.floorToDouble()) * beat;
      final step = (bt * 2).floor();
      final inStep = (bt * 2 - step) * beat / 2;
      var v = 0.0;
      // kick on every beat
      v += sin(2 * pi * (50 + 90 * exp(-inBeat * 28)) * inBeat) * exp(-inBeat * 9) * .9;
      // hat on off steps
      noise = r.nextDouble() * 2 - 1;
      v += noise * exp(-inStep * 55) * (step.isOdd ? .22 : .08);
      // bass line
      final note = root + pattern[(step ~/ 1) % pattern.length] - 12;
      final f = 440 * pow(2, (note - 69) / 12);
      v += sin(2 * pi * f * t) * exp(-inStep * 3.2) * .42;
      // soft lead every second bar
      if ((bt / 4).floor().isOdd) {
        final lf = 440 * pow(2, (note + 12 - 69) / 12);
        v += sin(2 * pi * lf * t) * exp(-inStep * 5) * .16;
      }
      final fade = min(1.0, min(t / .08, (seconds - t) / .5));
      final out = (v.clamp(-1.0, 1.0) * fade * 26000).round();
      data.setInt16(44 + i * 2, out, Endian.little);
    }
    return _cache[key] = data.buffer.asUint8List();
  }

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final b = _build();
    start ??= 0;
    end ??= b.length;
    return StreamAudioResponse(
      sourceLength: b.length,
      contentLength: end - start,
      offset: start,
      stream: Stream.value(b.sublist(start, end)),
      contentType: 'audio/wav',
    );
  }
}
