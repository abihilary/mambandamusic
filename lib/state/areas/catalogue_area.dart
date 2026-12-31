import '../../data/models.dart';
import '../../data/repositories/catalogue_repository.dart';
import '../../data/seed.dart';
import 'store_base.dart';

/// Artists, releases, shows, editorial playlists and reels.
mixin CatalogueArea on StoreBase {
  List<Artist> artists = [];
  List<Release> releases = [];
  List<EventItem> events = [];
  List<Playlist> moods = [];
  List<ReelPost> reels = [];
  List<HomeSlot> home = [];

  /// True while the app shows invented music instead of the live catalogue.
  bool demo = true;

  /// Songs added from this phone. They never leave it.
  final List<Track> local = [];
  final Release localRelease = Release(id: 'local', artistId: 'local', title: 'On this device', type: RType.album, genre: 'World', year: 2026, tracks: [], local: true);

  /// Replaces what came from the server and keeps what was made on this phone.
  void applyCatalogue(Catalogue c) {
    demo = c.demo;
    home = c.home;
    artists = c.artists;
    releases = [...mine.where((r) => !c.releases.any((x) => x.id == r.id)), ...c.releases];
    events = [...myEvents.where((e) => !c.events.any((x) => x.id == e.id)), ...c.events];
    moods = c.moods;
    reels = [...reels.where((r) => r.artistId == kMe && !c.reels.any((x) => x.id == r.id)), ...c.reels];
  }

  void addReel({required String caption, required String videoName, String? videoPath, String trackId = ''}) {
    reels.insert(0, ReelPost(
      id: 'reel${DateTime.now().microsecondsSinceEpoch}', artistId: kMe,
      caption: caption, coverId: 'reel${DateTime.now().microsecondsSinceEpoch}',
      trackId: trackId, videoName: videoName, videoPath: videoPath,
    ));
    notifyListeners();
  }
  void toggleReelLike(ReelPost reel) {
    reel.liked = !reel.liked;
    reel.likes += reel.liked ? 1 : -1;
    notifyListeners();
  }
  void addReelComment(ReelPost reel, String author, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    reel.comments.add(ReelComment(author, trimmed));
    notifyListeners();
  }
  Artist get me => artists.firstWhere((a) => a.id == kMe);
  Artist artist(String id) => artists.firstWhere((a) => a.id == id, orElse: () => _house);

  /// Stands in for a show with no artist, or an artist no longer listed.
  static final _house = Artist('', 'Mambanda', '', '', 0, 0, '');
  Release? rel(String id) => releases.where((r) => r.id == id).firstOrNull;
  EventItem? ev(String id) => events.where((e) => e.id == id).firstOrNull;
  (Track, Release)? trackById(String id) {
    for (final r in releases) {
      for (final t in r.tracks) {
        if (t.id == id) return (t, r);
      }
    }
    for (final t in local) {
      if (t.id == id) return (t, localRelease);
    }
    return null;
  }

  List<Release> get live => releases.where((r) => r.status == 'Live').toList();
  List<Release> get mine => releases.where((r) => r.artistId == kMe).toList();
  List<EventItem> get myEvents => events.where((e) => e.artistId == kMe).toList();
}
