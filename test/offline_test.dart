import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/phone_files.dart';
import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/state/store.dart';

import 'fakes.dart';
import 'live_catalogue_test.dart' show serving;

/// The live catalogue, with songs on a server in this test.
class _Songs implements CatalogueRepository {
  _Songs(this.url);
  final Uri url;
  final _real = serving();
  @override
  Future<Catalogue> load() => _real.load();
  @override
  Future<Catalogue?> last() async => null;
  @override
  Future<Uri> songUrl(String trackId) async => url;
}

void main() {
  late HttpServer server;
  late Directory dir;
  final song = List.generate(300000, (i) => Random(i).nextInt(256));
  final asked = <String?>[];
  var cut = false;

  setUp(() async {
    asked.clear();
    dir = Directory.systemTemp.createTempSync('kept');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((q) async {
      final range = q.headers.value('range'), from = range == null ? 0 : int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
      asked.add(range);
      q.response
        ..statusCode = range == null ? 200 : 206
        ..contentLength = song.length - from;
      if (cut) {
        cut = false;
        final socket = await q.response.detachSocket();
        socket.add(song.sublist(from, from + 120000));
        await socket.flush();
        socket.destroy();
        return;
      }
      q.response.add(song.sublist(from));
      await q.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    dir.deleteSync(recursive: true);
  });

  Future<AppStore> open(Account who) => readyStore(catalogue: _Songs(Uri.parse('http://127.0.0.1:${server.port}/a/t-1.mp3')), account: MemoryAccount(who), files: PhoneFiles(dir));
  Account owner() => Account(name: 'Awa', email: 'a@b.c', ownedTracks: {'t-1'});

  test('a song that is cut off continues where it stopped', () async {
    final s = await open(owner()), r = s.releases.single, t = r.tracks.single;
    cut = true;
    await s.keep([t]);
    expect(s.isKept(t), isFalse);
    expect(s.notice, contains('was not kept'));
    await s.keep([t]);
    expect(asked, [null, 'bytes=120000-']);
    expect(File(s.keptFile(t, r)!).readAsBytesSync(), song);
    s.dispose();

    final again = await open(owner());
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(again.keptSongs.single.$1.id, 't-1');
    await again.signOut();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(Directory('${dir.path}/songs').existsSync(), isFalse);
    again.dispose();
  });

  test('songs kept with Premium go when it ends, bought ones stay', () async {
    final account = Account(name: 'Awa', email: 'a@b.c', premium: PremiumPass(tier: 'individual', until: DateTime.now().add(const Duration(days: 1))));
    final s = await open(account), r = s.releases.single, t = r.tracks.single;
    expect(s.mayKeep(t, r), isTrue);
    await s.keep([t]);
    expect(s.keptFile(t, r), isNotNull);
    account.premium = null;
    await s.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect([s.mayKeep(t, r), s.isKept(t)], [false, false]);
    account.ownedTracks.add('t-1');
    await s.refresh();
    await s.keep([t]);
    expect(s.keptFile(t, r), isNotNull);
    s.dispose();
  });

  test('nobody keeps what they have not paid for', () async {
    final s = await open(listener()), r = s.releases.single;
    expect(s.mayKeep(r.tracks.single, r), isFalse);
    s.dispose();
  });
}
