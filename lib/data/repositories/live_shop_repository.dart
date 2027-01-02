import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../server.dart';
import 'live_account_repository.dart';
import 'shop_repository.dart';

typedef _Row = Map<String, dynamic>;

class LiveShopRepository implements ShopRepository {
  LiveShopRepository(this._account, {Server? server}) : _server = server ?? _account.server;
  final LiveAccountRepository _account;
  final Server _server;

  Future<Object?> _rpc(String name, [Map<String, Object?> args = const {}]) => _account.signedIn((t) => _server.rpc(name, args, token: t));
  static List<_Row> _rows(Object? v) => (v as List).cast<_Row>();
  static DateTime _time(Object? v) => DateTime.parse(v as String).toLocal();
  static DateTime? _maybe(Object? v) => v == null ? null : _time(v);
  static Map<String, Object?> _to(Payee? p) => {'p_network': p?.network, 'p_phone': p?.phone, 'p_name': p?.name};

  static Order _order(_Row o) => Order(
        id: o['id'], status: o['status'], total: o['total'], fee: o['booking_fee'], at: _time(o['paid_at'] ?? o['created_at']), medium: o['medium'],
        lines: [for (final l in _rows(o['lines'])) (kind: l['kind'] as String, label: l['label'] as String, qty: l['qty'] as int, unit: l['unit'] as int)],
      );

  // ------------------------------------------------------------ buying

  @override
  Future<Order> order(String id, List<CartLine> lines, int total) async => _order(await _rpc('music_order', {
        'p_id': id, 'p_total': total,
        'p_lines': [
          for (final CartLine(item: i) in lines)
            {'kind': i.kind, 'ref': i.kind == 'ticket' ? i.tier : i.ref, if (i.kind == 'ticket') 'qty': i.qty, if (i.kind == 'tip') 'amount': i.amt},
        ],
      }) as _Row);

  @override
  Future<void> pay(String order) async {
    final link = (await _server.send('POST', '${Server.site}/api/pay', body: {'order': order}) as _Row)['link'] as String?;
    if (link == null) return; // it has its answer already
    if (kIsWeb) {
      await launchUrl(Uri.parse(link));
      return;
    }
    try {
      await FlutterWebAuth2.authenticate(url: link, callbackUrlScheme: LiveAccountRepository.scheme);
    } on PlatformException catch (e) {
      // Closed by hand. They may have paid first, so the order is asked about either way.
      if (e.code != 'CANCELED') rethrow;
    }
  }

  @override
  Future<String> status(String order) async => (await _server.send('GET', '${Server.site}/api/pay?order=$order') as _Row)['status'] as String;
  @override
  Future<List<Order>> orders() async => [for (final o in _rows(await _rpc('music_my_orders'))) _order(o)];

  @override
  Future<void> giftTicket(String id, bool on) => _rpc('music_ticket_gift', {'p_ticket': id, 'p_on': on});
  @override
  Future<void> sellTicket(String id, Payee? to) => _rpc('music_ticket_sell', {'p_ticket': id, 'p_on': to != null, ..._to(to)});
  @override
  Future<UsedCode> useCode(String code) async {
    final a = await _rpc('music_use_code', {'p_code': code}) as _Row;
    return (kind: a['kind'] as String, title: a['title'] as String, event: a['event'] as String? ?? '', code: a['code'] as String? ?? '');
  }

  @override
  Future<void> removeMember(String? id) => _rpc('music_member_remove', {'p_user': id});
  @override
  Future<void> askStudent(String school, String number) => _rpc('music_student_ask', {'p_school': school, 'p_number': number});
  @override
  Future<void> sendOwed(String id, Payee to) => _rpc('music_payout_to', {'p_id': id, ..._to(to)});
  @override
  Future<void> report(String about, String kind, String details) => _rpc('music_report', {'p_kind': kind, 'p_about': about, 'p_details': details});

  // ------------------------------------------------------------ the door

  @override
  Future<Door> door(String event, String code) async {
    final a = await _rpc('music_door', {'p_event': event, 'p_code': code}) as _Row;
    return Door(event: event, code: code, title: a['title'], tickets: {for (final t in _rows(a['tickets'])) t['h'] as String: (type: t['type'] as String, used: _maybe(t['used']))});
  }

  @override
  Future<List<({String hash, String result, DateTime? used})>> sendScans(Door d, List<({String hash, DateTime at})> scans, String phone) async => [
        for (final a in _rows(await _rpc('music_door_scan', {'p_event': d.event, 'p_code': d.code, 'p_scans': [for (final s in scans) {'h': s.hash, 'at': s.at.toUtc().toIso8601String(), 'phone': phone}]})))
          (hash: a['h'] as String, result: a['result'] as String, used: _maybe(a['used'])),
      ];

  // ------------------------------------------------------------ an artist's money and shows

  @override
  Future<Wallet> wallet() async {
    final a = await _rpc('music_my_wallet') as _Row, p = a['payee'] as _Row?;
    return Wallet(
      available: a['available'], pending: a['pending'], withdrawn: a['withdrawn'], earned: (a['earned'] as _Row).cast<String, int>(), days: (a['days'] as List).cast<int>(),
      payee: p == null ? null : Payee(p['network'], p['phone'], p['name'], checked: p['checked']),
      history: [for (final x in _rows(a['history'])) LedgerEntry('${x['id']}', x['label'], x['amount'], x['kind'], _time(x['at']))],
      payouts: [for (final x in _rows(a['payouts'])) Payout(id: x['id'], amount: x['amount'], fee: x['fee'], network: x['network'], phone: x['phone'], state: x['state'], reference: x['reference'], note: x['note'], at: _time(x['at']))],
      offers: [for (final x in _rows(a['offers'])) ShareOffer(id: x['id'], release: x['release'], artist: x['artist'], role: x['role'], pct: x['pct'], state: x['state'])],
    );
  }

  @override
  Future<void> savePayee(Payee p) => _rpc('music_my_payee', _to(p));
  @override
  Future<void> withdraw(String id, int amount) => _rpc('music_my_withdraw', {'p_id': id, 'p_amount': amount});
  @override
  Future<void> offerShare(String release, String email, String role, int pct) => _rpc('music_my_share', {'p_release': release, 'p_email': email, 'p_role': role, 'p_pct': pct});
  @override
  Future<void> answerShare(String id, bool yes) => _rpc('music_my_share_answer', {'p_id': id, 'p_yes': yes});

  @override
  Future<List<EventItem>> shows() async => [
        for (final e in _rows(await _rpc('music_my_events')))
          EventItem(
            e['id'], e['title'], e['artist_id'], e['venue'], e['city'], _time(e['starts_at']),
            [for (final t in _rows(e['tickets'])) Tier(t['id'], t['name'], t['price'], t['capacity'], t['sold'], left: t['left'])],
            online: e['online'], desc: e['description'], link: e['link'], cover: Server.cover(e['cover_path']), coverFile: e['cover_path'],
            status: e['status'], note: e['note'], doorCode: e['door_code'], share: e['share'], inside: e['inside'],
          ),
      ];
  @override
  Future<void> saveShow(EventItem e) => _rpc('music_my_save_event', {
        'd': {
          'id': e.id, 'title': e.title, 'venue': e.venue, 'city': e.city, 'online': e.online, 'link': e.link, 'starts_at': e.date.toUtc().toIso8601String(), 'description': e.desc, 'cover_path': e.coverFile,
          'tickets': [for (final t in e.tiers) {if (t.id.isNotEmpty) 'id': t.id, 'name': t.name, 'price': t.price, 'capacity': t.cap}],
        },
      });
  @override
  Future<void> deleteShow(String id) => _rpc('music_my_delete_event', {'p_id': id});
}
