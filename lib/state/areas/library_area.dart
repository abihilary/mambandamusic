import 'dart:math';

import '../../data/models.dart';
import 'catalogue_area.dart';

/// What the listener liked, bought, booked and saved.
mixin LibraryArea on CatalogueArea {
  final Set<String> likedT = {'r5t2', 'r1t3'}, likedR = {}, following = {'ar2'}, ownedT = {}, ownedR = {};
  final List<String> recent = [];
  final List<TicketItem> tickets = [];
  final List<Playlist> playlists = [];
  void toggleLikeT(String id) { likedT.contains(id) ? likedT.remove(id) : likedT.add(id); notifyListeners(); }
  void toggleLikeR(String id) { likedR.contains(id) ? likedR.remove(id) : likedR.add(id); notifyListeners(); }
  void toggleFollow(String id) { following.contains(id) ? following.remove(id) : following.add(id); notifyListeners(); }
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
    final p = Playlist('pl${playlists.length}${Random().nextInt(9999)}', name, firstTrack == null ? null : [firstTrack]);
    playlists.add(p);
    notifyListeners();
    return p;
  }
  void addToPlaylist(Playlist p, String trackId) { if (!p.ids.contains(trackId)) p.ids.add(trackId); notifyListeners(); }
  void removeFromPlaylist(Playlist p, String trackId) { p.ids.remove(trackId); notifyListeners(); }
  void deletePlaylist(Playlist p) { playlists.remove(p); notifyListeners(); }
}
