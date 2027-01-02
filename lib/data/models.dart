enum RType { single, ep, album }

class PremiumOption {
  const PremiumOption({required this.id, required this.name, required this.accounts, required this.price});
  final String id, name, accounts;
  final int price;
}

/// Prices and fees. The admin panel sets them; these are the starting values.
class Prices {
  const Prices([this._set = const {}]);
  Prices.fromSettings(Map<String, num> settings) : this(settings);
  final Map<String, num> _set;
  num _v(String key, num start) => _set[key] ?? start;

  num get musicFeePct => _v('music_fee_pct', 12);
  num get bookingFeePct => _v('booking_fee_pct', 5);
  int get minWithdrawal => _v('min_withdrawal', 2000).round();
  int get monthlyWithdrawal => _v('monthly_withdrawal_limit', 1000000).round();
  double get artistShare => 1 - musicFeePct / 100;
  int bookingFee(int tickets) => (tickets * bookingFeePct / 100).round();

  /// Fee in FCFA for each distribution plan.
  Map<String, int> get distribution => {'mambanda': 0, 'all': _v('distribution_all', 10000).round(), 'managed': _v('distribution_managed', 50000).round()};

  List<PremiumOption> get premium => [
        PremiumOption(id: 'individual', name: 'Individual', accounts: '1 Premium account', price: _v('premium_individual', 1000).round()),
        PremiumOption(id: 'student', name: 'Student', accounts: '1 discounted Premium account', price: _v('premium_student', 500).round()),
        PremiumOption(id: 'duo', name: 'Duo', accounts: '2 Premium accounts', price: _v('premium_duo', 1500).round()),
        PremiumOption(id: 'family', name: 'Family', accounts: 'Up to 6 Premium accounts', price: _v('premium_family', 2500).round()),
      ];
  PremiumOption option(String id) => premium.firstWhere((o) => o.id == id, orElse: () => premium.first);
}

/// A percentage without a needless ".0".
String pct(num v) => v == v.roundToDouble() ? '${v.round()}%' : '$v%';

/// One item at the top of Home, opening a release or a show.
class HomeSlot {
  const HomeSlot({required this.title, this.subtitle = '', this.sponsored = false, this.releaseId, this.eventId});
  final String title, subtitle;
  final bool sponsored;
  final String? releaseId, eventId;
}

extension RTypeX on RType {
  String get label => switch (this) { RType.single => 'Single', RType.ep => 'EP', RType.album => 'Album' };
  int get basePrice => switch (this) { RType.single => 300, RType.ep => 1000, RType.album => 1500 };
}

class AppUser {
  String name, email, role; // role: listener | artist
  AppUser(this.name, this.email, this.role);
  bool get guest => email.isEmpty;
}

class Artist {
  final String id, genre, city, bio;
  String name;
  int followers, listeners;
  final String? photo; // web address
  Artist(this.id, this.name, this.genre, this.city, this.followers, this.listeners, this.bio, {this.photo});
}

class Track {
  final String id;
  String title;
  int dur, plays, price;
  String isrc;
  String? path; // real audio file on device (uploaded or local)
  final bool streamed; // played from the music server
  final String? file; // where the server keeps an artist's own song
  Track(this.id, this.title, this.dur, this.plays, {this.price = 300, this.isrc = '', this.path, this.streamed = false, this.file});
}

class Split {
  String name, role;
  int pct;
  Split(this.name, this.role, this.pct);
}

class Release {
  final String id, artistId;
  String title, genre, status, plan, upc, desc;
  RType type;
  int year, price, sales;
  DateTime date;
  List<Track> tracks;
  List<Split> splits;
  Map<String, String> stores; // store -> Submitted | In review | Live
  String? coverPath;
  String? coverFile; // where the server keeps an artist's own cover
  String note; // what staff asked to change
  bool local; // on-device pseudo release
  Release({
    required this.id, required this.artistId, required this.title, required this.type, required this.genre,
    required this.year, required this.tracks, this.status = 'Live', this.plan = 'mambanda', this.sales = 0,
    int? price, DateTime? date, List<Split>? splits, Map<String, String>? stores, this.upc = '', this.desc = '',
    this.coverPath, this.coverFile, this.note = '', this.local = false,
  })  : price = price ?? type.basePrice,
        date = date ?? DateTime.now(),
        splits = splits ?? [],
        stores = stores ?? {};
  int get totalSec => tracks.fold(0, (a, t) => a + t.dur);
  int get streams => tracks.fold(0, (a, t) => a + t.plays);
}

class Tier {
  final String id;
  String name;
  int price, cap, sold;
  Tier(this.id, this.name, this.price, this.cap, this.sold);
}

class EventItem {
  final String id, artistId;
  String title, venue, city, desc;
  DateTime date;
  bool online;
  List<Tier> tiers;
  int advance;
  final String? cover; // web address
  EventItem(this.id, this.title, this.artistId, this.venue, this.city, this.date, this.tiers,
      {this.online = false, this.desc = '', this.advance = 0, this.cover});
  int get sold => tiers.fold(0, (a, t) => a + t.sold);
  int get cap => tiers.fold(0, (a, t) => a + t.cap);
  int get gross => tiers.fold(0, (a, t) => a + t.price * t.sold);
  int? get from {
    final open = tiers.where((t) => t.sold < t.cap).map((t) => t.price);
    return open.isEmpty ? null : open.reduce((a, b) => a < b ? a : b);
  }
}

class TicketItem {
  final String code, evId, tierId;
  String status; // valid | used | listed | transferred
  int face;
  TicketItem(this.code, this.evId, this.tierId, this.face, {this.status = 'valid'});
}

/// kind: track | release | ticket | tip | plan
class CartItem {
  final String kind, ref;
  final String? tier;
  int qty;
  int amt; // used for tips
  CartItem(this.kind, this.ref, {this.tier, this.qty = 1, this.amt = 0});
  String get key => '$kind:$ref:${tier ?? ''}:$amt';
}

class CartLine {
  final CartItem item;
  final String title, sub, seed;
  final String? cover;
  final int unit;
  final bool ticket;
  CartLine(this.item, this.title, this.sub, this.unit, this.seed, {this.ticket = false, this.cover});
  int get total => unit * item.qty;
}

class Playlist {
  final String id;
  String name;
  List<String> ids;
  Playlist(this.id, this.name, [List<String>? ids]) : ids = ids ?? [];
}

class ReelPost {
  final String id, artistId, caption, coverId, trackId, videoName;
  final String? videoPath;
  int likes;
  bool liked;
  List<ReelComment>? _comments;
  List<ReelComment> get comments => _comments ??= <ReelComment>[];
  ReelPost({required this.id, required this.artistId, required this.caption, required this.coverId, required this.trackId, this.videoPath, this.videoName = '', this.likes = 0, this.liked = false, List<ReelComment>? comments}) : _comments = comments ?? <ReelComment>[];
}

class ReelComment {
  final String author, text;
  final DateTime createdAt;
  ReelComment(this.author, this.text, {DateTime? createdAt}) : createdAt = createdAt ?? DateTime.now();
}

class LedgerEntry {
  final String id, desc, kind;
  final DateTime t;
  int amt;
  LedgerEntry(this.id, this.desc, this.amt, this.kind, this.t);
}

class PayoutMethod {
  final String id, type, name;
  String num;
  bool def;
  PayoutMethod(this.id, this.type, this.num, this.name, {this.def = false});
}

class Campaign {
  final String id;
  String name, goal, target, link, status; // status: Running | Paused | Ended
  List<String> place;
  int budget, days, spent, impr, clicks, conv;
  Campaign({
    required this.id, required this.name, required this.goal, required this.target, required this.place,
    required this.budget, required this.days, this.spent = 0, this.impr = 0, this.clicks = 0, this.conv = 0,
    this.status = 'Running', this.link = '',
  });
}

class Placement {
  final String key, name, note;
  final int cpm, flat;
  final bool external;
  const Placement(this.key, this.name, this.note, {this.cpm = 0, this.flat = 0, this.external = false});
}

class DoorState {
  bool offline = false;
  final Set<String> used = {};
  final List<String> queue = [];
  final List<({String code, String res, DateTime t, bool queued})> log = [];
}
