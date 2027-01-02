import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mambanda_music/core/pick.dart';
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/live_account_repository.dart';
import 'package:mambanda_music/data/repositories/shop_repository.dart';
import 'package:mambanda_music/data/repositories/studio_repository.dart';
import 'package:mambanda_music/data/server.dart';
import 'package:mambanda_music/state/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'live_catalogue_test.dart' show serving;

/// Takes files in pieces as the real server does, and drops connections on request.
class FakeFiles {
  final bytes = BytesBuilder();
  int? size;
  int dropAfter = -1; // bytes of the next piece that arrive before the line drops
  int offline = 0; // how many of the next requests find no connection
  int offlineAfterDrop = 0;
  bool loseAnswer = false, forget = false, refuse = false;
  final asked = <String>[];

  late final server = Server(client: MockClient.streaming((q, body) async {
    http.StreamedResponse say(int status, [Map<String, String> headers = const {}, Object? json]) => http.StreamedResponse(Stream.value(utf8.encode(json == null ? '' : jsonEncode(json))), status, headers: headers);
    final path = q.url.path;
    if (path.endsWith('/token')) return say(200, {}, {'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600});
    if (path.endsWith('/music_account')) return say(200, {}, {'name': 'A', 'email': 'a@b.c', 'wants_artist': false, 'artist': null, 'saved': [], 'playlists': []});
    if (offline > 0) { offline--; throw http.ClientException('no connection'); }
    asked.add('${q.method} ${q.headers['Upload-Offset'] ?? ''}'.trim());
    expect(q.headers['Tus-Resumable'], '1.0.0');
    if (refuse) return say(403);
    switch (q.method) {
      case 'POST':
        if (size != null && bytes.length == size) return say(409);
        size = int.parse(q.headers['Upload-Length']!);
        return say(201, {'location': '/storage/v1/upload/resumable/abc'});
      case 'HEAD':
        if (forget) { forget = false; bytes.clear(); size = null; return say(404); }
        return say(200, {'upload-offset': '${bytes.length}'});
      default:
        final piece = await body.expand((b) => b).toList();
        if (q.headers['Upload-Offset'] != '${bytes.length}') return say(409);
        expect(piece.length == LiveStudioRepository.piece || bytes.length + piece.length == size, isTrue, reason: 'pieces have a fixed size');
        if (dropAfter >= 0) {
          bytes.add(piece.sublist(0, dropAfter));
          dropAfter = -1;
          offline = offlineAfterDrop;
          throw http.ClientException('connection lost');
        }
        bytes.add(piece);
        if (loseAnswer) { loseAnswer = false; throw http.ClientException('connection lost'); }
        return say(204, {'upload-offset': '${bytes.length}'});
    }
  }));

  Future<LiveStudioRepository> repo() async {
    final account = LiveAccountRepository(server: server);
    await account.signIn('a@b.c', 'x');
    return LiveStudioRepository(account, server: server, pause: Duration.zero);
  }
}

/// An artist's releases kept in memory, as the server would keep them.
class MemoryStudio implements StudioRepository {
  final releases = <Release>[];
  Object? failUpload;

  /// While set, uploads find no connection.
  Completer<void>? offline;
  final sent = <String>[];
  @override
  Future<({List<Release> releases, int listeners})> load() async => (releases: [...releases], listeners: 3);
  @override
  Future<void> saveRelease(Release r) async {
    final i = releases.indexWhere((x) => x.id == r.id);
    final kept = Release(id: r.id, artistId: r.artistId, title: r.title, type: r.type, genre: r.genre, year: r.year, tracks: i < 0 ? [] : releases[i].tracks, status: i < 0 ? 'Draft' : releases[i].status, note: i < 0 ? '' : releases[i].note, coverFile: r.coverFile);
    i < 0 ? releases.add(kept) : releases[i] = kept;
  }
  @override
  Future<void> saveSong(String releaseId, Track t) async {
    final tracks = releases.firstWhere((r) => r.id == releaseId).tracks;
    final i = tracks.indexWhere((x) => x.id == t.id);
    i < 0 ? tracks.add(t) : tracks[i] = t;
  }
  @override
  Future<void> delete(String releaseId, [Track? song]) async => song == null ? releases.removeWhere((r) => r.id == releaseId) : releases.firstWhere((r) => r.id == releaseId).tracks.removeWhere((t) => t.id == song.id);
  @override
  Future<void> submit(String releaseId, bool on) async => releases.firstWhere((r) => r.id == releaseId).status = on ? 'In review' : 'Draft';
  @override
  Future<void> savePhoto(String path) async => sent.add(path);
  @override
  Future<Uri> songUrl(String file) async => Uri.parse('https://x/$file');
  @override
  Future<void> upload(FileUpload u, void Function() onProgress) async {
    if (failUpload != null) throw failUpload!;
    if (offline != null) {
      u.waiting = true;
      onProgress();
      await offline!.future;
      u.waiting = false;
    }
    sent.add(u.path);
  }
}

void main() {
  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('music');
  });
  tearDown(() => dir.deleteSync(recursive: true));
  File make(int size) => File('${dir.path}/song.mp3')..writeAsBytesSync(List.generate(size, (i) => i * 7 % 251));
  FileUpload upload(File f, {bool patient = false}) => FileUpload(bucket: 'music-audio', path: 'r/s.mp3', file: f, patient: patient);

  group('uploading', () {
    const size = LiveStudioRepository.piece + 1000;

    test('sends every byte in pieces', () async {
      final files = FakeFiles(), file = make(size), shown = <double>[];
      final u = upload(file);
      await (await files.repo()).upload(u, () => shown.add(u.progress));
      expect(files.bytes.toBytes(), file.readAsBytesSync());
      expect(files.asked, ['POST', 'PATCH 0', 'PATCH ${LiveStudioRepository.piece}']);
      expect(shown.last, 1);
    });

    test('continues where a lost connection stopped', () async {
      final files = FakeFiles()..dropAfter = 5000, file = make(size);
      await (await files.repo()).upload(upload(file), () {});
      expect(files.asked.skip(1), ['PATCH 0', 'HEAD', 'PATCH 5000']);
      expect(files.bytes.toBytes(), file.readAsBytesSync());
    });

    test('a lost answer does not send the file twice', () async {
      final files = FakeFiles()..loseAnswer = true, file = make(3000);
      await (await files.repo()).upload(upload(file), () {});
      expect(files.asked, ['POST', 'PATCH 0', 'HEAD']);
      expect(files.bytes.length, 3000);
    });

    test('a song waits as long as it takes for a connection, then continues', () async {
      final files = FakeFiles()..dropAfter = 5000..offlineAfterDrop = 20, file = make(size), waited = <bool>[];
      final u = upload(file, patient: true);
      await (await files.repo()).upload(u, () { if (waited.isEmpty || waited.last != u.waiting) waited.add(u.waiting); });
      expect(waited, [false, true, false]);
      expect(files.asked.skip(1), ['PATCH 0', 'HEAD', 'PATCH 5000']);
      expect(files.bytes.toBytes(), file.readAsBytesSync());
    });

    test('a picture, or a file that is gone, does not wait for ever', () async {
      final files = FakeFiles()..offline = 100;
      await expectLater((await files.repo()).upload(upload(make(10)), () {}), throwsA(isA<OfflineException>()));
      final file = make(3000), u = upload(file, patient: true);
      await expectLater((await files.repo()).upload(u, () { if (u.waiting && file.existsSync()) file.deleteSync(); }), throwsA(isA<OfflineException>()));
      expect(u.waiting, isFalse);
      expect(files.offline, greaterThan(50));
    });

    test('starts again when the server forgot the first part', () async {
      final files = FakeFiles()..dropAfter = 100..forget = true, file = make(3000);
      await (await files.repo()).upload(upload(file), () {});
      expect(files.bytes.toBytes(), file.readAsBytesSync());
    });

    test('a refusal is final, and cancelling stops', () async {
      final files = FakeFiles()..refuse = true;
      final repo = await files.repo();
      await expectLater(repo.upload(upload(make(10)), () {}), throwsA(isA<ServerException>()));
      expect(files.asked, ['POST']);
      files.refuse = false;
      await expectLater(repo.upload(upload(make(10))..cancelled = true, () {}), throwsA(isA<UploadCancelled>()));
      expect(files.bytes.length, 0);
    });
  });

  group('without a connection', () {
    test('one that is cut while it is being secured counts as none', () async {
      final server = Server(client: MockClient((_) async => throw const HandshakeException('cut')));
      await expectLater(server.rpc('music_catalogue', const {}), throwsA(isA<OfflineException>()));
      await expectLater(server.raw('HEAD', '/x', token: 't'), throwsA(isA<OfflineException>()));
    });

    testWidgets('a server that never answers is given up on', (t) async {
      Object? error;
      unawaited(Server(client: MockClient((_) => Completer<http.Response>().future)).rpc('music_catalogue', const {}).then((_) {}, onError: (Object e) => error = e));
      await t.pump(const Duration(seconds: 29));
      expect(error, isNull);
      await t.pump(const Duration(seconds: 2));
      expect(error, isA<OfflineException>());
    });
  });

  test('songs that would not work are refused with a reason', () {
    String? p({String name = 'a.mp3', int bytes = 5000000, int seconds = 200}) => songProblem(name: name, bytes: bytes, seconds: seconds);
    expect(p(), isNull);
    expect(p(name: 'A.M4A', bytes: 10500000, seconds: 240), isNull, reason: '320 kbps is allowed');
    expect(p(name: 'a.wav'), contains('MP3 or M4A'));
    expect(p(bytes: 60000000), contains('50 MB'));
    expect(p(seconds: 0), contains('could not be opened'));
    expect(p(seconds: 4), contains('10 seconds'));
    expect(p(name: 'a.m4a', bytes: 30000000, seconds: 200), contains('320 kbps'));
    expect(songTitle('03 - Mon_Amour.mp3'), 'Mon Amour');
  });

  group('an artist', () {
    late MemoryStudio studio;
    Future<AppStore> open({Account? account}) async {
      final who = MemoryAccount(account ?? artist()), s = AppStore(catalogue: serving(), account: who, shop: DemoShopRepository(who), studio: studio, splash: Duration.zero);
      await s.ready;
      await s.loadOwn();
      return s;
    }
    setUp(() => studio = MemoryStudio());

    test('drafts stay out of the public music', () async {
      final s = await open();
      final r = s.newRelease()..title = 'Mine';
      await s.saveRelease(r);
      expect(s.mine.single.title, 'Mine');
      expect(s.live.any((x) => x.id == r.id), isFalse);
      expect(s.rel(r.id)?.title, 'Mine');
      expect(s.me.listeners, 3);
      s.dispose();
    });

    test('songs are added one after the other, and a failed one can be tried again', () async {
      final s = await open();
      final r = s.newRelease()..title = 'Mine';
      await s.saveRelease(r);
      studio.failUpload = const OfflineException();
      s.addSong(r, file: make(10), title: 'One', seconds: 100);
      s.addSong(r, file: make(10), title: 'Two', seconds: 100);
      await pumpEventQueue();
      expect(s.uploads.map((u) => u.error), everyElement(isA<OfflineException>()));
      studio.failUpload = null;
      s.retryUpload(s.uploads.first);
      await pumpEventQueue();
      expect(s.mine.single.tracks.single.title, 'One');
      expect(s.uploads.single.track.title, 'Two');
      expect(studio.sent.single, matches(RegExp('^${r.id}/[0-9a-f-]{36}\\.mp3\$')));
      s.dispose();
    });

    test('signing out drops the releases and stops uploads', () async {
      final s = await open();
      await s.saveRelease(s.newRelease()..title = 'Mine');
      studio.failUpload = const OfflineException();
      s.addSong(s.own.single, file: make(10), title: 'One', seconds: 100);
      final u = s.uploads.single;
      await s.signOut();
      expect([s.own, s.uploads], everyElement(isEmpty));
      expect(u.cancelled, isTrue);
      s.dispose();
    });

    test('a listener never asks for releases', () async {
      final s = await open(account: listener());
      expect(s.ownLoaded, isFalse);
      s.dispose();
    });
  });

  test('plays go to the server for members only', () async {
    for (final (account, counted) in [(listener(), 1), (Account.guest(), 0)]) {
      final s = await readyStore(catalogue: serving(), account: MemoryAccount(account));
      final t = Track('11111111-1111-4111-8111-111111111111', 'x', 60, 0, streamed: true);
      await s.heard(t, s.releases.first);
      expect(t.plays, counted);
      expect(s.avail, 0, reason: 'nobody is paid by the phone');
      s.dispose();
    }
  });
}
