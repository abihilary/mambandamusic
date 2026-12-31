import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/state/store.dart';

/// An account kept in memory, as the server would keep it.
class MemoryAccount extends DemoAccountRepository {
  MemoryAccount([Account? a, this.next]) { account = a; }

  /// Who signs in next.
  Account? next;
  Object? failSaves;
  final saves = <String>[];
  @override
  Future<Account> signIn(String email, String password) async => account = next ?? listener();
  String nextState = 'approved';
  @override
  Future<void> applyAsArtist({required String name, required String genre, required String city, required String bio}) async =>
      account = Account(name: account!.name, email: account!.email, artist: ArtistProfile(id: 'mine', name: name, genre: genre, city: city, bio: bio, state: nextState));
  Future<void> _record(String what) async {
    if (failSaves != null) throw failSaves!;
    saves.add(what);
  }
  @override
  Future<void> save(String kind, List<String> ids, bool on) => _record('$kind ${ids.length} $on');
  @override
  Future<void> savePlaylist(String id, String name, List<String> tracks) => _record('playlist $name ${tracks.length}');
}

class BrokenAccount extends MemoryAccount {
  @override
  Future<Account?> restore() async => throw const SignedOutException();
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

Future<AppStore> readyStore({CatalogueRepository catalogue = const DemoCatalogueRepository(), AccountRepository? account}) async {
  final s = AppStore(catalogue: catalogue, account: account ?? MemoryAccount(), splash: Duration.zero);
  await s.ready;
  return s;
}

Account listener() => Account(name: 'Awa', email: 'awa@example.com');
Account artist({String state = 'approved'}) => Account(name: 'Awa', email: 'awa@example.com', artist: ArtistProfile(id: 'ar1', name: 'Awa', state: state));
