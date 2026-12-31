import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';
import '../seed.dart';
import 'catalogue_repository.dart';

/// Both are public by design: the database decides what this key may see.
const _base = 'https://vnmmqujmeoamuksgdoqd.supabase.co';
const _key = 'sb_publishable_ImOqFcjPQ4I7uwlf5UHeOA_ykbjOkgz';

/// Approved music, shows, featured items and prices, managed in the admin panel.
class LiveCatalogueRepository implements CatalogueRepository {
  LiveCatalogueRepository({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<Object?> _post(String path, Map<String, Object?> body) async {
    final http.Response res;
    try {
      res = await _client
          .post(Uri.parse('$_base$path'), headers: {'apikey': _key, 'Content-Type': 'application/json'}, body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const OfflineException();
    } on http.ClientException {
      throw const OfflineException();
    }
    if (res.statusCode != 200) throw Exception('Music server answered ${res.statusCode}');
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  static String? _cover(Object? path) =>
      path == null ? null : '$_base/storage/v1/object/public/music-covers/${(path as String).split('/').map(Uri.encodeComponent).join('/')}';

  static List<Map<String, dynamic>> _rows(Object? v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();

  @override
  Future<Catalogue> load() async {
    final c = await _post('/rest/v1/rpc/music_catalogue', const {}) as Map<String, dynamic>;
    return Catalogue(
      demo: false,
      artists: [
        // The person using Studio on this phone, until artist accounts are real.
        Artist(kMe, 'You', '', '', 0, 0, ''),
        for (final a in _rows(c['artists'])) Artist(a['id'], a['name'], a['genre'], a['city'], 0, 0, a['bio'], photo: _cover(a['photo_path'])),
      ],
      releases: [
        for (final r in _rows(c['releases']))
          Release(
            id: r['id'], artistId: r['artist_id'], title: r['title'], type: RType.values.byName(r['kind']), genre: r['genre'],
            year: DateTime.parse(r['release_at']).toLocal().year, date: DateTime.parse(r['release_at']).toLocal(),
            price: r['price'], desc: r['description'], coverPath: _cover(r['cover_path']),
            tracks: [for (final t in _rows(r['tracks'])) Track(t['id'], t['title'], t['duration_s'], 0, price: t['price'], streamed: true)],
          ),
      ],
      events: [
        for (final e in _rows(c['events']))
          EventItem(
            e['id'], e['title'], e['artist_id'] ?? '', e['venue'], e['city'], DateTime.parse(e['starts_at']).toLocal(),
            [for (final t in _rows(e['tickets'])) Tier(t['id'], t['name'], t['price'], t['capacity'], 0)],
            online: e['online'], desc: e['description'], cover: _cover(e['cover_path']),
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
  }

  /// A link that plays one approved song for an hour.
  @override
  Future<Uri> songUrl(String trackId) async {
    final path = await _post('/rest/v1/rpc/music_song_path', {'p_track': trackId}) as String?;
    if (path == null) throw Exception('This song is not available');
    final signed = await _post('/storage/v1/object/sign/music-audio/${path.split('/').map(Uri.encodeComponent).join('/')}', {'expiresIn': 3600}) as Map<String, dynamic>;
    return Uri.parse('$_base/storage/v1${signed['signedURL']}');
  }
}
