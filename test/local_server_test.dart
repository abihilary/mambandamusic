// The whole journey against the local server of the admin panel's repository:
//   dev/db.sh start && node dev/serve.mjs
//   flutter test test/local_server_test.dart --dart-define=MUSIC_SERVER=http://127.0.0.1:8794
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/live_account_repository.dart';
import 'package:mambanda_music/data/repositories/live_catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/studio_repository.dart';
import 'package:mambanda_music/data/server.dart';
import 'package:mambanda_music/state/areas/library_area.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  }, skip: Server.base.startsWith('http://127.0.0.1') ? false : 'needs the local server');
}
