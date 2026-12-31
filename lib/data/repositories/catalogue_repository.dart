import '../models.dart';
import '../seed.dart';

/// Thrown by a repository when the phone has no connection.
class OfflineException implements Exception {
  const OfflineException();
}

class Catalogue {
  const Catalogue({required this.artists, required this.releases, required this.events, required this.moods, required this.reels});
  final List<Artist> artists;
  final List<Release> releases;
  final List<EventItem> events;
  final List<Playlist> moods;
  final List<ReelPost> reels;
}

/// Where the catalogue comes from. The Music API replaces the demo in Stage 1.
abstract interface class CatalogueRepository {
  Future<Catalogue> load();
}

class DemoCatalogueRepository implements CatalogueRepository {
  const DemoCatalogueRepository();
  @override
  Future<Catalogue> load() async => Catalogue(artists: seedArtists(), releases: seedReleases(), events: seedEvents(), moods: seedMoods(), reels: seedReels());
}
