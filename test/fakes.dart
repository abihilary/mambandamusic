import 'dart:async';

import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/phone_files.dart';
import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/shop_repository.dart';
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
  Future<Catalogue?> last() async => null;
  @override
  Future<Uri> songUrl(String trackId) => const DemoCatalogueRepository().songUrl(trackId);
}

/// A shop where the test decides what MTN or Orange say, and when there is a
/// connection. What is paid for arrives as it does on the server.
class MemoryShop extends DemoShopRepository {
  MemoryShop(super.people);

  /// One answer each time it is asked, then "open". "offline" finds no connection.
  final answers = <String>[];
  final made = <String, (List<CartLine>, int)>{};
  final ended = <String, String>{};
  final reports = <(String, String, String)>[];
  int pages = 0;
  bool offline = false;
  Object? failPage;
  Completer<void>? slowWallet;

  void _line() {
    if (offline) throw const OfflineException();
  }

  @override
  Future<Order> order(String id, List<CartLine> lines, int total) async {
    _line();
    made.putIfAbsent(id, () => (lines, total));
    return Order(id: id, status: ended[id] ?? 'open', total: total, at: DateTime.now(), lines: [for (final l in lines) (kind: l.item.kind, label: l.title, qty: l.item.qty, unit: l.unit)]);
  }

  @override
  Future<void> report(String about, String kind, String details) async => reports.add((about, kind, details));

  @override
  Future<void> pay(String order) async {
    pages++;
    if (failPage != null) throw failPage!;
  }

  @override
  Future<String> status(String order) async {
    final s = ended[order] ?? (answers.isEmpty ? 'open' : answers.removeAt(0));
    if (s == 'offline') throw const OfflineException();
    if (s != 'open' && ended[order] == null) {
      ended[order] = s;
      if (s == 'paid') await super.order(order, made[order]!.$1, made[order]!.$2);
    }
    return s;
  }

  @override
  Future<Door> door(String event, String code) async {
    _line();
    return super.door(event, code);
  }

  @override
  Future<List<({String hash, String result, DateTime? used})>> sendScans(Door d, List<({String hash, DateTime at})> scans, String phone) async {
    _line();
    return super.sendScans(d, scans, phone);
  }

  @override
  Future<Wallet> wallet() async {
    await slowWallet?.future;
    return super.wallet();
  }
}

Future<AppStore> readyStore({CatalogueRepository catalogue = const DemoCatalogueRepository(), DemoAccountRepository? account, ShopRepository? shop, bool digital = true, PhoneFiles? files}) async {
  final who = account ?? MemoryAccount();
  final s = AppStore(catalogue: catalogue, account: who, shop: shop ?? DemoShopRepository(who), digital: digital, files: files, splash: Duration.zero);
  await s.ready;
  return s;
}

Account listener() => Account(name: 'Awa', email: 'awa@example.com');
Account artist({String state = 'approved'}) => Account(name: 'Awa', email: 'awa@example.com', artist: ArtistProfile(id: 'ar1', name: 'Awa', state: state));
