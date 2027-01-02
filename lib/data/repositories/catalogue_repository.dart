import '../models.dart';
import '../seed.dart';

/// Thrown by a repository when the phone has no connection.
class OfflineException implements Exception {
  const OfflineException();
}

class Catalogue {
  const Catalogue({required this.artists, required this.releases, required this.events, required this.moods, required this.reels, this.home = const [], this.prices = const Prices(), this.demo = true});
  final List<Artist> artists;
  final List<Release> releases;
  final List<EventItem> events;
  final List<Playlist> moods;
  final List<ReelPost> reels;
  final List<HomeSlot> home;
  final Prices prices;

  /// Invented music and figures, for showing the app without a server.
  final bool demo;
}

/// Where the catalogue comes from.
abstract interface class CatalogueRepository {
  Future<Catalogue> load();

  /// The catalogue as this phone last saw it, for when there is no connection.
  Future<Catalogue?> last();

  /// Where to stream a song from.
  Future<Uri> songUrl(String trackId);
}

class DemoCatalogueRepository implements CatalogueRepository {
  const DemoCatalogueRepository();
  @override
  Future<Catalogue> load() async => Catalogue(artists: seedArtists(), releases: seedReleases(), events: seedEvents(), moods: seedMoods(), reels: seedReels());
  @override
  Future<Catalogue?> last() async => null;
  @override
  Future<Uri> songUrl(String trackId) => throw UnsupportedError('Demo songs are generated on the phone');
}
