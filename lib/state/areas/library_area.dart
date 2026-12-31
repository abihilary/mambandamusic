import 'dart:math';

import '../../data/models.dart';
import 'catalogue_area.dart';

/// What the listener liked, bought, booked and saved.
mixin LibraryArea on CatalogueArea {
  final Set<String> likedT = {'r5t2', 'r1t3'}, likedR = {}, following = {'ar2'}, ownedT = {}, ownedR = {};
  final List<String> recent = [];
  final List<TicketItem> tickets = [];
  final List<Playlist> playlists = [];
  void toggleLikeT(String id) => _toggle('track', likedT, id);
  void toggleLikeR(String id) => _toggle('release', likedR, id);
  void toggleFollow(String id) => _toggle('artist', following, id);
  void _toggle(String kind, Set<String> set, String id) {
    final on = !set.contains(id);
    void put(bool on) => on ? set.add(id) : set.remove(id);
    put(on);
    notifyListeners();
    if (savable(id)) sync((a) => a.save(kind, [id], on), () => put(!on));
  }

  /// Songs and artists made on this phone are unknown to the server.
  static final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
  static bool savable(String id) => _uuid.hasMatch(id);

  static String newId() {
    final r = Random.secure();
    final b = List.generate(16, (_) => r.nextInt(256));
    b[6] = b[6] & 15 | 64;
    b[8] = b[8] & 63 | 128;
    final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
  bool owns(Track t, Release r) => ownedT.contains(t.id) || ownedR.contains(r.id);
  void addRecent(Release r) {
    if (r.local || !releases.contains(r)) return;
    recent..remove(r.id)..insert(0, r.id);
    if (recent.length > 8) recent.removeLast();
  }

  /// Returns number of files added; callers pass real paths from file_picker.
  Future<int> addLocalFiles(List<({String path, String name, int sec})> files) async {
    for (final f in files) {
      local.add(Track('lc${local.length}${DateTime.now().microsecondsSinceEpoch}', f.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' '), f.sec, 0, path: f.path));
    }
    notifyListeners();
    return files.length;
  }
  void removeLocal(String id) { local.removeWhere((t) => t.id == id); notifyListeners(); }
  Playlist newPlaylist(String name, [String? firstTrack]) {
    final p = Playlist(newId(), name, firstTrack == null ? null : [firstTrack]);
    playlists.add(p);
    notifyListeners();
    _savePlaylist(p, () => playlists.remove(p));
    return p;
  }
  void addToPlaylist(Playlist p, String trackId) {
    if (p.ids.contains(trackId)) return;
    p.ids.add(trackId);
    notifyListeners();
    _savePlaylist(p, () => p.ids.remove(trackId));
  }
  void removeFromPlaylist(Playlist p, String trackId) {
    final at = p.ids.indexOf(trackId);
    if (at < 0) return;
    p.ids.removeAt(at);
    notifyListeners();
    _savePlaylist(p, () => p.ids.insert(min(at, p.ids.length), trackId));
  }
  void deletePlaylist(Playlist p) {
    final at = playlists.indexOf(p);
    if (at < 0) return;
    playlists.removeAt(at);
    notifyListeners();
    sync((a) => a.deletePlaylist(p.id), () => playlists.insert(min(at, playlists.length), p));
  }
  void _savePlaylist(Playlist p, void Function() undo) {
    final name = p.name, tracks = p.ids.where(savable).toList();
    sync((a) => a.savePlaylist(p.id, name, tracks), undo);
  }
}
