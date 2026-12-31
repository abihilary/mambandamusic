import 'package:flutter_test/flutter_test.dart';
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/features/studio/analytics_page.dart';
import 'package:mambanda_music/state/store.dart';

import 'fakes.dart';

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

    test('unreadable session storage leads to sign-in', () async {
      final a = await readyStore(session: BrokenSession());
      expect(a.loadState, LoadState.ready);
      expect(a.loggedIn, isFalse);
      a.dispose();
    });

    test('closing the store while it loads does not crash', () async {
      final a = AppStore(session: MemorySession(), splash: Duration.zero)..dispose();
      await a.ready;
    });
  });

  test('sign-in is remembered and sign-out forgets it', () async {
    final session = MemorySession();
    final a = await readyStore(session: session);
    await a.signIn(listener());
    final b = await readyStore(session: session);
    expect(b.user?.name, 'Awa');
    await b.signOut();
    expect(session.user, isNull);
    a.dispose();
    b.dispose();
  });

  group('cart', () {
    test('tickets carry a 5% booking fee, music does not', () {
      s.addRelease('r5');
      s.addTickets('e2', {'a': 2});
      expect(s.subTotal, 1000 + 2 * 5000);
      expect(s.bookingFee, 500);
      expect(s.cartTotal, 11500);
    });

    test('an album replaces its own songs already in the cart', () {
      s.addTrack('r5t2');
      s.addRelease('r5');
      expect(s.lines, hasLength(1));
    });

    test('buying gives ownership once and empties the cart', () {
      s.addTrack('r5t2');
      s.addTickets('e2', {'a': 2});
      final receipt = s.fulfill();
      expect(receipt.total, 300 + 10500);
      expect(s.cart, isEmpty);
      expect(s.tickets, hasLength(2));
      expect(s.addTrack('r5t2'), 'You already own this song');
    });
  });

  group('wallet', () {
    final momo = PayoutMethod('m', 'MTN MoMo', '670 *** 456', 'Awa');

    test('withdrawals respect the minimum and the balance', () {
      expect(s.withdraw(1999, momo), isNotNull);
      expect(s.withdraw(s.avail + 1, momo), isNotNull);
      final before = s.avail;
      expect(s.withdraw(10000, momo), isNull);
      expect(s.avail, before - 10000);
    });

    test('a store upgrade is refused without enough money', () {
      s.avail = 9999;
      expect(s.upgradeDistribution(s.rel('r2')!, 'all'), isNotNull);
      expect(s.avail, 9999);
    });
  });

  test('a ticket is let in once, and never at another show', () {
    s.addTickets('e2', {'a': 1});
    s.fulfill();
    final code = s.tickets.single.code;
    expect(s.scan(s.ev('e3')!, code), 'Not a ticket for this event');
    expect(s.scan(s.ev('e2')!, code), 'Valid');
    expect(s.scan(s.ev('e2')!, code), 'Already used');
  });

  test('daily income counts earnings only, on the right day', () {
    final now = DateTime(2026, 3, 2, 12);
    final days = dailyIncome([
      LedgerEntry('1', 'sale', 500, 'sales', DateTime(2026, 3, 2, 1)),
      LedgerEntry('2', 'tip', 200, 'tips', DateTime(2026, 2, 28, 23)),
      LedgerEntry('3', 'payout', -900, 'payout', DateTime(2026, 3, 2)),
      LedgerEntry('4', 'budget returned', 700, 'ads', DateTime(2026, 3, 2)),
      LedgerEntry('5', 'old', 100, 'sales', DateTime(2026, 1, 1)),
    ], now);
    expect(days, hasLength(14));
    expect(days.last.amount, 500);
    expect(days[11].amount, 200);
    expect(days.fold(0, (a, d) => a + d.amount), 700);
  });

  // Known faults in the demo. Remove each skip when its stage of the work fixes it.
  group('known demo faults', () {
    test('a new artist starts with an empty wallet', () async {
      await s.signIn(artist());
      expect(s.avail, 0);
    }, skip: 'Stage 1');

    test('the next person does not inherit purchases or Premium', () async {
      s.addPlan();
      s.addTrack('r5t2');
      s.fulfill();
      await s.signOut();
      expect(s.prem, isFalse);
      expect(s.ownedT, isEmpty);
    }, skip: 'Stage 1');

    test('a song is not charged on top of its album', () {
      s.addRelease('r5');
      expect(s.addTrack('r5t2'), isNotNull);
    }, skip: 'Stage 3');

    test('a sale is shared by the splits', () {
      final before = s.pending;
      s.addRelease('r1');
      s.fulfill();
      expect(s.pending - before, (1500 * .88 * .70).round());
    }, skip: 'Stage 3');

    test('the withdrawal limit covers the whole month', () {
      s.avail = 5000000;
      expect(s.withdraw(1000000, s.methods.first), isNull);
      expect(s.withdraw(1000000, s.methods.first), isNotNull);
    }, skip: 'Stage 3');

    test('a show cannot be oversold', () {
      s.addTickets('e1', {'d': 50});
      s.fulfill();
      expect(s.tickets.length, lessThanOrEqualTo(6));
    }, skip: 'Stage 4');
  });
}
