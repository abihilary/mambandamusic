import 'dart:io';

import '../../data/models.dart';
import '../../data/repositories/studio_repository.dart';
import 'catalogue_area.dart';
import 'library_area.dart' show LibraryArea;

/// A song on its way into a draft.
class SongUpload extends FileUpload {
  SongUpload({required this.release, required this.track, required super.file}) : super(bucket: 'music-audio', path: track.file!, patient: true);
  final Release release;
  final Track track;

  /// Why it stopped. Null while it waits or moves.
  Object? error;
}

/// An artist's own releases on the server.
mixin StudioArea on CatalogueArea {
  /// Null in the demo, where releases stay on the phone.
  StudioRepository? get studio;
  bool get canRelease;
  Future<void> reloadAccount();

  List<Release> own = [];
  int ownListeners = 0;
  final List<SongUpload> uploads = [];

  /// Whether [own] is known, still loading, or could not be loaded.
  bool ownLoaded = false;
  bool ownFailed = false;

  @override
  List<Release> get mine => studio == null ? super.mine : own;

  Future<void> loadOwn() async {
    final s = studio;
    if (s == null || !canRelease) return;
    final who = person;
    try {
      final a = await s.load();
      if (who != person || disposed) return;
      own = a.releases;
      me.listeners = ownListeners = a.listeners;
      ownLoaded = true;
      ownFailed = false;
    } catch (_) {
      if (who != person || disposed) return;
      ownFailed = true;
    }
    notifyListeners();
  }

  Release newRelease() => Release(id: LibraryArea.newId(), artistId: meId, title: '', type: RType.single, genre: me.genre, year: DateTime.now().year, tracks: [], status: 'Draft', note: '');

  Future<void> saveRelease(Release r) async {
    await studio!.saveRelease(r);
    await loadOwn();
  }

  String _name(String folder, File f) => '$folder/${LibraryArea.newId()}.${_ending(f.path)}';
  static String _ending(String path) {
    final e = path.split('.').last.toLowerCase();
    return e == 'jpeg' ? 'jpg' : e;
  }

  /// Uploads a picture and answers where it is.
  Future<String> sendImage(String folder, File f) async {
    final u = FileUpload(bucket: 'music-covers', path: _name(folder, f), file: f);
    await studio!.upload(u, () {});
    return u.path;
  }

  Future<void> saveCover(Release r, File f) async {
    final old = r.coverFile;
    r.coverFile = await sendImage(r.id, f);
    try {
      await studio!.saveRelease(r);
    } catch (_) {
      r.coverFile = old;
      rethrow;
    }
    await loadOwn();
  }

  Future<void> savePhoto(File f) async {
    await studio!.savePhoto(await sendImage(meId, f));
    await reloadAccount();
  }

  Future<void> deleteOwn(Release r, [Track? song]) async {
    if (song == null) {
      for (final u in uploads.where((u) => u.release.id == r.id).toList()) {
        cancelUpload(u);
      }
    }
    await studio!.delete(r.id, song);
    await loadOwn();
  }

  Future<void> renameSong(Release r, Track t, String title) async {
    await studio!.saveSong(r.id, Track(t.id, title, t.dur, t.plays, file: t.file));
    await loadOwn();
  }

  Future<void> submitRelease(Release r, {bool on = true}) async {
    await studio!.submit(r.id, on);
    await loadOwn();
  }

  // ------------------------------------------------------------ songs on their way

  List<SongUpload> uploadsFor(String releaseId) => uploads.where((u) => u.release.id == releaseId).toList();

  void addSong(Release r, {required File file, required String title, required int seconds}) {
    uploads.add(SongUpload(release: r, file: file, track: Track(LibraryArea.newId(), title, seconds, 0, streamed: true, file: _name(r.id, file))));
    notifyListeners();
    _sendSongs();
  }

  void retryUpload(SongUpload u) {
    u.error = null;
    notifyListeners();
    _sendSongs();
  }

  void cancelUpload(SongUpload u) {
    u.cancelled = true;
    uploads.remove(u);
    notifyListeners();
  }

  bool _sending = false;

  /// One at a time, so a slow connection finishes something.
  Future<void> _sendSongs() async {
    if (_sending) return;
    _sending = true;
    while (!disposed) {
      final u = uploads.where((u) => u.error == null).firstOrNull;
      if (u == null) break;
      var shown = 0.0, waiting = false;
      try {
        await studio!.upload(u, () {
          if (disposed || (u.progress - shown).abs() < .01 && u.progress < 1 && u.waiting == waiting) return;
          shown = u.progress;
          waiting = u.waiting;
          notifyListeners();
        });
        if (u.cancelled) continue;
        await studio!.saveSong(u.release.id, u.track);
        uploads.remove(u);
        await loadOwn();
      } on UploadCancelled {
        continue;
      } catch (e) {
        u.error = e;
      }
      if (!disposed) notifyListeners();
    }
    _sending = false;
  }

  void clearStudio() {
    for (final u in uploads) {
      u.cancelled = true;
    }
    uploads.clear();
    own = [];
    ownListeners = 0;
    ownLoaded = ownFailed = false;
  }
}
