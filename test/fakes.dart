import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/session_repository.dart';
import 'package:mambanda_music/state/store.dart';

class MemorySession implements SessionRepository {
  MemorySession([this.user]);
  AppUser? user;
  @override
  Future<AppUser?> read() async => user;
  @override
  Future<void> save(AppUser u) async => user = u;
  @override
  Future<void> clear() async => user = null;
}

class BrokenSession extends MemorySession {
  @override
  Future<AppUser?> read() async => throw StateError('storage unreadable');
}

/// Fails with [error] until it is set to null, then loads the demo catalogue.
class FlakyCatalogue implements CatalogueRepository {
  FlakyCatalogue(this.error);
  Exception? error;
  @override
  Future<Catalogue> load() async {
    if (error != null) throw error!;
    return const DemoCatalogueRepository().load();
  }
  @override
  Future<Uri> songUrl(String trackId) => const DemoCatalogueRepository().songUrl(trackId);
}

Future<AppStore> readyStore({CatalogueRepository catalogue = const DemoCatalogueRepository(), SessionRepository? session}) async {
  final s = AppStore(catalogue: catalogue, session: session ?? MemorySession(), splash: Duration.zero);
  await s.ready;
  return s;
}

AppUser listener() => AppUser('Awa', '670123456', 'listener');
AppUser artist() => AppUser('Awa', '670123456', 'artist');
