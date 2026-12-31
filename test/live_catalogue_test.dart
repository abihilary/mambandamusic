import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/live_catalogue_repository.dart';
import 'package:mambanda_music/data/server.dart';
import 'package:mambanda_music/state/store.dart';

import 'fakes.dart';

/// What the music server answers, in its own field names.
Map<String, Object?> answer({bool withMusic = true}) => {
      'artists': [if (withMusic) {'id': 'a1', 'name': 'Awa Ngo', 'genre': 'Makossa', 'city': 'Buea', 'bio': '', 'photo_path': 'artists/p 1.png', 'verified': true}],
      'releases': [
        if (withMusic)
          {
            'id': 'r-1', 'artist_id': 'a1', 'title': 'Première Lumière', 'kind': 'ep', 'genre': 'Makossa', 'description': '', 'price': 1000,
            'cover_path': 'releases/c.png', 'release_at': '2026-12-31T10:00:00+00:00',
            'tracks': [{'id': 't-1', 'title': 'Morning', 'duration_s': 205, 'price': 300, 'explicit': false}],
          },
      ],
      'events': [
        if (withMusic)
          {'id': 'e-1', 'artist_id': null, 'title': 'Night in Buea', 'venue': 'Hall', 'city': 'Buea', 'online': false, 'starts_at': '2027-03-01T19:00:00+00:00', 'description': '', 'cover_path': null,
            'tickets': [{'id': 'tk', 'name': 'Regular', 'price': 3000, 'capacity': 200}]},
      ],
      'home': [if (withMusic) {'id': 'h', 'title': 'Hear it first', 'subtitle': '', 'sponsored': true, 'release_id': 'r-1', 'event_id': null}],
      'settings': {'music_fee_pct': 15, 'booking_fee_pct': 7.5, 'min_withdrawal': 3000, 'premium_individual': 1200},
    };

http.Response reply(Object? body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code);
LiveCatalogueRepository catalogueFrom(Future<http.Response> Function(http.Request) answer) => LiveCatalogueRepository(server: Server(client: MockClient(answer)));
LiveCatalogueRepository serving({bool withMusic = true}) => LiveCatalogueRepository(server: Server(client: MockClient((_) async => reply(answer(withMusic: withMusic)))));

void main() {
  test('approved music arrives whole, and no demo music with it', () async {
    final s = await readyStore(catalogue: serving());
    final r = s.releases.single;
    expect(r.title, 'Première Lumière');
    expect(r.type, RType.ep);
    expect(r.coverPath, endsWith('/music-covers/releases/c.png'));
    expect(r.tracks.single.streamed, isTrue);
    expect(s.artist('a1').photo, endsWith('/artists/p%201.png'));
    expect(s.artist(s.events.single.artistId).name, 'Mambanda');
    expect(s.home.single.releaseId, 'r-1');
    expect([s.avail, s.pending, s.totalEarn, s.ledger.length, s.campaigns.length, s.methods.length], everyElement(0));
    s.dispose();
  });

  test('prices come from the admin panel', () async {
    final s = await readyStore(catalogue: serving());
    s.addTickets('e-1', {'tk': 2});
    expect(s.bookingFee, 450);
    expect(s.prices.artistShare, closeTo(.85, .0001));
    expect(s.prices.premium.first.price, 1200);
    expect(s.prices.option('family').price, 2500);
    s.dispose();
  });

  test('a refresh drops what was taken down, also from the cart', () async {
    var up = true, broken = false;
    final s = await readyStore(catalogue: LiveCatalogueRepository(server: Server(client: MockClient((_) async => broken ? reply({}, 500) : reply(answer(withMusic: up))))));
    s.addTrack('t-1');
    broken = true;
    expect(await s.refresh(), isFalse);
    expect(s.releases, hasLength(1));
    broken = false;
    up = false;
    expect(await s.refresh(), isTrue);
    expect(s.releases, isEmpty);
    expect(s.cart, isEmpty);
    expect(s.lines, isEmpty);
    s.dispose();
  });

  test('no connection reads as offline, a server fault as failed', () async {
    final off = LiveCatalogueRepository(server: Server(client: MockClient((_) async => throw http.ClientException('no network'))));
    await expectLater(off.load(), throwsA(isA<OfflineException>()));
    final s = await readyStore(catalogue: LiveCatalogueRepository(server: Server(client: MockClient((_) async => reply({}, 500)))));
    expect(s.loadState, LoadState.failed);
    s.dispose();
  });

  test('a song link is signed, and refused once the song is taken down', () async {
    String? path = 'r-1/x y.mp3';
    final repo = LiveCatalogueRepository(server: Server(client: MockClient((q) async {
      if (q.url.path.endsWith('music_song_path')) return reply(path);
      expect(q.url.toString(), endsWith('/object/sign/music-audio/r-1/x%20y.mp3'));
      return reply({'signedURL': '/object/sign/music-audio/r-1/x%20y.mp3?token=abc'});
    })));
    expect((await repo.songUrl('t-1')).toString(), endsWith('/storage/v1/object/sign/music-audio/r-1/x%20y.mp3?token=abc'));
    path = null;
    await expectLater(repo.songUrl('t-1'), throwsException);
  });
}
