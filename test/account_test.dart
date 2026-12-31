import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/live_account_repository.dart';
import 'package:mambanda_music/data/server.dart';
import 'package:mambanda_music/state/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'live_catalogue_test.dart' show answer, catalogueFrom, reply, serving;

const song = '11111111-1111-4111-8111-111111111111', singer = '22222222-2222-4222-8222-222222222222';

/// A stand-in for the sign-in server that replaces its keys as the real one does.
class FakeAuth {
  int keys = 0, renewals = 0, life = 3600;
  String? refuse; // an error code for every sign-in request
  bool down = false, blocked = false;
  final asked = <String>[];

  Map<String, Object?> _session() => {'access_token': 'a${++keys}', 'refresh_token': 'r$keys', 'expires_in': life, 'user': {}};

  late final server = Server(client: MockClient((q) async {
    final what = '${q.url.pathSegments.last}${q.url.hasQuery ? '?${q.url.query}' : ''}';
    asked.add(what);
    if (down) return reply({}, 503);
    final body = q.body.isEmpty ? {} : jsonDecode(q.body) as Map;
    if (what == 'token?grant_type=refresh_token') {
      renewals++;
      return body['refresh_token'] == 'r$keys' ? reply(_session()) : reply({'error_code': 'refresh_token_not_found'}, 400);
    }
    if (refuse != null) return reply({'error_code': refuse, 'msg': 'raw server words'}, 400);
    if (what.startsWith('token') || what == 'verify') return reply(_session());
    if (what == 'signup') return reply({'id': 'u', 'identities': body['email'] == 'known@example.com' ? [] : [{}]});
    if (what == 'logout?scope=local') return http.Response('', 204);
    if (what.startsWith('recover')) return reply({});
    if (q.headers['Authorization'] != 'Bearer a$keys') return reply({'code': 'PGRST303', 'message': 'JWT expired'}, 401);
    if (blocked) return reply({'code': 'PT403', 'message': 'blocked'}, 403);
    if (what == 'music_account') {
      return reply({
        'name': 'Awa', 'email': 'awa@example.com', 'wants_artist': false, 'artist': null,
        'saved': [{'kind': 'track', 'id': song}, {'kind': 'artist', 'id': singer}],
        'playlists': [{'id': singer, 'name': 'Road', 'tracks': [song]}],
      });
    }
    return http.Response('', 204);
  }));
  LiveAccountRepository repo() => LiveAccountRepository(server: server);
}

void main() {
  late FakeAuth auth;
  setUp(() {
    SharedPreferences.setMockInitialValues({'user.name': 'Demo Listener'});
    auth = FakeAuth();
  });

  group('session', () {
    test('signing in brings the library, and survives closing the app', () async {
      expect(await auth.repo().restore(), isNull);
      final a = await auth.repo().signIn('awa@example.com', 'x');
      expect(a.tracks, {song});
      expect(a.artists, {singer});
      expect(a.playlists.single.ids, [song]);
      expect((await auth.repo().restore())?.name, 'Awa');
    });

    test('an old key is renewed once, however many calls wait for it', () async {
      auth.life = 0;
      final r = auth.repo();
      await r.signIn('awa@example.com', 'x');
      auth.life = 3600;
      auth.renewals = 0;
      await Future.wait([r.reload(), r.rename('A'), r.save('track', [song], true)]);
      expect(auth.renewals, 1);
    });

    test('a key refused early is renewed and the call repeated', () async {
      final r = auth.repo();
      await r.signIn('awa@example.com', 'x');
      final stored = (await SharedPreferences.getInstance()).getString('music.session')!;
      await (await SharedPreferences.getInstance()).setString('music.session', stored.replaceFirst('a1', 'stale'));
      expect((await auth.repo().restore())?.name, 'Awa');
      expect(auth.renewals, 1);
    });

    test('a session ended on the server signs out; a server in trouble does not', () async {
      await auth.repo().signIn('awa@example.com', 'x');
      auth.down = true;
      await expectLater(auth.repo().restore(), throwsA(isA<ServerException>()));
      auth.down = false;
      expect((await auth.repo().restore())?.name, 'Awa');
      auth.keys = 50;
      await expectLater(auth.repo().restore(), throwsA(isA<SignedOutException>()));
      expect(await auth.repo().restore(), isNull);
    });

    test('a blocked account is not let in', () async {
      auth.blocked = true;
      await expectLater(auth.repo().signIn('awa@example.com', 'x'), throwsA(isA<SignedOutException>().having((e) => e.message, 'words', contains('blocked'))));
      expect(await auth.repo().restore(), isNull);
    });

    test('signing out forgets the key even without a connection', () async {
      final r = auth.repo();
      await r.signIn('awa@example.com', 'x');
      auth.down = true;
      await r.signOut();
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    test('a guest is remembered until they sign in', () async {
      await auth.repo().continueAsGuest();
      expect((await auth.repo().restore())?.guest, isTrue);
      await auth.repo().signIn('awa@example.com', 'x');
      expect((await auth.repo().restore())?.guest, isFalse);
    });
  });

  test('refusals are explained in plain words', () async {
    final r = auth.repo();
    await expectLater(r.signUp(name: 'A', email: 'known@example.com', password: 'x', artist: false), throwsA(isA<ServerException>().having((e) => e.message, 'words', contains('already has'))));
    auth.refuse = 'invalid_credentials';
    await expectLater(r.signIn('a@b.c', 'x'), throwsA(isA<ServerException>().having((e) => e.message, 'words', 'Wrong email or password.')));
    auth.refuse = 'email_not_confirmed';
    await expectLater(r.signIn('a@b.c', 'x'), throwsA(isA<EmailNotConfirmed>()));
  });

  test('a new password needs the code first, and then signs in', () async {
    final r = auth.repo();
    await r.requestPasswordReset('awa@example.com');
    await r.confirmPasswordReset('awa@example.com', '123456');
    expect(await auth.repo().restore(), isNull, reason: 'the code alone does not sign in');
    expect((await r.setNewPassword('long enough')).name, 'Awa');
    expect(auth.asked.where((x) => x == 'user'), hasLength(1));
  });

  group('library', () {
    test('changes are saved in order, and one that fails is taken back', () async {
      final account = MemoryAccount(listener());
      final s = await readyStore(catalogue: serving(), account: account);
      s.toggleLikeT(song);
      s.toggleFollow(singer);
      final p = s.newPlaylist('Road', song);
      await s.refresh();
      expect(account.saves, ['track 1 true', 'artist 1 true', 'playlist Road 1']);

      s.toggleFollow(singer);
      s.newPlaylist('Road', song);
      account.failSaves = Exception('no network');
      s.addToPlaylist(p, singer);
      s.toggleLikeT(song);
      await s.settled;
      expect(s.likedT, isEmpty);
      expect(p.ids, [song]);
      expect(s.notice, contains('Could not save'));
      s.dispose();
    });

    test('what a guest liked joins their account', () async {
      final account = MemoryAccount(Account.guest(), Account(name: 'Awa', email: 'a@b.c', tracks: {singer}));
      final s = await readyStore(catalogue: serving(), account: account);
      s.toggleLikeT(song);
      s.newPlaylist('Road', song);
      expect(account.saves, isEmpty);
      s.leaveGuest();
      expect(s.loggedIn, isFalse);
      await s.signIn('a@b.c', 'x');
      expect(s.likedT, {song, singer});
      await s.settled;
      expect(account.saves, ['track 1 true', 'playlist Road 1']);
      s.dispose();
    });
  });

  group('the next person on the same phone', () {
    test('starts with nothing of the last one', () async {
      final account = MemoryAccount(artist());
      final s = await readyStore(catalogue: serving(), account: account);
      s..addPlan()..addTrack('t-1')..toggleLikeT(song)..newPlaylist('Mine');
      s.addTickets('e-1', {'tk': 1});
      s.fulfill();
      s.addReel(caption: 'x', videoName: 'x');
      s.avail = 500;
      await s.signOut();
      account.next = Account(name: 'Paul', email: 'p@b.c', artist: const ArtistProfile(id: 'other', name: 'Paul', state: 'pending'));
      await s.signIn('p@b.c', 'x');
      expect(s.prem, isFalse);
      expect([s.ownedT, s.ownedR, s.likedT, s.playlists, s.tickets, s.recent, s.cart, s.reels, s.mine, s.ledger, s.methods], everyElement(isEmpty));
      expect([s.avail, s.pending, s.totalEarn], everyElement(0));
      expect(s.me.name, 'Paul');
      s.dispose();
    });

    testWidgets('is not paid money that was clearing for the last one', (t) async {
      final s = AppStore(account: MemoryAccount(artist()), catalogue: serving(), splash: Duration.zero);
      await t.pump(Duration.zero);
      s.ledgerAdd('sale', 900, 'sales', pending: true);
      expect(s.pending, 900);
      s.signOut();
      await t.pump(const Duration(seconds: 30));
      expect([s.avail, s.pending], [0, 0]);
      s.dispose();
    });
  });

  test("an approved artist's live music is theirs, and disappears when taken down", () async {
    var up = true;
    final account = MemoryAccount(Account(name: 'Awa', email: 'a@b.c', artist: const ArtistProfile(id: 'a1', name: 'Awa Ngo', followers: 7)));
    final s = await readyStore(catalogue: catalogueFrom((_) async => reply(answer(withMusic: up))), account: account);
    expect(s.mine.single.id, 'r-1');
    expect(s.me.followers, 7);
    up = false;
    await s.refresh();
    expect(s.mine, isEmpty);
    expect(s.me.name, 'Awa Ngo');
    s.dispose();
  });

  test('a session that ends while the app is open signs out and says why', () async {
    final account = MemoryAccount(listener())..failSaves = const SignedOutException();
    final s = await readyStore(catalogue: serving(), account: account);
    s.toggleLikeT(song);
    await s.settled;
    expect(s.loggedIn, isFalse);
    expect(s.notice, 'Please sign in again.');
    s.dispose();
  });
}
