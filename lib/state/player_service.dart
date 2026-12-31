import 'dart:async';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../data/models.dart';
import '../data/seed.dart';
import 'demo_audio.dart';
import 'store.dart';

typedef QItem = ({Track t, Release r});

final playerProvider = ChangeNotifierProvider<PlayerService>((ref) => PlayerService(ref.read(storeProvider)));

/// Hybrid streaming: free plan hears a 6 second ad on every 3rd song, premium never.
/// A stream is counted (and the artist paid) once 10 seconds have been played.
class PlayerService extends ChangeNotifier {
  PlayerService(this.store) {
    _init();
  }
  final AppStore store;
  final AudioPlayer _p = AudioPlayer();
  static const demoCap = 75; // seconds of generated demo audio per song

  List<QItem> queue = [];
  int index = -1;
  bool playing = false, shuffle = false, repeat = false, adMode = false, loading = false;
  int adLeft = 0, sponsorIx = 0;
  Duration? sleepLeft;
  Timer? _ad, _sleep;
  int _plays = 0;
  bool _counted = false;
  StreamSubscription? _s1, _s2, _s3;

  QItem? get cur => index >= 0 && index < queue.length ? queue[index] : null;
  bool get active => cur != null;
  Stream<Duration> get position => _p.positionStream;
  Duration get duration => Duration(seconds: cur == null ? 0 : _generated(cur!.t) ? min(cur!.t.dur, demoCap) : cur!.t.dur);
  static bool _generated(Track t) => t.path == null && !t.streamed;

  /// Why the current song isn't playing, in words for the listener.
  String? problem;

  Future<void> _init() async {
    try {
      final s = await AudioSession.instance;
      await s.configure(const AudioSessionConfiguration.music());
    } catch (_) {}
    _s1 = _p.playerStateStream.listen((st) {
      playing = st.playing && !adMode;
      if (st.processingState == ProcessingState.completed && !adMode) next(auto: true);
      notifyListeners();
    });
    _s2 = _p.positionStream.listen((pos) {
      if (!adMode && !_counted && pos.inSeconds >= 10 && cur != null) {
        _counted = true;
        if (!cur!.r.local) store.onStream(cur!.t, cur!.r);
      }
    });
  }

  Future<void> playList(List<QItem> items, int start) async {
    queue = List.of(items);
    index = start;
    await _load();
  }

  Future<void> playOne(Track t, Release r) => playList([(t: t, r: r)], 0);
  void enqueue(Track t, Release r) { queue.add((t: t, r: r)); notifyListeners(); }
  void playNextUp(Track t, Release r) { queue.insert(min(index + 1, queue.length), (t: t, r: r)); notifyListeners(); }

  Future<void> _load() async {
    final c = cur;
    if (c == null) return;
    _ad?.cancel();
    _counted = false;
    store.addRecent(c.r);
    _plays++;
    // The live app has no advertisers yet, so only the demo plays ads.
    if (store.demo && !store.prem && _plays % 3 == 0 && !c.r.local) {
      await _playAd();
      return;
    }
    await _start();
  }

  Future<void> _playAd() async {
    adMode = true; adLeft = 6; sponsorIx = Random().nextInt(kSponsors.length);
    store.adImpression();
    notifyListeners();
    try {
      await _p.setAudioSource(DemoSource(900 + sponsorIx, 6, bpm: 120));
      await _p.play();
    } catch (_) {}
    _ad = Timer.periodic(const Duration(seconds: 1), (t) {
      adLeft--;
      if (adLeft <= 0) { t.cancel(); adMode = false; _start(); }
      notifyListeners();
    });
  }

  Future<void> _start() async {
    final c = cur;
    if (c == null) return;
    loading = true; problem = null; notifyListeners();
    try {
      if (c.t.streamed) await _p.stop();
      final AudioSource src = c.t.path != null
          ? AudioSource.file(c.t.path!)
          : c.t.streamed
          ? AudioSource.uri(await store.songUrl(c.t))
          : DemoSource(c.t.id.hashCode & 0xffff, min(c.t.dur, demoCap));
      if (!identical(cur?.t, c.t)) return; // another song was chosen meanwhile
      await _p.setAudioSource(src);
      _p.play(); // do not await: completes when playback ends
    } catch (e) {
      debugPrint('audio error $e');
      if (!identical(cur?.t, c.t)) return;
      problem = 'This song could not be loaded. Tap play to try again.';
    }
    loading = false; adMode = false;
    notifyListeners();
  }

  Future<void> toggle() async {
    if (adMode || loading) return;
    if (problem != null) return _start();
    _p.playing ? await _p.pause() : _p.play();
  }

  Future<void> seek(Duration d) => _p.seek(d);

  Future<void> next({bool auto = false}) async {
    if (queue.isEmpty) return;
    if (auto && repeat) { await _p.seek(Duration.zero); _counted = false; _p.play(); return; }
    if (shuffle && queue.length > 1) {
      var n = index;
      while (n == index) { n = Random().nextInt(queue.length); }
      index = n;
    } else if (index + 1 < queue.length) {
      index++;
    } else if (auto && !repeat) {
      await _p.pause(); await _p.seek(Duration.zero); playing = false; notifyListeners(); return;
    } else {
      index = 0;
    }
    await _load();
  }

  Future<void> prev() async {
    if (_p.position.inSeconds > 3 || index == 0) { await _p.seek(Duration.zero); return; }
    index--;
    await _load();
  }

  void toggleShuffle() { shuffle = !shuffle; notifyListeners(); }
  void toggleRepeat() { repeat = !repeat; notifyListeners(); }

  Future<void> close() async {
    _ad?.cancel(); adMode = false;
    await _p.stop();
    queue = []; index = -1; playing = false; loading = false; problem = null;
    notifyListeners();
  }

  void setSleep(int? minutes) {
    _sleep?.cancel();
    sleepLeft = null;
    if (minutes != null) {
      sleepLeft = Duration(minutes: minutes);
      _sleep = Timer.periodic(const Duration(seconds: 1), (t) {
        sleepLeft = sleepLeft! - const Duration(seconds: 1);
        if (sleepLeft!.inSeconds <= 0) { t.cancel(); sleepLeft = null; _p.pause(); }
        notifyListeners();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ad?.cancel(); _sleep?.cancel(); _s1?.cancel(); _s2?.cancel(); _s3?.cancel();
    _p.dispose();
    super.dispose();
  }
}
