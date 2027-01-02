// The whole journey against the local server of the admin panel's repository:
//   dev/db.sh start && node dev/serve.mjs
//   flutter test test/local_server_test.dart --dart-define=MUSIC_SERVER=http://127.0.0.1:8794 --dart-define=MUSIC_SITE=http://127.0.0.1:8794
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/live_account_repository.dart';
import 'package:mambanda_music/data/repositories/live_catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/live_shop_repository.dart';
import 'package:mambanda_music/data/repositories/studio_repository.dart';
import 'package:mambanda_music/data/server.dart';
import 'package:mambanda_music/state/areas/library_area.dart';
import 'package:mambanda_music/state/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Presses a button on the page that stands in for MTN and Orange.
class _Paying extends LiveShopRepository {
  _Paying(super.account);
  String press = 'SUCCESSFUL';
  @override
  Future<void> pay(String order) async {
    final a = await http.post(Uri.parse('${Server.site}/api/pay'), headers: {'content-type': 'application/json'}, body: jsonEncode({'order': order}));
    final link = (jsonDecode(a.body) as Map)['link'] as String?;
    if (link != null) await http.Client().send(http.Request('POST', Uri.parse('$link?to=$press'))..followRedirects = false);
  }
}

final _local = Server.base.startsWith('http://127.0.0.1');

void main() {
  test('an artist uploads a song, staff approve it, and someone else plays it', () async {
    SharedPreferences.setMockInitialValues({});
    final server = Server(), singer = LiveAccountRepository(), owner = LiveAccountRepository(), fan = LiveAccountRepository();
    final studio = LiveStudioRepository(singer), id = LibraryArea.newId(), dir = Directory.systemTemp.createTempSync('music');
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<Object?> staff(String name, Map<String, Object?> args) => owner.signedIn((t) => server.rpc(name, args, token: t));
    final bytes = List.generate(7000000, (i) => Random(i >> 10).nextInt(256) ^ i & 255);
    final file = File('${dir.path}/a.mp3')..writeAsBytesSync(bytes);

    await owner.signIn('owner@example.test', 'x');
    await fan.signIn('customer@example.test', 'x');
    var me = await singer.signIn('singer@example.test', 'x');
    if (me.artist == null) {
      await singer.applyAsArtist(name: 'Local Singer', genre: 'Makossa', city: 'Douala', bio: '');
      me = await singer.reload();
      await staff('music_artist_review', {'p_id': me.artist!.id, 'p_approve': true});
    }

    Release draft({String? cover}) => Release(id: id, artistId: me.artist!.id, title: 'From my phone', type: RType.single, genre: 'Makossa', year: 2027, tracks: [], coverFile: cover);
    await studio.saveRelease(draft());
    final cover = '$id/${LibraryArea.newId()}.jpg';
    await studio.upload(FileUpload(bucket: 'music-covers', path: cover, file: File('${dir.path}/c.jpg')..writeAsBytesSync([1, 2, 3])), () {});
    await studio.saveRelease(draft(cover: cover));
    final song = Track(LibraryArea.newId(), 'One', 200, 0, file: '$id/${LibraryArea.newId()}.mp3');
    var shown = 0.0;
    final u = FileUpload(bucket: 'music-audio', path: song.file!, file: file);
    await studio.upload(u, () => shown = u.progress);
    expect(shown, 1);
    await studio.saveSong(id, song);
    final mine = (await studio.load()).releases.firstWhere((r) => r.id == id);
    expect([mine.status, mine.tracks.single.title], ['Draft', 'One']);
    expect((await http.get(await studio.songUrl(song.file!))).bodyBytes, bytes);

    // Nobody else can add to it, or hear it yet.
    await expectLater(LiveStudioRepository(fan).upload(FileUpload(bucket: 'music-audio', path: '$id/${LibraryArea.newId()}.mp3', file: file), () {}), throwsA(isA<ServerException>()));
    final shop = LiveCatalogueRepository();
    await expectLater(shop.songUrl(song.id), throwsA(anything));

    await studio.submit(id, true);
    await staff('music_release_action', {'p_id': id, 'p_action': 'approve'});
    final live = (await shop.load()).releases.firstWhere((r) => r.id == id);
    expect(live.tracks.single.plays, 0);
    final part = await http.get(await shop.songUrl(song.id), headers: {'Range': 'bytes=100-199'});
    expect([part.statusCode, part.bodyBytes], [206, bytes.sublist(100, 200)]);

    expect(await fan.played(song.id), isTrue);
    expect(await fan.played(song.id), isFalse, reason: 'straight again does not count');
    expect(await singer.played(song.id), isFalse, reason: 'nor does the artist');
    expect((await fan.recent()).first, id);
    final after = await studio.load();
    expect([after.releases.firstWhere((r) => r.id == id).status, after.releases.firstWhere((r) => r.id == id).streams, after.listeners], ['Live', 1, 1]);
  }, skip: _local ? false : 'needs the local server');

  test('a show is made, sold, given to a friend, let in once, and the artist is paid', () async {
    SharedPreferences.setMockInitialValues({});
    final server = Server(), singer = LiveAccountRepository(), owner = LiveAccountRepository();
    await owner.signIn('owner@example.test', 'x');
    Future<Object?> staff(String name, Map<String, Object?> args) => owner.signedIn((t) => server.rpc(name, args, token: t));
    var me = await singer.signIn('singer@example.test', 'x');
    if (me.artist == null) {
      await singer.applyAsArtist(name: 'Local Singer', genre: 'Makossa', city: 'Douala', bio: '');
      me = await singer.reload();
      await staff('music_artist_review', {'p_id': me.artist!.id, 'p_approve': true});
    }
    final artist = LiveShopRepository(singer), id = LibraryArea.newId();
    EventItem show(List<Tier> tiers, {String venue = 'Hall'}) => EventItem(id, 'App night', me.artist!.id, venue, 'Buea', DateTime.now().add(const Duration(days: 9)), tiers, desc: 'Live');
    await expectLater(artist.saveShow(show([], venue: '')), throwsA(isA<ServerException>().having((e) => e.status, 'status', 422)));
    await artist.saveShow(show([Tier('', 'Standard', 2000, 5, 0), Tier('', 'Free', 0, 50, 0)]));
    final mine = (await artist.shows()).firstWhere((e) => e.id == id);
    expect([mine.status, mine.tiers.map((t) => t.name).toList()], ['review', ['Standard', 'Free']]);
    await artist.saveShow(show(mine.tiers, venue: 'Big hall')); // the same types, changed again
    await staff('music_event_action', {'p_id': id, 'p_action': 'publish'});

    final account = LiveAccountRepository(), shop = _Paying(account);
    final a = AppStore(catalogue: LiveCatalogueRepository(), account: account, shop: shop, digital: false, splash: Duration.zero)..payEvery = const Duration(milliseconds: 50);
    await a.ready;
    await a.signIn('customer@example.test', 'x');
    for (final c in [...a.cart]) { a.removeCart(c); }
    final e = a.ev(id)!, standard = e.tiers.first, had = a.tickets.length;
    expect([e.venue, a.sellsMusic, a.sellsShow(e)], ['Big hall', false, true]);
    a.addTickets(id, {standard.id: 2});
    shop.press = 'FAILED';
    expect((await a.pay()).status, 'failed');
    shop.press = 'SUCCESSFUL';
    final order = await a.pay();
    expect([order.status, order.total, order.lines.single.qty, a.cart.length], ['paid', 4200, 2, 0]);
    expect((await shop.orders()).first.medium, isNotEmpty);
    final tickets = a.tickets.where((t) => t.evId == id).toList();
    expect([tickets.length, a.tickets.length - had, tickets.first.type, tickets.first.price], [2, 2, 'Standard', 2000]);

    // A free ticket needs no payment page.
    a.addTickets(id, {e.tiers.last.id: 1});
    expect([(await a.pay()).total, a.tickets.where((t) => t.evId == id).length], [0, 3]);

    // One goes to a friend, whose ticket then has another code.
    await a.giftTicket(tickets.first, true);
    final code = a.tickets.firstWhere((t) => t.id == tickets.first.id).gift!;
    expect((await artist.useCode(code)).kind, 'ticket');
    await a.again();
    expect(a.tickets.any((t) => t.id == tickets.first.id), isFalse);
    final given = (await singer.reload()).tickets.firstWhere((t) => t.id == tickets.first.id);
    expect(given.code, isNot(tickets.first.code));

    await shop.report(id, 'other', 'A test report');

    // The door: the code opens it for a helper, and a ticket gets in once.
    final live = (await artist.shows()).firstWhere((x) => x.id == id);
    expect([live.sold, live.share, live.doorCode.length], [3, 2 * 1940, greaterThan(5)]);
    final door = await a.useCode(live.doorCode);
    expect([door.kind, door.event], ['door', id]);
    a.doorShown(true);
    await a.openDoor(id, live.doorCode);
    expect(a.door!.tickets, hasLength(3));
    expect((await a.letIn(given.code)).result, 'ok');
    expect((await a.letIn(given.code)).result, 'used');
    expect((await a.letIn(tickets.first.code)).result, 'unknown', reason: 'the code it had before it was given away');
    expect(a.door!.queue, isEmpty);
    a.doorShown(false);

    // Money: ticket income waits for the show. What was earned before can be taken out.
    await artist.savePayee(const Payee('MTN', '670 12 34 56', 'Local Singer'));
    final before = await artist.wallet();
    expect([before.pending >= 2 * 1940, before.payee!.phone, before.days.length], [true, '670123456', 14]);
    await expectLater(artist.withdraw(LibraryArea.newId(), 900000), throwsA(isA<ServerException>()));
    a.dispose();
  }, skip: _local ? false : 'needs the local server');
}
