import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/phone_files.dart';
import '../data/repositories/account_repository.dart';
import '../data/repositories/catalogue_repository.dart';
import '../data/repositories/live_account_repository.dart';
import '../data/repositories/live_catalogue_repository.dart';
import '../data/repositories/live_shop_repository.dart';
import '../data/repositories/shop_repository.dart';
import '../data/repositories/studio_repository.dart';
import '../data/server.dart';
import 'areas/boost_area.dart';
import 'areas/cart_area.dart';
import 'areas/catalogue_area.dart';
import 'areas/distribution_area.dart';
import 'areas/door_area.dart';
import 'areas/library_area.dart';
import 'areas/offline_area.dart';
import 'areas/settings_area.dart';
import 'areas/shop_area.dart';
import 'areas/shows_area.dart';
import 'areas/store_base.dart';
import 'areas/studio_area.dart';
import 'areas/wallet_area.dart';

export 'areas/cart_area.dart' show CartArea;
export 'areas/shop_area.dart' show PayStep;
export 'areas/studio_area.dart' show SongUpload;

/// `flutter run --dart-define=MUSIC_DEMO=true` shows the invented catalogue.
const _demo = bool.fromEnvironment('MUSIC_DEMO');

/// Google Play does not let an app take MTN or Orange for songs, Premium, tips
/// and online shows, or point to another way to pay. So a phone build leaves
/// them out unless it is made with `--dart-define=MUSIC_DIGITAL=true`, which
/// must never be uploaded to Google Play.
const _digital = kIsWeb || _demo || bool.fromEnvironment('MUSIC_DIGITAL');
final catalogueRepositoryProvider = Provider<CatalogueRepository>((ref) => _demo ? const DemoCatalogueRepository() : LiveCatalogueRepository());
final accountRepositoryProvider = Provider<AccountRepository>((ref) => _demo ? DemoAccountRepository() : LiveAccountRepository());
final studioRepositoryProvider = Provider<StudioRepository?>((ref) => switch (ref.read(accountRepositoryProvider)) { final LiveAccountRepository a => LiveStudioRepository(a), _ => null });
final shopRepositoryProvider = Provider<ShopRepository>((ref) => switch (ref.read(accountRepositoryProvider)) {
      final LiveAccountRepository a => LiveShopRepository(a),
      final a => DemoShopRepository(a as DemoAccountRepository),
    });
final digitalProvider = Provider<bool>((ref) => _digital);
final storeProvider = ChangeNotifierProvider<AppStore>((ref) => AppStore(
      catalogue: ref.read(catalogueRepositoryProvider),
      account: ref.read(accountRepositoryProvider),
      studio: ref.read(studioRepositoryProvider),
      shop: ref.read(shopRepositoryProvider),
      digital: ref.read(digitalProvider),
    ));

enum LoadState { loading, ready, offline, failed }

/// The app's state. Each area lives in its own file under `areas/`, and talks
/// to the server through a repository.
class AppStore extends StoreBase
    with SettingsArea, CatalogueArea, StudioArea, LibraryArea, OfflineArea, WalletArea, CartArea, ShopArea, ShowsArea, DoorArea, DistributionArea, BoostArea {
  AppStore({
    CatalogueRepository catalogue = const DemoCatalogueRepository(),
    required AccountRepository account,
    required this.shop,
    this.studio,
    this.digital = true,
    PhoneFiles? files,
    this.splash = const Duration(milliseconds: 900),
    this.hurry = const Duration(seconds: 6),
  })  : _catalogue = catalogue,
        _account = account,
        files = files ?? PhoneFiles() {
    _tick = Timer.periodic(const Duration(seconds: 3), (_) => campaignTick());
    ready = start();
  }

  final CatalogueRepository _catalogue;
  final AccountRepository _account;

  @override
  final StudioRepository? studio;
  @override
  final ShopRepository shop;
  @override
  final PhoneFiles files;
  @override
  final bool digital;
  @override
  bool get canRelease => profile?.state == 'approved';

  /// Shortest time the splash stays up.
  final Duration splash;

  /// How long to wait for the server before showing what the phone kept.
  final Duration hurry;
  Timer? _tick, _later;

  AppUser? user;
  bool get loggedIn => user != null;

  /// The signed-in person's artist profile, whatever its state.
  ArtistProfile? profile;
  bool wantsArtist = false;

  /// Showing what the phone kept, because the server did not answer.
  bool behind = false;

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
    final shown = Future<void>.delayed(splash), fresh = _load();
    var result = LoadState.ready;
    try {
      _show(await fresh.timeout(hurry));
      behind = false;
    } catch (_) {
      if (await _showKept()) {
        behind = true;
        _catchUp(fresh);
      } else {
        try {
          _show(await fresh); // it may only have been slow
        } on OfflineException {
          result = LoadState.offline;
        } catch (_) {
          result = LoadState.failed;
        }
      }
    }
    await shown;
    if (disposed) return;
    loadState = result;
    if (result == LoadState.ready) {
      unawaited(_loadRest());
      for (final r in releases) {
        if (r.stores.values.any((v) => v != 'Live')) advanceStores(r);
      }
    }
    notifyListeners();
  }

  Future<(Catalogue, Account?)> _load() async => (await _catalogue.load(), await _restore());

  void _show((Catalogue, Account?) x) {
    _apply(x.$1);
    if (x.$2 != null) _enter(x.$2!);
  }

  Future<bool> _showKept() async {
    final c = await _catalogue.last();
    if (c == null || disposed) return false;
    _show((c, await _account.last()));
    return true;
  }

  /// The slow answer may still come. If not, asks again every now and then.
  Future<void> _catchUp(Future<(Catalogue, Account?)> fresh) async {
    final who = person;
    try {
      final x = await fresh;
      if (who != person || disposed) return;
      behind = false;
      _apply(x.$1);
      if (x.$2 != null) {
        _enter(x.$2!);
      } else if (user?.guest == false) {
        _clearPerson(); // signed out somewhere else
      }
      notifyListeners();
      unawaited(_loadRest());
    } catch (_) {
      _tryLater();
    }
  }

  void _tryLater() {
    behind = true;
    _later?.cancel();
    if (disposed) return;
    _later = Timer(const Duration(seconds: 20), () async {
      if (!await refresh()) _tryLater();
    });
  }

  void _apply(Catalogue c) {
    final first = releases.isEmpty && artists.isEmpty;
    applyCatalogue(c);
    prices = c.prices;
    if (first && !c.demo) clearDemoFigures();
    pruneCart();
  }

  /// Fetches the catalogue and the account again. Returns false if it can't.
  Future<bool> refresh() async {
    try {
      final c = await _catalogue.load();
      if (disposed) return true;
      _apply(c);
      await reloadAccount();
      behind = false;
      notifyListeners();
      return true;
    } on SignedOutException {
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> again() async {
    try {
      await reloadAccount();
    } on SignedOutException {
      // The welcome screen says so.
    } catch (_) {
      _tryLater();
    }
  }

  @override
  Future<Uri> songUrl(Track t) => t.file == null ? _catalogue.songUrl(t.id) : studio!.songUrl(t.file!);

  /// Called once enough of a song has been heard.
  Future<void> heard(Track t, Release r) async {
    if (demo) {
      t.plays++;
      return notifyListeners();
    }
    if (user == null || user!.guest || !LibraryArea.savable(t.id)) return;
    final who = person;
    for (var tries = 0; tries < 2; tries++) {
      try {
        if (await _account.played(t.id) && !disposed) {
          t.plays++;
          notifyListeners();
        }
        return;
      } on OfflineException {
        await Future<void>.delayed(const Duration(seconds: 15));
        if (who != person || disposed) return;
      } catch (_) {
        return; // a play that can't be counted must not disturb the music
      }
    }
  }

  /// Nobody has earned, liked or advertised anything in the live app yet.
  void clearDemoFigures() {
    campaigns.clear();
    likedT.clear();
    following.clear();
  }

  // ------------------------------------------------------------ the person

  Future<Account?> _restore() async {
    try {
      return await _account.restore();
    } on SignedOutException catch (e) {
      notice = e.message;
      return null;
    }
  }

  void _enter(Account a) {
    user = AppUser(a.name, a.email, a.artist == null ? 'listener' : 'artist');
    wantsArtist = a.wantsArtist;
    profile = a.artist;
    if (a.guest) return;
    likedT..clear()..addAll(a.tracks);
    likedR..clear()..addAll(a.releases);
    following..clear()..addAll(a.artists);
    playlists..clear()..addAll(a.playlists);
    ownedT..clear()..addAll(a.ownedTracks);
    ownedR..clear()..addAll(a.ownedReleases);
    tickets..clear()..addAll(a.tickets);
    premium = a.premium;
    student = a.student;
    owed = a.owed;
    watchOrders(a.paying);
    pruneCart();
    final p = a.artist;
    if (p == null) return;
    meId = p.id;
    me = artists.where((x) => x.id == p.id).firstOrNull ?? Artist(p.id, p.name, p.genre, p.city, p.followers, 0, p.bio, photo: p.photo);
    me..name = p.name..followers = demo ? me.followers : p.followers;
  }

  /// What the app can show without, so it never holds anything up.
  Future<void> _loadRest() async {
    if (user == null || user!.guest) return;
    _loadStudio();
    if (demo) return;
    final who = person;
    await findKept();
    if (who != person || disposed) return;
    if (!behind) unawaited(dropKept());
    unawaited(sendLeftScans());
    try {
      final played = await _account.recent();
      if (who != person || disposed) return;
      final here = [...recent];
      recent..clear()..addAll({...here, ...played}.take(8));
      notifyListeners();
    } catch (_) {
      // Only "recently played" is missing.
    }
  }

  void _loadStudio() {
    if (!canRelease) return;
    unawaited(loadOwn());
    unawaited(loadWallet());
    unawaited(loadShows());
  }

  /// Opens the app for whoever [who] signs in. What a guest saved on this
  /// phone joins their account.
  Future<void> _signIn(Future<Account> Function(AccountRepository) who) async {
    final a = await who(_account);
    final songs = likedT.difference(a.tracks), albums = likedR.difference(a.releases), artists = following.difference(a.artists);
    final lists = [...playlists];
    person++;
    _enter(a);
    if (!a.guest) {
      for (final (kind, set, extra) in [('track', likedT, songs), ('release', likedR, albums), ('artist', following, artists)]) {
        final ids = extra.where(LibraryArea.savable).toList();
        if (ids.isEmpty) continue;
        set.addAll(ids);
        sync((r) => r.save(kind, ids, true), () => set.removeAll(ids));
      }
      for (final p in lists) {
        playlists.add(p);
        sync((r) => r.savePlaylist(p.id, p.name, p.ids.where(LibraryArea.savable).toList()), () => playlists.remove(p));
      }
    }
    notifyListeners();
    unawaited(_loadRest());
  }

  Future<void> continueAsGuest() => _signIn((r) => r.continueAsGuest());
  Future<void> signIn(String email, String password) => _signIn((r) => r.signIn(email, password));
  Future<void> signInWithGoogle() => _signIn((r) => r.signInWithGoogle());
  Future<void> confirmSignUp(String email, String code) => _signIn((r) => r.confirmSignUp(email, code));
  Future<void> setNewPassword(String password) => _signIn((r) => r.setNewPassword(password));

  /// Back to the welcome screen to sign in, keeping what the guest saved.
  void leaveGuest() {
    user = null;
    notifyListeners();
  }

  /// Leaves nothing of this person on the phone.
  void _clearPerson() {
    person++;
    user = null;
    profile = null;
    wantsArtist = false;
    clearDemoFigures();
    clearMade();
    clearStudio();
    clearShop();
    clearWallet();
    clearShows();
    closeDoor();
    unawaited(forgetKept());
    for (final set in [likedR, ownedT, ownedR]) {
      set.clear();
    }
    recent.clear();
    tickets.clear();
    playlists.clear();
    premium = null;
    quality = 'auto';
    set['saver'] = false;
  }

  Future<void> signOut() async {
    await _saving; // let the last like arrive
    _clearPerson();
    notifyListeners();
    await _account.signOut();
  }

  void _signedOut(SignedOutException e) {
    _clearPerson();
    say(e.message);
  }

  @override
  Future<void> reloadAccount() async {
    if (user == null || user!.guest) return;
    await _saving;
    final who = person;
    try {
      final a = await _account.reload();
      if (who != person || disposed) return;
      _enter(a);
      me.listeners = ownListeners;
      notifyListeners();
      unawaited(dropKept());
      _loadStudio();
    } on SignedOutException catch (e) {
      if (who == person && !disposed) _signedOut(e);
      rethrow;
    }
  }

  Future<void> rename(String name) async {
    await _account.rename(name);
    await reloadAccount();
  }

  Future<void> applyAsArtist({required String name, required String genre, required String city, required String bio}) async {
    await _account.applyAsArtist(name: name, genre: genre, city: city, bio: bio);
    await reloadAccount();
  }

  Future<void> deleteMusicData() async {
    await _saving;
    await _account.deleteMusicData();
    _clearPerson();
    notifyListeners();
  }

  Future<void> requestAccountDeletion() => _account.requestAccountDeletion();

  Future<void> _saving = Future.value();

  /// Completes when every change made so far is saved or taken back.
  Future<void> get settled => _saving;

  @override
  void sync(Future<void> Function(AccountRepository account) save, void Function() undo) {
    if (user == null || user!.guest) return;
    final who = person;
    _saving = _saving.then((_) async {
      if (who != person || disposed) return;
      try {
        await save(_account);
      } on SignedOutException catch (e) {
        if (who == person && !disposed) _signedOut(e);
      } catch (e) {
        if (who != person || disposed) return;
        undo();
        say(e is ServerException && e.status == 422 ? e.message : 'Could not save that. Check your connection.');
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _later?.cancel();
    super.dispose();
  }
}
