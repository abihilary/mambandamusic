import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mambanda_music/core/app_info.dart';
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/phone_files.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/shop_repository.dart';
import 'package:mambanda_music/features/studio/analytics_page.dart';
import 'package:mambanda_music/state/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'live_catalogue_test.dart' show serving;

void main() {
  late AppStore s;
  setUp(() async => s = await readyStore());
  tearDown(() => s.dispose());

  group('loading', () {
    test('no connection is told apart from other failures, and retry recovers', () async {
      final source = FlakyCatalogue(const OfflineException());
      final a = await readyStore(catalogue: source);
      expect(a.loadState, LoadState.offline);
      source.error = Exception('server error');
      a.retry();
      await a.ready;
      expect(a.loadState, LoadState.failed);
      source.error = null;
      a.retry();
      await a.ready;
      expect(a.loadState, LoadState.ready);
      expect(a.releases, isNotEmpty);
      a.dispose();
    });

    test('an ended session leads to sign-in', () async {
      final a = await readyStore(account: BrokenAccount());
      expect(a.loadState, LoadState.ready);
      expect(a.loggedIn, isFalse);
      a.dispose();
    });

    test('closing the store while it loads does not crash', () async {
      final account = MemoryAccount(), a = AppStore(account: account, shop: DemoShopRepository(account), splash: Duration.zero)..dispose();
      await a.ready;
    });
  });

  test('sign-in is remembered and sign-out forgets it', () async {
    final account = MemoryAccount();
    final a = await readyStore(account: account);
    await a.signIn('awa@example.com', 'x');
    final b = await readyStore(account: account);
    expect(b.user?.name, 'Awa');
    await b.signOut();
    expect(account.account, isNull);
    a.dispose();
    b.dispose();
  });

  group('cart', () {
    test('tickets carry a 5% booking fee, music does not', () {
      s.addRelease('r5');
      s.addTickets('e2', {'a': 2});
      expect([s.subTotal, s.bookingFee, s.cartTotal], [1000 + 2 * 5000, 500, 11500]);
    });

    test('a song is never charged on top of its album', () {
      s.addTrack('r5t2');
      s.addRelease('r5');
      expect(s.lines, hasLength(1));
      expect(s.addTrack('r5t2'), contains('part of it'));
    });

    test('at most six tickets of a type, and none takes them out', () {
      s.addTickets('e2', {'a': 50});
      expect(s.ticketsInCart('e2', 'a'), 6);
      s.addTickets('e2', {'a': 0});
      expect(s.cart, isEmpty);
    });

    test('the app from Google Play sells shows, and nothing digital', () async {
      final a = await readyStore(digital: false);
      EventItem show(bool online, int price) => EventItem('x', 'X', 'a', '', '', DateTime(2030), [Tier('t', 'T', price, 9, 0)], online: online);
      expect(a.sellsMusic, isFalse);
      expect([a.sellsShow(show(false, 500)), a.sellsShow(show(true, 500)), a.sellsShow(show(true, 0))], [true, false, true]);
      a
        ..addTrack('r5t2')
        ..addPlan()
        ..addTickets('e2', {'a': 1});
      await a.refresh();
      expect(a.lines.single.item.kind, 'ticket');
      a.dispose();
    });
  });

  group('paying', () {
    late MemoryAccount account;
    late MemoryShop shop;
    late AppStore a;
    setUp(() async {
      account = MemoryAccount(listener());
      shop = MemoryShop(account);
      a = await readyStore(account: account, shop: shop);
      a.payEvery = const Duration(milliseconds: 2);
      a
        ..addTrack('r5t2')
        ..addTickets('e2', {'a': 2});
    });
    tearDown(() => a.dispose());

    test('what was paid for arrives once, and the cart empties', () async {
      shop.answers.addAll(['open', 'offline', 'paid']);
      final o = await a.pay();
      expect([o.status, o.total, shop.pages], ['paid', 300 + 10500, 1]);
      expect(a.cart, isEmpty);
      expect(a.tickets, hasLength(2));
      expect(a.addTrack('r5t2'), 'You already own this song');
      expect(a.payStep, isNull);
    });

    test('a refused payment buys nothing, keeps the cart, and the next try is a new order', () async {
      shop.answers.addAll(['failed', 'paid']);
      expect((await a.pay()).status, 'failed');
      expect(a.tickets, isEmpty);
      expect(a.cartCount, 3);
      expect((await a.pay()).status, 'paid');
      expect(shop.made, hasLength(2));
      expect(a.tickets, hasLength(2));
    });

    test('trying again after losing the page is the same order, so it is never paid twice', () async {
      shop.failPage = const OfflineException();
      await expectLater(a.pay(), throwsA(isA<OfflineException>()));
      shop
        ..failPage = null
        ..answers.add('paid');
      await a.pay();
      expect(shop.made, hasLength(1));
      expect(a.tickets, hasLength(2));
    });

    test('a changed cart is another order', () async {
      shop.failPage = const OfflineException();
      await expectLater(a.pay(), throwsA(anything));
      a.addTickets('e2', {'a': 1});
      shop
        ..failPage = null
        ..answers.add('paid');
      expect((await a.pay()).total, 300 + 5250);
      expect(shop.made, hasLength(2));
    });

    test('someone who stops waiting still gets what they paid for', () async {
      final buying = a.pay();
      await pumpEventQueue();
      expect(a.payStep, PayStep.waiting);
      a.stopWaiting();
      expect((await buying).status, 'open');
      expect(a.awaiting, isTrue);
      shop.answers.add('paid');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect([a.awaiting, a.goodNotice, a.cart.length, a.tickets.length], [false, true, 0, 2]);
      expect(a.notice, contains('arrived'));
    });

    test('a payment that needs a closer look does not ask for the money again', () async {
      shop.answers.add('check');
      expect((await a.pay()).status, 'check');
      expect([a.cart.length, a.tickets.length], [0, 0]);
    });
  });

  group('the door', () {
    late MemoryAccount account;
    late MemoryShop shop;
    late Directory dir;
    late List<String> codes;
    final stores = <AppStore>[];
    Future<AppStore> phone(String name) async {
      final a = await readyStore(catalogue: serving(), account: account, shop: shop, files: PhoneFiles(Directory('${dir.path}/$name')));
      stores.add(a);
      return a..doorShown(true);
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      dir = Directory.systemTemp.createTempSync('door');
      account = MemoryAccount(artist());
      shop = MemoryShop(account);
      codes = ['AAAABBBBCCCC', 'DDDDEEEEFFFF', 'GGGGHHHHJJJJ'];
      account.account!.tickets.addAll([for (final c in codes) TicketItem(id: c, code: c, evId: 'e-1', type: 'Regular', title: 'Night in Buea', date: DateTime(2030))]);
    });
    tearDown(() async {
      for (final a in stores) { a.dispose(); }
      stores.clear();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      dir.deleteSync(recursive: true);
    });

    test('a ticket gets in once, whichever phone reads it', () async {
      final a = await phone('a'), b = await phone('b');
      await a.openDoor('e-1', '');
      await b.openDoor('e-1', '');
      expect((await a.letIn('aaaa-bbbb-cccc')).result, 'ok');
      expect((await b.letIn(codes[0])).result, 'used', reason: 'the server had the last word');
      expect((await a.letIn(codes[0])).result, 'used');
      expect((await a.letIn('NOT A TICKET')).result, 'unknown');
      expect([a.door!.inside, a.door!.queue.length], [1, 0]);
    });

    test('with no connection the phone decides, and tells the server later', () async {
      final a = await phone('a'), b = await phone('b');
      await a.openDoor('e-1', '');
      await b.openDoor('e-1', '');
      shop.offline = true;
      expect((await a.letIn(codes[1])).result, 'ok');
      expect((await a.letIn(codes[1])).result, 'used');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect((await b.letIn(codes[1])).result, 'ok', reason: 'it cannot know');
      expect([a.doorOnline, a.door!.queue.length], [false, 1]);
      shop.offline = false;
      await a.syncDoor();
      await b.syncDoor();
      expect([a.door!.log.last.result, b.door!.log.single.result], ['ok', 'used']);
      expect(b.door!.log.single.before, isNotNull);
    });

    test('the list and the scans survive closing the app with no connection', () async {
      final a = await phone('a');
      await a.openDoor('e-1', 'XY');
      shop.offline = true;
      await a.letIn(codes[2]);
      await pumpEventQueue();
      a.dispose();
      stores.remove(a);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final again = await phone('a');
      await again.openDoor('e-1', 'XY');
      expect([again.doorOnline, again.door!.inside, again.door!.queue.length], [false, 1, 1]);
      expect((await again.letIn(codes[2])).result, 'used');
      shop.offline = false;
      await again.syncDoor();
      expect(again.door!.queue, isEmpty);
      final other = await phone('b');
      await other.openDoor('e-1', 'XY');
      expect((await other.letIn(codes[2])).result, 'used');
    });
  });

  test('a withdrawal sent twice goes out once', () async {
    final account = MemoryAccount(artist()), shop = _LostAnswer(account);
    final a = await readyStore(account: account, shop: shop);
    await expectLater(a.withdraw(10000), throwsA(isA<OfflineException>()));
    await a.withdraw(10000);
    expect(shop.ids.toSet(), hasLength(1));
    expect(shop.ids, hasLength(2));
    await a.withdraw(5000);
    expect(shop.ids.toSet(), hasLength(2));
    a.dispose();
  });

  test('a wallet that loads late is not shown to the next person', () async {
    final account = MemoryAccount(artist()), shop = MemoryShop(account)..slowWallet = Completer<void>();
    final a = await readyStore(account: account, shop: shop);
    final loading = a.loadWallet();
    await a.signOut();
    shop.slowWallet!.complete();
    await loading;
    expect(a.wallet, isNull);
    a.dispose();
  });

  test('income is put on the right days, today last', () {
    final days = dated([700, 0, 500], DateTime(2026, 3, 1, 12));
    expect(days.map((d) => (d.day, d.amount)), [(DateTime(2026, 2, 27), 700), (DateTime(2026, 2, 28), 0), (DateTime(2026, 3, 1), 500)]);
  });

  test('fees are rounded as the server rounds them', () {
    const p = Prices({'booking_fee_pct': 4.1, 'withdraw_fee_pct': 1.5, 'withdraw_fee_min': 50});
    expect([p.bookingFee(1500), p.withdrawFee(2000), p.withdrawFee(100000)], [62, 50, 1500]);
  });

  test('the version on the profile page is the one that was built', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('\nversion: $appVersion+'));
  });
}

/// The withdrawal arrives, but its answer is lost once.
class _LostAnswer extends MemoryShop {
  _LostAnswer(super.people);
  final ids = <String>[];
  @override
  Future<void> withdraw(String id, int amount) async {
    ids.add(id);
    if (ids.length == 1) throw const OfflineException();
  }
}
