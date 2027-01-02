import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repositories/account_repository.dart';
import '../data/repositories/catalogue_repository.dart';
import '../data/repositories/live_account_repository.dart';
import '../data/repositories/live_catalogue_repository.dart';
import '../data/repositories/studio_repository.dart';
import '../data/server.dart';
import 'areas/boost_area.dart';
import 'areas/cart_area.dart';
import 'areas/catalogue_area.dart';
import 'areas/distribution_area.dart';
import 'areas/events_area.dart';
import 'areas/library_area.dart';
import 'areas/royalties_area.dart';
import 'areas/settings_area.dart';
import 'areas/store_base.dart';
import 'areas/studio_area.dart';
import 'areas/wallet_area.dart';

export 'areas/cart_area.dart' show Receipt;
export 'areas/studio_area.dart' show SongUpload;

/// `flutter run --dart-define=MUSIC_DEMO=true` shows the invented catalogue.
const _demo = bool.fromEnvironment('MUSIC_DEMO');
final catalogueRepositoryProvider = Provider<CatalogueRepository>((ref) => _demo ? const DemoCatalogueRepository() : LiveCatalogueRepository());
final accountRepositoryProvider = Provider<AccountRepository>((ref) => _demo ? DemoAccountRepository() : LiveAccountRepository());
final studioRepositoryProvider = Provider<StudioRepository?>((ref) => switch (ref.read(accountRepositoryProvider)) { final LiveAccountRepository a => LiveStudioRepository(a), _ => null });
final storeProvider = ChangeNotifierProvider<AppStore>((ref) => AppStore(
      catalogue: ref.read(catalogueRepositoryProvider),
      account: ref.read(accountRepositoryProvider),
      studio: ref.read(studioRepositoryProvider),
    ));

enum LoadState { loading, ready, offline, failed }

/// The app's state. Each area lives in its own file under `areas/`; the ones
/// that need a server get a repository, starting with catalogue and account.
class AppStore extends StoreBase
    with SettingsArea, CatalogueArea, StudioArea, LibraryArea, WalletArea, CartArea, DistributionArea, BoostArea, EventsArea, RoyaltiesArea {
  AppStore({
    CatalogueRepository catalogue = const DemoCatalogueRepository(),
    required AccountRepository account,
    this.studio,
    this.splash = const Duration(milliseconds: 900),
  })  : _catalogue = catalogue,
        _account = account {
    _tick = Timer.periodic(const Duration(seconds: 3), (_) => campaignTick());
    ready = start();
  }

  final CatalogueRepository _catalogue;
  final AccountRepository _account;

  @override
  final StudioRepository? studio;
  @override
  bool get canRelease => profile?.state == 'approved';

  /// Shortest time the splash stays up.
  final Duration splash;
  Timer? _tick;

  AppUser? user;
  bool get loggedIn => user != null;

  /// The signed-in person's artist profile, whatever its state.
  ArtistProfile? profile;
  bool wantsArtist = false;

  /// Said once at the bottom of the screen, then cleared.
  String? notice;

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
      final a = await _restore();
      if (a != null) _enter(a);
    } on OfflineException {
      result = LoadState.offline;
    } catch (_) {
      result = LoadState.failed;
    }
    await shown;
    if (disposed) return;
    loadState = result;
    unawaited(_loadRest());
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

  /// Fetches the catalogue and the account again. Returns false if it can't.
  Future<bool> refresh() async {
    try {
      final c = await _catalogue.load();
      if (disposed) return true;
      _apply(c);
      await reloadAccount();
      notifyListeners();
      return true;
    } on SignedOutException {
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Uri> songUrl(Track t) => t.file == null ? _catalogue.songUrl(t.id) : studio!.songUrl(t.file!);

  /// Called once enough of a song has been heard.
  Future<void> heard(Track t, Release r) async {
    if (demo) return onStream(t, r);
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
    avail = pending = 0;
    earn.updateAll((_, __) => 0);
    ledger.clear();
    methods.clear();
    campaigns.clear();
    likedT.clear();
    following.clear();
    kyc = 'Not started';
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
    final p = a.artist;
    if (p == null) return;
    meId = p.id;
    me = artists.where((x) => x.id == p.id).firstOrNull ?? Artist(p.id, p.name, p.genre, p.city, p.followers, 0, p.bio, photo: p.photo);
    me..name = p.name..followers = demo ? me.followers : p.followers;
  }

  /// What the app can show without, so it never holds anything up.
  Future<void> _loadRest() async {
    if (user == null || user!.guest || demo) return;
    final who = person;
    unawaited(loadOwn());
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
    for (final set in [likedR, ownedT, ownedR]) {
      set.clear();
    }
    recent.clear();
    tickets.clear();
    playlists.clear();
    cart.clear();
    doors.clear();
    plan = 'free';
    premiumTier = 'individual';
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
    notice = e.message;
    notifyListeners();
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
      unawaited(loadOwn());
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
        notice = e is ServerException && e.status == 422 ? e.message : 'Could not save that. Check your connection.';
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
