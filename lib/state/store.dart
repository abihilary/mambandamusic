import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fmt.dart';
import '../data/models.dart';
import '../data/seed.dart';

final storeProvider = ChangeNotifierProvider<AppStore>((ref) => AppStore());

class Receipt {
  final int total, tickets, music;
  final bool plan;
  final List<CartLine> lines;
  Receipt(this.total, this.tickets, this.music, this.plan, this.lines);
}

/// Single source of truth for the app. In production this becomes repositories
/// talking to a backend (Supabase/Firebase/own API); the screens would not change.
class AppStore extends ChangeNotifier {
  AppStore() {
    _tick = Timer.periodic(const Duration(seconds: 3), (_) => _campaignTick());
    for (final r in releases) {
      if (r.stores.values.any((v) => v != 'Live')) advanceStores(r);
    }
    _restore();
  }
  Timer? _tick;
  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  // ---------- session ----------
  AppUser? user;
  bool get loggedIn => user != null;
  bool sessionReady = false;
  Future<void> _restore() async {
    final started = DateTime.now();
    try {
      final p = await SharedPreferences.getInstance();
      final n = p.getString('user.name');
      if (n != null) {
        user = AppUser(n, p.getString('user.phone') ?? '', p.getString('user.role') ?? 'listener');
        if (user!.role == 'artist') me.name = n;
      }
    } catch (_) {
      // Let the app continue to the welcome screen if session storage is unavailable.
    } finally {
      const splashDuration = Duration(milliseconds: 900);
      final remaining = splashDuration - DateTime.now().difference(started);
      if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      sessionReady = true;
      notifyListeners();
    }
  }

  Future<void> signIn(AppUser u) async {
    user = u;
    if (u.role == 'artist') me.name = u.name;
    final p = await SharedPreferences.getInstance();
    await p.setString('user.name', u.name);
    await p.setString('user.phone', u.phone);
    await p.setString('user.role', u.role);
    notifyListeners();
  }

  Future<void> signOut() async {
    user = null;
    cart.clear();
    final p = await SharedPreferences.getInstance();
    await p.remove('user.name');
    notifyListeners();
  }

  // ---------- settings ----------
  String cur = 'XAF', plan = 'free', premiumTier = 'individual', quality = 'auto';
  final Map<String, bool> set = {'autoplay': true, 'saver': false, 'normalize': true, 'nNew': true, 'nTix': true, 'nSms': true, 'priv': false};
  bool get prem => plan == 'premium';
  int get kbps => plan == 'free' ? (quality == '64' ? 64 : 128) : (quality == 'auto' ? 320 : int.parse(quality));
  String money(num v) => cur == 'XAF' ? '${fmtN(v)} FCFA' : '\$${(v / kUsdRate).toStringAsFixed(2)}';
  void toggleCur() { cur = cur == 'XAF' ? 'USD' : 'XAF'; notifyListeners(); }
  void setQuality(String q) { quality = q; notifyListeners(); }
  void toggleSet(String k) {
    set[k] = !(set[k] ?? false);
    if (k == 'saver') quality = set[k]! ? '64' : 'auto';
    notifyListeners();
  }

  // ---------- catalogue ----------
  final List<Artist> artists = seedArtists();
  final List<Release> releases = seedReleases();
  final List<EventItem> events = seedEvents();
  final List<Playlist> moods = seedMoods();
  final List<ReelPost> reels = seedReels();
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
  Artist artist(String id) => artists.firstWhere((a) => a.id == id, orElse: () => artists.first);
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

  // ---------- listener library ----------
  final Set<String> likedT = {'r5t2', 'r1t3'}, likedR = {}, following = {'ar2'}, ownedT = {}, ownedR = {};
  final List<String> recent = [];
  final List<TicketItem> tickets = [];
  final List<Playlist> playlists = [];
  final List<Track> local = [];
  final Release localRelease = Release(id: 'local', artistId: 'local', title: 'On this device', type: RType.album, genre: 'World', year: 2026, tracks: [], local: true);
  void toggleLikeT(String id) { likedT.contains(id) ? likedT.remove(id) : likedT.add(id); notifyListeners(); }
  void toggleLikeR(String id) { likedR.contains(id) ? likedR.remove(id) : likedR.add(id); notifyListeners(); }
  void toggleFollow(String id) { following.contains(id) ? following.remove(id) : following.add(id); notifyListeners(); }
  bool owns(Track t, Release r) => ownedT.contains(t.id) || ownedR.contains(r.id);
  void addRecent(Release r) {
    if (r.local || !releases.contains(r)) return;
    recent..remove(r.id)..insert(0, r.id);
    if (recent.length > 8) recent.removeLast();
  }

  /// Returns number of files added; callers pass real paths from file_picker.
  Future<int> addLocalFiles(List<({String path, String name, int sec})> files) async {
    for (final f in files) {
      local.add(Track('lc${local.length}${DateTime.now().microsecondsSinceEpoch}', f.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' '), f.sec, 0, path: f.path));
    }
    notifyListeners();
    return files.length;
  }
  void removeLocal(String id) { local.removeWhere((t) => t.id == id); notifyListeners(); }
  Playlist newPlaylist(String name, [String? firstTrack]) {
    final p = Playlist('pl${playlists.length}${Random().nextInt(9999)}', name, firstTrack == null ? null : [firstTrack]);
    playlists.add(p);
    notifyListeners();
    return p;
  }
  void addToPlaylist(Playlist p, String trackId) { if (!p.ids.contains(trackId)) p.ids.add(trackId); notifyListeners(); }
  void removeFromPlaylist(Playlist p, String trackId) { p.ids.remove(trackId); notifyListeners(); }
  void deletePlaylist(Playlist p) { playlists.remove(p); notifyListeners(); }

  // ---------- cart + checkout ----------
  final List<CartItem> cart = [];
  int get cartCount => cart.fold(0, (a, c) => a + c.qty);
  String? addTrack(String id) {
    final x = trackById(id)!;
    if (owns(x.$1, x.$2)) return 'You already own this song';
    if (cart.any((c) => c.kind == 'track' && c.ref == id)) return 'Already in your cart';
    cart.add(CartItem('track', id));
    notifyListeners();
    return null;
  }
  String? addRelease(String id) {
    if (ownedR.contains(id)) return 'You already own this';
    if (cart.any((c) => c.kind == 'release' && c.ref == id)) return null;
    final r = rel(id)!;
    cart.removeWhere((c) => c.kind == 'track' && r.tracks.any((t) => t.id == c.ref));
    cart.add(CartItem('release', id));
    notifyListeners();
    return null;
  }
  void addTickets(String evId, Map<String, int> qty) {
    qty.forEach((tier, q) {
      if (q <= 0) return;
      final ex = cart.where((c) => c.kind == 'ticket' && c.ref == evId && c.tier == tier).firstOrNull;
      if (ex != null) { ex.qty = q; } else { cart.add(CartItem('ticket', evId, tier: tier, qty: q)); }
    });
    notifyListeners();
  }
  void addTip(String artistId, int amt) { cart.add(CartItem('tip', artistId, amt: amt)); notifyListeners(); }
  void addPlan([String optionId = 'individual']) {
    if (prem) return;
    final option = premiumOption(optionId);
    cart.removeWhere((item) => item.kind == 'plan');
    cart.add(CartItem('plan', option.id));
    notifyListeners();
  }
  void removeCart(CartItem c) { cart.remove(c); notifyListeners(); }

  List<CartLine> get lines => cart.map((c) {
        switch (c.kind) {
          case 'track':
            final x = trackById(c.ref)!;
            return CartLine(c, x.$1.title, 'Song by ${artist(x.$2.artistId).name}', x.$1.price, x.$2.id);
          case 'release':
            final r = rel(c.ref)!;
            return CartLine(c, r.title, '${r.type.label} by ${artist(r.artistId).name}', r.price, r.id);
          case 'ticket':
            final e = ev(c.ref)!;
            final t = e.tiers.firstWhere((t) => t.id == c.tier);
            return CartLine(c, e.title, '${t.name} ticket, ${fmtDate(e.date)}', t.price, 'ev${e.id}', ticket: true);
          case 'tip':
            return CartLine(c, 'Tip for ${artist(c.ref).name}', 'Goes straight to the artist', c.amt, 'av${c.ref}');
          default:
            final option = premiumOption(c.ref);
            return CartLine(c, 'Mambanda Premium ${option.name}', '${option.accounts}, billed monthly', option.price, 'prem_${option.id}');
        }
      }).toList();
  int get subTotal => lines.fold(0, (a, l) => a + l.total);
  int get bookingFee => (lines.where((l) => l.ticket).fold(0, (a, l) => a + l.total) * .05).round();
  int get cartTotal => subTotal + bookingFee;

  Receipt fulfill() {
    final L = lines, total = cartTotal;
    var tk = 0, mu = 0, pl = false;
    for (final c in cart) {
      switch (c.kind) {
        case 'track':
          final x = trackById(c.ref)!;
          ownedT.add(c.ref); x.$2.sales++; mu++;
          if (x.$2.artistId == kMe) { final n = (x.$1.price * .88).round(); earn['sales'] = earn['sales']! + n; ledgerAdd('Song sale, ${x.$1.title}', n, 'sales', pending: true); }
        case 'release':
          final r = rel(c.ref)!;
          ownedR.add(r.id); r.sales++; mu++;
          if (r.artistId == kMe) { final n = (r.price * .88).round(); earn['sales'] = earn['sales']! + n; ledgerAdd('${r.type.label} sale, ${r.title}', n, 'sales', pending: true); }
        case 'ticket':
          final e = ev(c.ref)!; final t = e.tiers.firstWhere((t) => t.id == c.tier);
          for (var i = 0; i < c.qty; i++) {
            tickets.insert(0, TicketItem('MMB-${_code(4)}-${1000 + Random().nextInt(9000)}', e.id, t.id, t.price));
          }
          t.sold = min(t.cap, t.sold + c.qty); tk += c.qty;
          if (e.artistId == kMe) { final n = (t.price * c.qty * .97).round(); earn['tickets'] = earn['tickets']! + n; ledgerAdd('Ticket sales, ${e.title} (x${c.qty})', n, 'tickets', pending: true); }
        case 'tip':
          if (c.ref == kMe) { final n = (c.amt * .95).round(); earn['tips'] = earn['tips']! + n; ledgerAdd('Fan tip', n, 'tips', pending: true); }
        default:
          plan = 'premium'; premiumTier = premiumOption(c.ref).id; pl = true;
      }
    }
    cart.clear();
    notifyListeners();
    return Receipt(total, tk, mu, pl, L);
  }

  String _code(int n) { const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; final r = Random(); return List.generate(n, (_) => a[r.nextInt(a.length)]).join(); }

  // ticket actions
  void transferTicket(TicketItem t) { t.status = 'transferred'; notifyListeners(); }
  void listTicket(TicketItem t) { t.status = 'listed'; notifyListeners(); }
  void unlistTicket(TicketItem t) { t.status = 'valid'; notifyListeners(); }

  // ---------- wallet ----------
  int avail = 73700, pending = 14500;
  final Map<String, int> earn = {'streams': 39400, 'sales': 62500, 'tickets': 73800, 'tips': 12700};
  int get totalEarn => earn.values.fold(0, (a, b) => a + b);
  late final List<LedgerEntry> ledger = [
    LedgerEntry('l1', 'Ticket sales, Album launch', 17000, 'tickets', DateTime.now().subtract(const Duration(hours: 2))),
    LedgerEntry('l2', 'Album sale, Midnight In Douala (x3)', 3960, 'sales', DateTime.now().subtract(const Duration(hours: 26))),
    LedgerEntry('l3', 'Payout to MTN MoMo 8834', -60000, 'payout', DateTime.now().subtract(const Duration(days: 3))),
    LedgerEntry('l4', 'Fan tips (12 tips)', 4600, 'tips', DateTime.now().subtract(const Duration(days: 4))),
    LedgerEntry('l5', 'Stream royalties, week 47', 9750, 'streams', DateTime.now().subtract(const Duration(days: 6))),
    LedgerEntry('l6', 'Distribution fee, all stores plan', -10000, 'fee', DateTime.now().subtract(const Duration(days: 8))),
  ];
  final List<PayoutMethod> methods = [
    PayoutMethod('m1', 'MTN MoMo', '670 *** 834', 'Jules Mbarga', def: true),
    PayoutMethod('m2', 'Orange Money', '690 *** 123', 'Jules Mbarga'),
    PayoutMethod('m3', 'Bank', 'Afriland First Bank ... 4590', 'Jules Mbarga'),
  ];
  String kyc = 'Verified';

  void ledgerAdd(String desc, int amt, String kind, {bool pending = false}) {
    ledger.insert(0, LedgerEntry('l${DateTime.now().microsecondsSinceEpoch}', desc, amt, kind, DateTime.now()));
    if (amt > 0 && pending) {
      this.pending += amt;
      Timer(const Duration(seconds: 15), () { this.pending = max(0, this.pending - amt); avail += amt; notifyListeners(); }); // 24 h in production
    } else {
      avail += amt;
    }
    notifyListeners();
  }

  int withdrawFee(int amt, PayoutMethod m) => m.type == 'Bank' ? 250 : max(50, (amt * .015).round());
  String? withdraw(int amt, PayoutMethod m) {
    if (amt < 2000) return 'The minimum withdrawal is ${money(2000)}.';
    if (amt > avail) return 'You only have ${money(avail)} available. Money still clearing cannot be withdrawn yet.';
    if (amt > 1000000) return 'The monthly limit is ${money(1000000)}.';
    ledgerAdd('Payout to ${m.type} ${m.num.substring(max(0, m.num.length - 4))} (fee ${money(withdrawFee(amt, m))})', -amt, 'payout');
    return null;
  }
  void addMethod(PayoutMethod m) { methods.add(m); notifyListeners(); }
  void setDefaultMethod(PayoutMethod m) { for (final x in methods) { x.def = x == m; } notifyListeners(); }
  void removeMethod(PayoutMethod m) { final was = m.def; methods.remove(m); if (was && methods.isNotEmpty) methods.first.def = true; notifyListeners(); }

  // ---------- distribution (Mambanda Distribute) ----------
  static const distFees = {'mambanda': 0, 'all': 10000, 'managed': 50000};
  Release publish(Release r, {required bool wasDraft}) {
    final fee = distFees[r.plan] ?? 0;
    if (fee > 0) ledgerAdd('Distribution fee, ${r.plan == 'managed' ? 'Managed launch' : 'All stores'}, ${r.title}', -fee, 'fee');
    final future = r.date.difference(DateTime.now()).inHours > 24;
    r.status = r.plan == 'mambanda' ? (future ? 'Scheduled' : 'Live') : 'In review';
    if (r.plan != 'mambanda') { for (final s in kStores) { r.stores[s] = 'Submitted'; } advanceStores(r); }
    final i = releases.indexWhere((x) => x.id == r.id);
    if (i >= 0) { releases[i] = r; } else { releases.insert(0, r); }
    notifyListeners();
    return r;
  }
  void saveDraft(Release r) {
    r.status = 'Draft';
    final i = releases.indexWhere((x) => x.id == r.id);
    if (i >= 0) { releases[i] = r; } else { releases.insert(0, r); }
    notifyListeners();
  }
  void deleteRelease(Release r) { releases.remove(r); notifyListeners(); }
  String? upgradeDistribution(Release r, String plan) {
    final fee = distFees[plan]!;
    if (fee > avail) return 'Your wallet has ${money(avail)}. You need ${money(fee)}.';
    ledgerAdd('Distribution fee, ${plan == 'managed' ? 'Managed launch' : 'All stores'}, ${r.title}', -fee, 'fee');
    r.plan = plan;
    for (final s in kStores) { r.stores[s] = 'Submitted'; }
    advanceStores(r);
    notifyListeners();
    return null;
  }

  void advanceStores(Release r) {
    var k = 0;
    for (final s in kStores) {
      final cur = r.stores[s];
      k++;
      if (cur == 'Live') continue;
      var t1 = 0;
      if (cur == 'Submitted') {
        t1 = 2500 + k * 700;
        Timer(Duration(milliseconds: t1), () { if (r.stores[s] == 'Submitted') { r.stores[s] = 'In review'; notifyListeners(); } });
      }
      Timer(Duration(milliseconds: t1 + 4500 + k * 1100), () {
        r.stores[s] = 'Live';
        if (r.stores.values.every((v) => v == 'Live') && r.status != 'Draft') r.status = 'Live';
        notifyListeners();
      });
    }
  }

  // ---------- Mambanda Boost (campaigns) ----------
  final List<Campaign> campaigns = [
    Campaign(id: 'c1', name: 'Midnight In Douala launch', goal: 'Streams', target: 'r1', place: ['home', 'tiktok', 'audio'], budget: 24000, days: 14, spent: 9700, impr: 18420, clicks: 412, conv: 38, link: 'mamb.link/me/midnight-launch'),
    Campaign(id: 'c2', name: 'Album launch tickets', goal: 'Tickets', target: 'e1', place: ['meta'], budget: 16000, days: 10, spent: 16000, impr: 22100, clicks: 690, conv: 71, status: 'Ended', link: 'mamb.link/me/album-tickets'),
  ];
  ({int impr, int clicks, int res, int flat}) estimate(List<String> place, int budget, String goal) {
    final ps = kPlacements.where((p) => place.contains(p.key)).toList();
    final flat = ps.fold(0, (a, p) => a + p.flat);
    final cp = ps.where((p) => p.cpm > 0).toList();
    final rem = max(0, budget - flat);
    var impr = 0.0;
    for (final p in cp) { impr += rem / cp.length / p.cpm * 1000; }
    if (ps.any((p) => p.flat > 0)) impr += 4000;
    final rate = {'Streams': .35, 'Sales': .05, 'Tickets': .08, 'Followers': .2}[goal] ?? .1;
    final clicks = impr * .018;
    return (impr: impr.round(), clicks: clicks.round(), res: (clicks * rate).round(), flat: flat);
  }
  String? createCampaign(Campaign c, {required bool fromWallet}) {
    if (fromWallet && c.budget > avail) return 'Your wallet has ${money(avail)}. Lower the budget or pay with MoMo.';
    if (fromWallet) ledgerAdd('Campaign budget, ${c.name}', -c.budget, 'ads');
    campaigns.insert(0, c);
    notifyListeners();
    return null;
  }
  void toggleCampaign(Campaign c) { c.status = c.status == 'Running' ? 'Paused' : 'Running'; notifyListeners(); }
  int endCampaign(Campaign c) {
    final back = max(0, c.budget - c.spent);
    c.status = 'Ended';
    if (back > 0) ledgerAdd('Unspent budget returned, ${c.name}', back, 'ads');
    notifyListeners();
    return back;
  }
  void _campaignTick() {
    var ch = false;
    final r = Random();
    for (final c in campaigns) {
      if (c.status != 'Running') continue;
      ch = true;
      final x = r.nextDouble();
      c.impr += 15 + (x * 40).round();
      if (x < .5) c.clicks += x < .15 ? 2 : 1;
      if (x < .12) c.conv++;
      c.spent = min(c.budget, c.spent + (c.budget / 260).round());
      if (c.spent >= c.budget) c.status = 'Ended';
    }
    if (ch) notifyListeners();
  }
  void adImpression() {
    for (final c in campaigns) {
      if (c.status == 'Running' && c.place.contains('audio')) { c.impr++; c.spent += 2; break; }
    }
  }

  // ---------- organiser events ----------
  void createEvent(EventItem e) { events.insert(0, e); notifyListeners(); }
  int advanceAvailable(EventItem e) => (e.gross * .97 * .5).round() - e.advance;
  void takeAdvance(EventItem e) {
    final amt = advanceAvailable(e), fee = (amt * .03).round();
    e.advance += amt;
    ledgerAdd('Early payout, ${e.title} (fee ${money(fee)})', amt - fee, 'tickets');
  }
  final Map<String, DoorState> doors = {};
  DoorState door(String evId) => doors.putIfAbsent(evId, () => DoorState());
  List<String> doorPool(EventItem e) => List.generate(5, (i) => 'MMB-D${i + 1}-${hashStr('${e.id}${i + 1}') % 9000 + 1000}');
  String scan(EventItem e, String raw) {
    final code = raw.trim().toUpperCase();
    final d = door(e.id);
    String res;
    final mineT = tickets.where((t) => t.evId == e.id && t.code == code && t.status == 'valid').isNotEmpty;
    if (d.used.contains(code)) {
      res = 'Already used';
    } else if (doorPool(e).contains(code) || mineT) {
      res = 'Valid';
      d.used.add(code);
      if (d.offline) d.queue.add(code);
    } else {
      res = 'Not a ticket for this event';
    }
    d.log.insert(0, (code: code, res: res, t: DateTime.now(), queued: res == 'Valid' && d.offline));
    notifyListeners();
    return res;
  }
  void syncDoor(EventItem e) { final d = door(e.id); d.queue.clear(); notifyListeners(); }
  void setDoorOffline(EventItem e, bool v) { door(e.id).offline = v; notifyListeners(); }

  // ---------- royalties ----------
  void onStream(Track t, Release r) {
    t.plays++;
    final rate = prem ? 3 : 1;
    if (r.artistId == kMe) {
      earn['streams'] = earn['streams']! + rate;
      pending += rate;
      final day = DateTime.now();
      final i = ledger.indexWhere((l) => l.kind == 'streams' && l.desc.startsWith('Stream royalties today') && day.difference(l.t).inHours < 24);
      if (i >= 0) { ledger[i].amt += rate; } else { ledger.insert(0, LedgerEntry('ls${day.microsecondsSinceEpoch}', 'Stream royalties today', rate, 'streams', day)); }
    }
    notifyListeners();
  }
}
