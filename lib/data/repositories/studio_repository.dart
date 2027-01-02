import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models.dart';
import '../server.dart';
import 'account_repository.dart' show SignedOutException;
import 'catalogue_repository.dart' show OfflineException;
import 'live_account_repository.dart';

/// One file on its way to the server. Keeps its place, so sending it again
/// after a lost connection continues where it stopped.
class FileUpload {
  FileUpload({required this.bucket, required this.path, required this.file, this.patient = false});
  final String bucket, path;
  final File file;

  /// Waits for a connection however long it takes, rather than failing.
  final bool patient;
  double progress = 0;
  bool cancelled = false;

  /// Nothing is moving, because there is no connection.
  bool waiting = false;
  String? _place; // the server's address for this upload
}

class UploadCancelled implements Exception {
  const UploadCancelled();
}

/// An artist's own releases, drafts included.
abstract interface class StudioRepository {
  Future<({List<Release> releases, int listeners})> load();
  Future<void> saveRelease(Release r);

  /// Adds a song whose file is already uploaded, or renames one.
  Future<void> saveSong(String releaseId, Track t);

  /// Deletes one song, or the whole draft.
  Future<void> delete(String releaseId, [Track? song]);

  /// Sends a release for review, or takes it back.
  Future<void> submit(String releaseId, bool on);
  Future<void> savePhoto(String path);
  Future<void> upload(FileUpload u, void Function() onProgress);

  /// A link that plays one of the artist's own songs for an hour.
  Future<Uri> songUrl(String file);
}

class LiveStudioRepository implements StudioRepository {
  LiveStudioRepository(this._account, {Server? server, this.pause = const Duration(seconds: 2)}) : _server = server ?? Server();
  final LiveAccountRepository _account;
  final Server _server;

  /// Wait before the first retry of an upload. Each later one waits longer.
  final Duration pause;

  /// The server takes pieces of exactly this size.
  static const piece = 6 * 1024 * 1024;
  static const types = {'mp3': 'audio/mpeg', 'm4a': 'audio/mp4', 'jpg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'};

  Future<Object?> _rpc(String name, Map<String, Object?> args) => _account.signedIn((t) => _server.rpc(name, args, token: t));

  @override
  Future<({List<Release> releases, int listeners})> load() async {
    final a = await _rpc('music_my_releases', const {}) as Map<String, dynamic>;
    return (
      listeners: a['listeners'] as int,
      releases: [
        for (final r in (a['releases'] as List).cast<Map<String, dynamic>>())
          Release(
            id: r['id'], artistId: r['artist_id'], title: r['title'], type: RType.values.byName(r['kind']), genre: r['genre'],
            year: DateTime.parse(r['release_at']).toLocal().year, date: DateTime.parse(r['release_at']).toLocal(), price: r['price'], desc: r['description'],
            upc: r['upc'], note: r['note'], sales: r['sold'] ?? 0,
            shares: [for (final x in ((r['shares'] as List?) ?? const []).cast<Map<String, dynamic>>()) ReleaseShare(x['id'], x['email'], x['role'], x['pct'], x['state'])],
            coverPath: Server.cover(r['cover_path']), coverFile: r['cover_path'],
            status: switch (r['state']) { 'draft' => 'Draft', 'review' => 'In review', 'returned' => 'Needs changes', 'removed' => 'Taken down', 'scheduled' => 'Scheduled', _ => 'Live' },
            tracks: [for (final t in (r['tracks'] as List).cast<Map<String, dynamic>>()) Track(t['id'], t['title'], t['duration_s'], t['plays'], price: t['price'], isrc: t['isrc'], streamed: true, file: t['audio_path'])],
          ),
      ],
    );
  }

  @override
  Future<void> saveRelease(Release r) => _rpc('music_my_save_release', {
        'd': {'id': r.id, 'title': r.title, 'kind': r.type.name, 'genre': r.genre, 'description': r.desc, 'cover_path': r.coverFile, 'release_at': r.date.toUtc().toIso8601String()},
      });
  @override
  Future<void> saveSong(String releaseId, Track t) => _rpc('music_my_save_song', {
        'd': {'id': t.id, 'release_id': releaseId, 'title': t.title, 'duration_s': t.dur, 'audio_path': t.file},
      });
  @override
  Future<void> submit(String releaseId, bool on) => _rpc('music_my_submit', {'p_id': releaseId, 'p_on': on});
  @override
  Future<void> savePhoto(String path) => _rpc('music_my_photo', {'p_path': path});
  @override
  Future<Uri> songUrl(String file) => _account.signedIn((t) => _server.signSong(file, token: t));

  @override
  Future<void> delete(String releaseId, [Track? song]) async {
    final files = (await _rpc('music_my_delete', {'p_release': releaseId, 'p_song': song?.id}) as List).cast<String>();
    if (files.isEmpty) return;
    try {
      await _account.signedIn((t) => _server.send('DELETE', '/storage/v1/object/music-audio', body: {'prefixes': files}, token: t));
    } on ServerException {
      // The song is gone from the release; a leftover file is harmless.
    } on OfflineException {
      // As above.
    }
  }

  // ------------------------------------------------------------ files

  @override
  Future<void> upload(FileUpload u, void Function() onProgress) async {
    final size = await u.file.length();
    for (var tries = 0;; tries++) {
      final before = u.progress;
      try {
        return await _send(u, size, onProgress);
      } on UploadCancelled {
        rethrow;
      } on SignedOutException {
        rethrow;
      } catch (e) {
        final refused = e is ServerException && e.status < 500 && e.status != 409 && e.status != 423;
        if (u.progress > before) tries = 0;
        // A file that is gone looks like a lost connection, so look for it.
        final wait = u.patient && e is OfflineException && u.file.existsSync();
        if (refused || tries >= 4 && !wait) {
          u.waiting = false;
          rethrow;
        }
        if (wait && !u.waiting) {
          u.waiting = true;
          onProgress();
        }
        await Future<void>.delayed(pause * pow(2, min(tries, 3)));
        if (u.cancelled) throw const UploadCancelled();
      }
    }
  }

  Future<http.Response> _raw(String method, String url, Map<String, String> headers, {Stream<List<int>> Function()? body, int length = 0}) => _account.signedIn((t) async {
        final a = await _server.raw(method, url, token: t, headers: {'Tus-Resumable': '1.0.0', ...headers}, body: body?.call(), length: length);
        if (a.statusCode >= 400) throw ServerException(a.statusCode == 413 ? 'This file is too big.' : 'The upload was refused. Try again.', status: a.statusCode);
        return a;
      });

  Future<void> _send(FileUpload u, int size, void Function() onProgress) async {
    var at = 0;
    if (u._place != null) {
      try {
        at = int.parse((await _raw('HEAD', u._place!, const {})).headers['upload-offset']!);
      } on ServerException catch (e) {
        if (e.status != 404 && e.status != 410) rethrow;
        u._place = null; // the server gave up waiting, so start again
      }
    }
    if (u._place == null) {
      String b64(String v) => base64Encode(utf8.encode(v));
      try {
        final a = await _raw('POST', '/storage/v1/upload/resumable', {
          'Upload-Length': '$size',
          'Upload-Metadata': 'bucketName ${b64(u.bucket)},objectName ${b64(u.path)},contentType ${b64(types[u.path.split('.').last]!)},cacheControl ${b64('31536000')}',
        });
        // Only the upload's name is taken, so the person's key goes to our server alone.
        u._place = '/storage/v1/upload/resumable/${Uri.parse(a.headers['location']!).path.split('/resumable/').last}';
      } on ServerException catch (e) {
        // The name is ours alone, so the last try arrived and its answer was lost.
        if (e.status == 409) return;
        rethrow;
      }
    }
    void show(int sent) {
      u.progress = sent / size;
      onProgress();
    }

    u.waiting = false;
    show(at);
    while (at < size) {
      if (u.cancelled) throw const UploadCancelled();
      final from = at, to = min(at + piece, size);
      final a = await _raw('PATCH', u._place!, {'Upload-Offset': '$from', 'Content-Type': 'application/offset+octet-stream'}, length: to - from, body: () {
        var sent = from;
        return u.file.openRead(from, to).map((bytes) {
          if (u.cancelled) throw const UploadCancelled();
          show(sent += bytes.length);
          return bytes;
        });
      });
      at = int.parse(a.headers['upload-offset'] ?? '$to');
      show(at);
    }
  }
}
