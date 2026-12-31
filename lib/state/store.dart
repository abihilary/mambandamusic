import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repositories/catalogue_repository.dart';
import '../data/repositories/live_catalogue_repository.dart';
import '../data/repositories/session_repository.dart';
import 'areas/boost_area.dart';
import 'areas/cart_area.dart';
import 'areas/catalogue_area.dart';
import 'areas/distribution_area.dart';
import 'areas/events_area.dart';
import 'areas/library_area.dart';
import 'areas/royalties_area.dart';
import 'areas/settings_area.dart';
import 'areas/store_base.dart';
import 'areas/wallet_area.dart';

export 'areas/cart_area.dart' show Receipt;

/// `flutter run --dart-define=MUSIC_DEMO=true` shows the invented catalogue.
const _demo = bool.fromEnvironment('MUSIC_DEMO');
final catalogueRepositoryProvider = Provider<CatalogueRepository>((ref) => _demo ? const DemoCatalogueRepository() : LiveCatalogueRepository());
final sessionRepositoryProvider = Provider<SessionRepository>((ref) => const LocalSessionRepository());
final storeProvider = ChangeNotifierProvider<AppStore>((ref) => AppStore(
      catalogue: ref.read(catalogueRepositoryProvider),
      session: ref.read(sessionRepositoryProvider),
    ));

enum LoadState { loading, ready, offline, failed }

/// The app's state. Each area lives in its own file under `areas/`; the ones
/// that need a server get a repository, starting with catalogue and session.
class AppStore extends StoreBase
    with SettingsArea, CatalogueArea, LibraryArea, WalletArea, CartArea, DistributionArea, BoostArea, EventsArea, RoyaltiesArea {
  AppStore({
    CatalogueRepository catalogue = const DemoCatalogueRepository(),
    SessionRepository session = const LocalSessionRepository(),
    this.splash = const Duration(milliseconds: 900),
  })  : _catalogue = catalogue,
        _session = session {
    _tick = Timer.periodic(const Duration(seconds: 3), (_) => campaignTick());
    ready = start();
  }

  final CatalogueRepository _catalogue;
  final SessionRepository _session;

  /// Shortest time the splash stays up.
  final Duration splash;
  Timer? _tick;

  AppUser? user;
  bool get loggedIn => user != null;

  LoadState loadState = LoadState.loading;
  bool get sessionReady => loadState == LoadState.ready;

  /// Completes when the current load ends, whatever the result.
  late Future<void> ready;

  void retry() {
    if (loadState == LoadState.loading) return;
    ready = start();
  }

  Future<void> start() async {
    loadState = LoadState.loading;
    notifyListeners();
    final shown = Future<void>.delayed(splash);
    var result = LoadState.ready;
    try {
      _apply(await _catalogue.load());
      user = await _readSession();
      if (user?.role == 'artist') me.name = user!.name;
    } on OfflineException {
      result = LoadState.offline;
    } catch (_) {
      result = LoadState.failed;
    }
    await shown;
    if (disposed) return;
    loadState = result;
    if (result == LoadState.ready) {
      for (final r in releases) {
        if (r.stores.values.any((v) => v != 'Live')) advanceStores(r);
      }
    }
    notifyListeners();
  }

  void _apply(Catalogue c) {
    final first = releases.isEmpty && artists.isEmpty;
    applyCatalogue(c);
    prices = c.prices;
    if (first && !c.demo) clearDemoFigures();
    pruneCart();
  }

  /// Fetches the catalogue again. Returns false, changing nothing, if it can't.
  Future<bool> refresh() async {
    try {
      final c = await _catalogue.load();
      if (disposed) return true;
      _apply(c);
      if (user?.role == 'artist') me.name = user!.name;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Uri> songUrl(Track t) => _catalogue.songUrl(t.id);

  /// Nobody has earned, liked or advertised anything in the live app yet.
  void clearDemoFigures() {
    avail = pending = 0;
    earn.updateAll((_, __) => 0);
    ledger.clear();
    methods.clear();
    campaigns.clear();
    likedT.clear();
    following.clear();
    kyc = 'Not started';
  }

  /// Unreadable session storage means signing in again, not a blocked app.
  Future<AppUser?> _readSession() async {
    try {
      return await _session.read();
    } catch (_) {
      return null;
    }
  }

  Future<void> signIn(AppUser u) async {
    user = u;
    if (u.role == 'artist') me.name = u.name;
    await _session.save(u);
    notifyListeners();
  }

  Future<void> signOut() async {
    user = null;
    cart.clear();
    await _session.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
