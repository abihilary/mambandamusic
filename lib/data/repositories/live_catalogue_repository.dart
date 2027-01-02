import 'dart:async';
import 'dart:convert';

import '../models.dart';
import '../phone_files.dart';
import '../server.dart';
import 'catalogue_repository.dart';

/// Approved music, shows, featured items and prices, managed in the admin panel.
class LiveCatalogueRepository implements CatalogueRepository {
  LiveCatalogueRepository({Server? server, PhoneFiles? files}) : _server = server ?? Server(), _files = files ?? PhoneFiles();
  final Server _server;
  final PhoneFiles _files;
  static const _copy = 'catalogue.json';

  static List<Map<String, dynamic>> _rows(Object? v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();

  @override
  Future<Catalogue> load() async {
    final c = await _server.rpc('music_catalogue', const {}) as Map<String, dynamic>;
    final read = _read(c);
    unawaited(_files.write(_copy, jsonEncode(c)));
    return read;
  }

  @override
  Future<Catalogue?> last() async {
    final kept = await _files.read(_copy);
    try {
      return kept == null ? null : _read(jsonDecode(kept) as Map<String, dynamic>);
    } catch (_) {
      return null; // written by another version of the app
    }
  }

  static Catalogue _read(Map<String, dynamic> c) => Catalogue(
      demo: false,
      artists: [
        for (final a in _rows(c['artists'])) Artist(a['id'], a['name'], a['genre'], a['city'], a['followers'] ?? 0, 0, a['bio'], photo: Server.cover(a['photo_path'])),
      ],
      releases: [
        for (final r in _rows(c['releases']))
          Release(
            id: r['id'], artistId: r['artist_id'], title: r['title'], type: RType.values.byName(r['kind']), genre: r['genre'],
            year: DateTime.parse(r['release_at']).toLocal().year, date: DateTime.parse(r['release_at']).toLocal(),
            price: r['price'], desc: r['description'], coverPath: Server.cover(r['cover_path']),
            tracks: [for (final t in _rows(r['tracks'])) Track(t['id'], t['title'], t['duration_s'], t['plays'] ?? 0, price: t['price'], streamed: true)],
          ),
      ],
      events: [
        for (final e in _rows(c['events']))
          EventItem(
            e['id'], e['title'], e['artist_id'] ?? '', e['venue'], e['city'], DateTime.parse(e['starts_at']).toLocal(),
            [for (final t in _rows(e['tickets'])) Tier(t['id'], t['name'], t['price'], t['capacity'], (t['capacity'] as int) - (t['left'] as int? ?? t['capacity'] as int), left: t['left'])],
            online: e['online'], desc: e['description'], cover: Server.cover(e['cover_path']),
          ),
      ],
      moods: [],
      reels: [],
      home: [
        for (final h in _rows(c['home']))
          HomeSlot(title: h['title'], subtitle: h['subtitle'], sponsored: h['sponsored'], releaseId: h['release_id'], eventId: h['event_id']),
      ],
      prices: Prices.fromSettings((c['settings'] as Map<String, dynamic>).cast<String, num>()),
    );

  /// A link that plays one approved song for an hour.
  @override
  Future<Uri> songUrl(String trackId) async {
    final path = await _server.rpc('music_song_path', {'p_track': trackId}) as String?;
    if (path == null) throw Exception('This song is not available');
    return _server.signSong(path);
  }
}
