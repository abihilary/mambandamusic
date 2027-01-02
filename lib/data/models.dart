import 'dart:math';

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
  num get tipFeePct => _v('tip_fee_pct', 5);
  num get ticketFeePct => _v('ticket_fee_pct', 3);
  num get streamSharePct => _v('stream_share_pct', 60);

  /// An owner opens sales in the admin panel.
  bool get salesOpen => _v('sales_on', 0) == 1;
  int withdrawFee(int amount) => max(_v('withdraw_fee_min', 50).round(), _part(amount, _v('withdraw_fee_pct', 1.5)));
  int bookingFee(int tickets) => _part(tickets, bookingFeePct);

  /// Rounded exactly as the server does it. With fractions, 4.1% of 1,500 comes
  /// out one franc short, and the order would be refused.
  static int _part(int amount, num pct) => (amount * (pct * 1000).round() + 50000) ~/ 100000;

  /// Fee in FCFA for each distribution plan.
  Map<String, int> get distribution => {'mambanda': 0, 'all': _v('distribution_all', 10000).round(), 'managed': _v('distribution_managed', 50000).round()};

  List<PremiumOption> get premium => [
        PremiumOption(id: 'individual', name: 'Individual', accounts: 'For one person', price: _v('premium_individual', 1000).round()),
        PremiumOption(id: 'student', name: 'Student', accounts: 'For one student. We check your school first', price: _v('premium_student', 500).round()),
        PremiumOption(id: 'duo', name: 'Duo', accounts: 'For two people, each with their own account', price: _v('premium_duo', 1500).round()),
        PremiumOption(id: 'family', name: 'Family', accounts: 'For up to six people, each with their own account', price: _v('premium_family', 2500).round()),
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

/// Someone who gets part of what a release earns. state: offered | accepted | declined
class ReleaseShare {
  const ReleaseShare(this.id, this.email, this.role, this.pct, this.state);
  final String id, email, role, state;
  final int pct;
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
  List<ReleaseShare> shares;
  Map<String, String> stores; // store -> Submitted | In review | Live
  String? coverPath;
  String? coverFile; // where the server keeps an artist's own cover
  String note; // what staff asked to change
  bool local; // on-device pseudo release
  Release({
    required this.id, required this.artistId, required this.title, required this.type, required this.genre,
    required this.year, required this.tracks, this.status = 'Live', this.plan = 'mambanda', this.sales = 0,
    int? price, DateTime? date, List<Split>? splits, Map<String, String>? stores, this.upc = '', this.desc = '',
    this.coverPath, this.coverFile, this.note = '', this.local = false, this.shares = const [],
  })  : price = price ?? type.basePrice,
        date = date ?? DateTime.now(),
        splits = splits ?? [],
        stores = stores ?? {};
  int get totalSec => tracks.fold(0, (a, t) => a + t.dur);
  int get streams => tracks.fold(0, (a, t) => a + t.plays);
}

/// A kind of ticket. [left] can be more than the seats not [sold]: tickets put
/// up for resale can be bought again.
class Tier {
  final String id;
  String name;
  int price, cap, sold, left;
  Tier(this.id, this.name, this.price, this.cap, this.sold, {int? left}) : left = left ?? cap - sold;
}

class EventItem {
  final String id, artistId;
  String title, venue, city, desc;
  DateTime date;
  bool online;
  List<Tier> tiers;
  final String? cover; // web address

  // What only the organiser sees.
  /// draft | review | returned | live | cancelled
  final String status;
  final String note, doorCode;
  String link; // where an online show is watched
  String? coverFile;
  final int share, inside; // their part of the ticket money, and people let in
  EventItem(this.id, this.title, this.artistId, this.venue, this.city, this.date, this.tiers,
      {this.online = false, this.desc = '', this.cover, this.status = 'live', this.note = '', this.doorCode = '', this.link = '', this.coverFile, this.share = 0, this.inside = 0});
  int get sold => tiers.fold(0, (a, t) => a + t.sold);
  int get cap => tiers.fold(0, (a, t) => a + t.cap);
  bool get over => date.isBefore(DateTime.now());

  /// The lowest price still on sale, or null when it is sold out.
  int? get from {
    final open = tiers.where((t) => t.left > 0).map((t) => t.price);
    return open.isEmpty ? null : open.reduce(min);
  }
}

/// A ticket carries its show's details, so it can be shown with no connection.
class TicketItem {
  const TicketItem({required this.id, required this.code, required this.evId, required this.type, required this.title, required this.date, this.venue = '', this.city = '', this.link = '', this.cover, this.price = 0, this.online = false, this.used = false, this.listed = false, this.gift});
  final String id, code, evId, type, title, venue, city, link;
  final DateTime date;
  final String? cover;
  final int price;
  final bool online, used, listed;

  /// The code that hands this ticket to a friend, once one is made.
  final String? gift;
  bool get over => date.isBefore(DateTime.now().subtract(const Duration(hours: 12)));
}

/// What someone asked to buy. status: open | paid | failed | expired | check | refunded
class Order {
  const Order({required this.id, required this.status, required this.total, this.fee = 0, required this.at, this.medium = '', this.lines = const []});
  final String id, status, medium;
  final int total, fee;
  final DateTime at;
  final List<({String kind, String label, int qty, int unit})> lines;

  /// Short enough to read out to support.
  String get number => id.substring(0, 8).toUpperCase();
  bool has(String kind) => lines.any((l) => l.kind == kind);
  Order answered(String status) => Order(id: id, status: status, total: total, fee: fee, at: at, medium: medium, lines: lines);
}

/// Money on its way back to a buyer. state: number | waiting | sent
class Owed {
  const Owed({required this.id, required this.label, required this.amount, required this.state, this.note = '', this.reference = '', this.network = '', this.phone = ''});
  final String id, label, state, note, reference, network, phone;
  final int amount;
}

/// Premium that runs now: the person's own, or a place in [owner]'s plan.
class PremiumPass {
  const PremiumPass({required this.tier, required this.until, this.mine = true, this.places = 1, this.invite, this.members = const [], this.owner = ''});
  final String tier, owner;
  final DateTime until;
  final bool mine;
  final int places;
  final String? invite;
  final List<({String id, String name})> members;
}

/// The mobile money account that gets paid. network: MTN | Orange
class Payee {
  const Payee(this.network, this.phone, this.name, {this.checked = false});
  final String network, phone, name;
  final bool checked;
}

/// state: waiting | sent | refused
class Payout {
  const Payout({required this.id, required this.amount, required this.fee, required this.network, required this.phone, required this.state, required this.at, this.reference = '', this.note = ''});
  final String id, network, phone, state, reference, note;
  final int amount, fee;
  final DateTime at;
}

/// A part of someone else's release. state: offered | accepted
class ShareOffer {
  const ShareOffer({required this.id, required this.release, required this.artist, required this.role, required this.pct, required this.state});
  final String id, release, artist, role, state;
  final int pct;
}

/// What an artist earned and can take out.
class Wallet {
  Wallet({this.available = 0, this.pending = 0, this.withdrawn = 0, Map<String, int>? earned, this.payee, List<LedgerEntry>? history, this.payouts = const [], this.offers = const [], this.days = const []})
      : earned = {'sales': 0, 'tickets': 0, 'tips': 0, 'streams': 0, ...?earned},
        history = history ?? [];
  int available, pending;
  final int withdrawn; // this month
  final Map<String, int> earned;
  Payee? payee;
  final List<LedgerEntry> history;
  final List<Payout> payouts;
  final List<ShareOffer> offers;

  /// Income on each of the last 14 days, today last.
  final List<int> days;
  int get total => earned.values.fold(0, (a, b) => a + b);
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
  final EventItem? show; // for a ticket
  CartLine(this.item, this.title, this.sub, this.unit, this.seed, {this.show, this.cover});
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

/// A show's tickets on a phone at the door, and what was scanned on it. The
/// phone knows each ticket by a fingerprint, so it cannot make one.
class Door {
  Door({required this.event, required this.code, required this.title, required this.tickets, List<({String hash, DateTime at})>? queue})
      : queue = queue ?? [];
  final String event, code, title;

  /// Fingerprint to ticket type and, once let in, when.
  Map<String, ({String type, DateTime? used})> tickets;

  /// Let in here, and not yet sent.
  final List<({String hash, DateTime at})> queue;
  final List<Scan> log = [];
  int get inside => tickets.values.where((t) => t.used != null).length;
}

/// result: ok | used | unknown
class Scan {
  Scan(this.hash, this.result, this.at, {this.type = '', this.before});
  final String hash, type;
  final DateTime at;

  /// Changes to "used" when another door turns out to have been first.
  String result;
  DateTime? before;
}
