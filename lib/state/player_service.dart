import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../data/models.dart';
import '../data/seed.dart';
import 'demo_audio.dart';
import 'lock_screen.dart';
import 'store.dart';

typedef QItem = ({Track t, Release r});

final playerProvider = ChangeNotifierProvider<PlayerService>((ref) => PlayerService(ref.read(storeProvider), ref.read(lockScreenProvider)));

/// Hybrid streaming: in the demo, the free plan hears a 6 second ad on every 3rd
/// song and premium never. A stream counts once 30 seconds have been heard.
class PlayerService extends ChangeNotifier {
  PlayerService(this.store, [this._lock]) {
    _lock?.player = this;
    _init();
  }
  final AppStore store;
  final LockScreen? _lock;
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
  Duration _heard = Duration.zero, _last = Duration.zero;
  StreamSubscription? _s1, _s2, _s3;

  /// Song links, kept until shortly before they expire.
  final Map<String, ({Uri url, DateTime until})> _links = {};
  int? _ahead; // the song after this one, once its link is ready
  bool _looked = false, _recovered = false;
  Duration _steady = Duration.zero; // heard since the last recovery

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
    _s2 = _p.positionStream.listen(_onPosition);
    _s3 = _p.playbackEventStream.listen((_) => _show(), onError: (Object e) {
      debugPrint('audio error $e');
      if (!loading && !adMode) _recover();
    });
  }

  void _onPosition(Duration pos) {
    final c = cur;
    if (adMode || loading || problem != null || c == null) return;
    final step = pos - _last;
    _last = pos;
    // Skipping forward is not listening, so only small steps add up.
    if (_p.playing && step > Duration.zero && step < const Duration(seconds: 2)) {
      _heard += step;
      _steady += step;
    }
    if (!_counted && _heard >= Duration(seconds: min(30, c.t.dur)) && c.t.dur > 0) {
      _counted = true;
      if (!c.r.local) store.heard(c.t, c.r);
    }
    if (_steady.inSeconds >= 10) _recovered = false;
    if (!_looked && _heard.inSeconds >= 5) {
      _looked = true;
      _lookAhead();
    }
  }

  /// Gets the next song's link early. A phone in a pocket may not get a
  /// connection in the moment between two songs.
  Future<void> _lookAhead() async {
    final n = _following();
    if (n == null || !queue[n].t.streamed || store.keptFile(queue[n].t, queue[n].r) != null) return;
    try {
      _ahead = n;
      await _link(queue[n].t);
    } catch (_) {
      // Tried again when its turn comes.
    }
  }

  int? _following() {
    if (shuffle && queue.length > 1) {
      var n = index;
      while (n == index) { n = Random().nextInt(queue.length); }
      return n;
    }
    return index + 1 < queue.length ? index + 1 : null;
  }

  Future<Uri> _link(Track t) async {
    final kept = _links[t.id];
    if (kept != null && kept.until.isAfter(DateTime.now())) return kept.url;
    final url = await store.songUrl(t);
    _links[t.id] = (url: url, until: DateTime.now().add(const Duration(minutes: 50)));
    return url;
  }

  /// The link expired or the connection dropped: continue from the same place.
  Future<void> _recover() async {
    final c = cur;
    if (c == null || !c.t.streamed) return;
    _links.remove(c.t.id);
    if (_recovered) {
      problem = 'The connection was lost. Tap play to continue.';
      await _p.pause();
      notifyListeners();
      return;
    }
    _recovered = true;
    _steady = Duration.zero;
    await _start(from: _last);
  }

  /// Keeps the lock screen in step.
  void _show() {
    final c = cur;
    _lock?.show(
      item: c == null ? null : MediaItem(
        id: c.t.id, title: c.t.title, artist: c.r.local ? null : store.artist(c.r.artistId).name, album: c.r.title, duration: duration,
        artUri: c.r.coverPath?.startsWith('http') ?? false ? Uri.parse(c.r.coverPath!) : null,
      ),
      playing: c != null && problem == null && (playing || loading), loading: loading, position: _p.position,
    );
  }

  @override
  void notifyListeners() {
    _show();
    super.notifyListeners();
  }

  Future<void> playList(List<QItem> items, int start) async {
    queue = List.of(items);
    index = start;
    await _load();
  }

  Future<void> playOne(Track t, Release r) => playList([(t: t, r: r)], 0);
  void enqueue(Track t, Release r) { queue.add((t: t, r: r)); notifyListeners(); }
  void playNextUp(Track t, Release r) { queue.insert(min(index + 1, queue.length), (t: t, r: r)); _ahead = null; _looked = false; notifyListeners(); }

  Future<void> _load() async {
    final c = cur;
    if (c == null) return;
    _ad?.cancel();
    _fresh();
    store.addRecent(c.r);
    _plays++;
    // The live app has no advertisers yet, so only the demo plays ads.
    if (store.demo && !store.prem && _plays % 3 == 0 && !c.r.local) {
      await _playAd();
      return;
    }
    await _start();
  }

  void _fresh() {
    _counted = _looked = _recovered = false;
    _heard = _last = Duration.zero;
    _ahead = null;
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

  Future<void> _start({Duration? from}) async {
    final c = cur;
    if (c == null) return;
    loading = true; problem = null; notifyListeners();
    try {
      // Silence the last song while this one loads.
      if (c.t.streamed && _p.processingState != ProcessingState.completed) await _p.pause();
      final file = c.t.path ?? store.keptFile(c.t, c.r);
      final AudioSource src = file != null
          ? AudioSource.file(file)
          : c.t.streamed
          ? AudioSource.uri(await _link(c.t))
          : DemoSource(c.t.id.hashCode & 0xffff, min(c.t.dur, demoCap));
      if (!identical(cur?.t, c.t)) return; // another song was chosen meanwhile
      await _p.setAudioSource(src, initialPosition: from);
      if (!identical(cur?.t, c.t)) return;
      _p.play(); // do not await: completes when playback ends
    } catch (e) {
      debugPrint('audio error $e');
      if (!identical(cur?.t, c.t)) return;
      _links.remove(c.t.id);
      problem = 'This song could not be loaded. Tap play to try again.';
    }
    loading = false; adMode = false;
    notifyListeners();
  }

  Future<void> toggle() => _p.playing && problem == null ? pause() : resume();

  Future<void> resume() async {
    if (adMode || loading || cur == null) return;
    if (problem != null) return _start(from: _last);
    _p.play();
  }

  Future<void> pause() async {
    if (!adMode) await _p.pause();
  }

  Future<void> seek(Duration d) => _p.seek(d);

  Future<void> next({bool auto = false}) async {
    if (queue.isEmpty) return;
    if (auto && repeat) { await _p.seek(Duration.zero); _fresh(); _p.play(); return; }
    if (shuffle && queue.length > 1) {
      index = _ahead ?? _following()!;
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

  void toggleShuffle() { shuffle = !shuffle; _ahead = null; _looked = false; notifyListeners(); }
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
