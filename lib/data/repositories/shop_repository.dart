import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../models.dart';
import '../seed.dart';
import '../server.dart' show ServerException;
import 'account_repository.dart';

/// What a code turned out to be: a ticket, a place in a Premium plan, or a door.
typedef UsedCode = ({String kind, String title, String event, String code});

/// Tells a ticket by its code, whatever the spacing. Door phones hold only this.
String ticketHash(String code) => sha256.convert(utf8.encode(code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), ''))).toString();

/// Buying, tickets, the door, and what artists earn.
abstract interface class ShopRepository {
  /// Asks to buy what is in the cart. The same [id] again gives the same order.
  /// Refused when [total] is no longer the price.
  Future<Order> order(String id, List<CartLine> lines, int total);

  /// Opens the MTN and Orange page. Completes when the person is back, paid or not.
  Future<void> pay(String order);
  Future<String> status(String order);
  Future<List<Order>> orders();

  /// Makes or ends the code that hands a ticket to a friend.
  Future<void> giftTicket(String id, bool on);

  /// Puts a ticket up for resale, with where to send the money, or takes it back.
  Future<void> sellTicket(String id, Payee? to);
  Future<UsedCode> useCode(String code);

  /// Takes someone out of a Premium plan, or leaves one with null.
  Future<void> removeMember(String? id);
  Future<void> askStudent(String school, String number);

  /// Says where to send a refund.
  Future<void> sendOwed(String id, Payee to);
  Future<void> report(String about, String kind, String details); // the id of a release, a show or an artist

  Future<Door> door(String event, String code);
  Future<List<({String hash, String result, DateTime? used})>> sendScans(Door d, List<({String hash, DateTime at})> scans, String phone);

  Future<Wallet> wallet();
  Future<void> savePayee(Payee p);
  Future<void> withdraw(String id, int amount);
  Future<void> offerShare(String release, String email, String role, int pct);
  Future<void> answerShare(String id, bool yes);
  Future<List<EventItem>> shows();
  Future<void> saveShow(EventItem e);
  Future<void> deleteShow(String id);
}

/// Buying and earning in the demo. Nothing leaves the phone and no money moves.
class DemoShopRepository implements ShopRepository {
  DemoShopRepository(this._people);
  final DemoAccountRepository _people;
  final _orders = <Order>[];
  final _used = <String, DateTime>{};
  late final _shows = seedEvents().where((e) => e.artistId == kMe).toList();
  late final _wallet = Wallet(
    available: 73700, pending: 14500, earned: {'streams': 39400, 'sales': 62500, 'tickets': 73800, 'tips': 12700},
    days: [0, 1200, 0, 3400, 0, 0, 2100, 9750, 0, 4600, 0, 0, 3960, 17000],
    history: [
      for (final (i, (label, amount, kind, hours)) in [
        ('Ticket sales, Album launch', 17000, 'tickets', 2), ('Album sale, Midnight In Douala', 3960, 'sales', 26), ('Withdrawal to MTN', -60000, 'payout', 72),
        ('Tips from fans', 4600, 'tips', 96), ('Streams last month', 9750, 'streams', 150),
      ].indexed)
        LedgerEntry('l$i', label, amount, kind, DateTime.now().subtract(Duration(hours: hours))),
    ],
  );

  Account get _me => _people.account!;
  static String _code(int n) => List.generate(n, (_) => 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[Random().nextInt(32)]).join();
  TicketItem _with(TicketItem t, {String? code, bool listed = false, String? gift}) => TicketItem(
      id: t.id, code: code ?? t.code, evId: t.evId, type: t.type, title: t.title, date: t.date, venue: t.venue, city: t.city, link: t.link, cover: t.cover, price: t.price, online: t.online, used: t.used, listed: listed, gift: gift);
  void _change(String id, TicketItem Function(TicketItem t) to) {
    final i = _me.tickets.indexWhere((t) => t.id == id);
    _me.tickets[i] = to(_me.tickets[i]);
  }

  @override
  Future<Order> order(String id, List<CartLine> lines, int total) async {
    final had = _orders.where((o) => o.id == id).firstOrNull;
    if (had != null) return had;
    for (final l in lines) {
      switch (l.item.kind) {
        case 'track': _me.ownedTracks.add(l.item.ref);
        case 'release': _me.ownedReleases.add(l.item.ref);
        case 'plan': _me.premium = PremiumPass(tier: l.item.ref, until: DateTime.now().add(const Duration(days: 30)), places: switch (l.item.ref) { 'duo' => 2, 'family' => 6, _ => 1 }, invite: _code(9));
        case 'ticket':
          final e = l.show!, type = e.tiers.firstWhere((t) => t.id == l.item.tier).name;
          for (var i = 0; i < l.item.qty; i++) {
            _me.tickets.add(TicketItem(id: _code(12), code: _code(12), evId: e.id, type: type, title: e.title, date: e.date, venue: e.venue, city: e.city, cover: e.cover, price: l.unit, online: e.online));
          }
      }
    }
    final o = Order(id: id, status: 'paid', total: total, at: DateTime.now(), lines: [for (final l in lines) (kind: l.item.kind, label: l.title, qty: l.item.qty, unit: l.unit)]);
    _orders.insert(0, o);
    return o;
  }

  @override
  Future<void> pay(String order) async {}
  @override
  Future<String> status(String order) async => 'paid';
  @override
  Future<List<Order>> orders() async => _orders;

  @override
  Future<void> giftTicket(String id, bool on) async => _change(id, (t) => _with(t, gift: on ? _code(9) : null));
  @override
  Future<void> sellTicket(String id, Payee? to) async => _change(id, (t) => _with(t, listed: to != null));
  @override
  Future<UsedCode> useCode(String code) async => throw const ServerException('This code does not work. Check it with the person who sent it.', status: 422);
  @override
  Future<void> removeMember(String? id) async => _me.premium = null;
  @override
  Future<void> askStudent(String school, String number) async {}
  @override
  Future<void> sendOwed(String id, Payee to) async {}
  @override
  Future<void> report(String about, String kind, String details) async {}

  @override
  Future<Door> door(String event, String code) async {
    final t = _me.tickets.where((t) => t.evId == event);
    return Door(event: event, code: code, title: _shows.where((e) => e.id == event).firstOrNull?.title ?? 'Show', tickets: {for (final x in t) ticketHash(x.code): (type: x.type, used: _used[ticketHash(x.code)])});
  }

  @override
  Future<List<({String hash, String result, DateTime? used})>> sendScans(Door d, List<({String hash, DateTime at})> scans, String phone) async =>
      [
        for (final s in scans)
          if (_me.tickets.every((t) => ticketHash(t.code) != s.hash)) (hash: s.hash, result: 'unknown', used: null)
          else (hash: s.hash, result: _used.putIfAbsent(s.hash, () => s.at) == s.at ? 'ok' : 'used', used: _used[s.hash]),
      ];

  @override
  Future<Wallet> wallet() async => _wallet;
  @override
  Future<void> savePayee(Payee p) async => _wallet.payee = p;
  @override
  Future<void> withdraw(String id, int amount) async {
    if (amount > _wallet.available) throw const ServerException('You have less than that to withdraw.', status: 422);
    _wallet.available -= amount;
    _wallet.history.insert(0, LedgerEntry(id, 'Withdrawal to ${_wallet.payee!.network}', -amount, 'payout', DateTime.now()));
  }

  @override
  Future<void> offerShare(String release, String email, String role, int pct) async {}
  @override
  Future<void> answerShare(String id, bool yes) async {}
  @override
  Future<List<EventItem>> shows() async => [..._shows];
  @override
  Future<void> saveShow(EventItem e) async {
    final types = [for (final (i, t) in e.tiers.indexed) Tier(t.id.isEmpty ? 't$i' : t.id, t.name, t.price, t.cap, t.sold)];
    _shows..removeWhere((x) => x.id == e.id)..add(EventItem(e.id, e.title, e.artistId, e.venue, e.city, e.date, types, online: e.online, desc: e.desc, link: e.link, status: 'review'));
  }
  @override
  Future<void> deleteShow(String id) async => _shows.removeWhere((e) => e.id == id);
}
