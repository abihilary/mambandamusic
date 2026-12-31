import '../models.dart';
import '../server.dart';
import 'catalogue_repository.dart';

/// Approved music, shows, featured items and prices, managed in the admin panel.
class LiveCatalogueRepository implements CatalogueRepository {
  LiveCatalogueRepository({Server? server}) : _server = server ?? Server();
  final Server _server;

  static List<Map<String, dynamic>> _rows(Object? v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();

  @override
  Future<Catalogue> load() async {
    final c = await _server.rpc('music_catalogue', const {}) as Map<String, dynamic>;
    return Catalogue(
      demo: false,
      artists: [
        for (final a in _rows(c['artists'])) Artist(a['id'], a['name'], a['genre'], a['city'], 0, 0, a['bio'], photo: Server.cover(a['photo_path'])),
      ],
      releases: [
        for (final r in _rows(c['releases']))
          Release(
            id: r['id'], artistId: r['artist_id'], title: r['title'], type: RType.values.byName(r['kind']), genre: r['genre'],
            year: DateTime.parse(r['release_at']).toLocal().year, date: DateTime.parse(r['release_at']).toLocal(),
            price: r['price'], desc: r['description'], coverPath: Server.cover(r['cover_path']),
            tracks: [for (final t in _rows(r['tracks'])) Track(t['id'], t['title'], t['duration_s'], 0, price: t['price'], streamed: true)],
          ),
      ],
      events: [
        for (final e in _rows(c['events']))
          EventItem(
            e['id'], e['title'], e['artist_id'] ?? '', e['venue'], e['city'], DateTime.parse(e['starts_at']).toLocal(),
            [for (final t in _rows(e['tickets'])) Tier(t['id'], t['name'], t['price'], t['capacity'], 0)],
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
  }

  /// A link that plays one approved song for an hour.
  @override
  Future<Uri> songUrl(String trackId) async {
    final path = await _server.rpc('music_song_path', {'p_track': trackId}) as String?;
    if (path == null) throw Exception('This song is not available');
    final signed = await _server.send('POST', '/storage/v1/object/sign/music-audio/${Server.encode(path)}', body: {'expiresIn': 3600}) as Map<String, dynamic>;
    return Uri.parse('${Server.base}/storage/v1${signed['signedURL']}');
  }
}
