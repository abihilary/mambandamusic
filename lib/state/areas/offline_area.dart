import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../data/models.dart';
import '../../data/phone_files.dart';
import 'library_area.dart';
import 'settings_area.dart';

/// Songs kept on this phone, to play with no connection. People may keep what
/// they own, and anything while they have Premium.
mixin OfflineArea on SettingsArea, LibraryArea {
  PhoneFiles get files;
  Future<Uri> songUrl(Track t);

  final Map<String, String> _kept = {}; // song to file

  /// Songs on their way here, and how much has arrived.
  final Map<String, double> keeping = {};

  bool mayKeep(Track t, Release r) => !demo && !kIsWeb && t.streamed && (prem || owns(t, r));
  bool isKept(Track t) => _kept.containsKey(t.id);
  String? keptFile(Track t, Release r) => mayKeep(t, r) ? _kept[t.id] : null;
  List<(Track, Release)> get keptSongs => [
        for (final r in releases)
          for (final t in r.tracks)
            if (keptFile(t, r) != null) (t, r),
      ];

  Future<void> findKept() async {
    final d = await files.folder('songs');
    if (d == null) return;
    await for (final f in d.list()) {
      final name = f.uri.pathSegments.last, dot = name.indexOf('.');
      if (dot > 0 && !name.endsWith('.part')) _kept[name.substring(0, dot)] = f.path;
    }
    notifyListeners();
  }

  /// Called once the server said what this person owns. Songs kept with Premium
  /// go when it ends.
  Future<void> dropKept() async {
    for (final id in _kept.keys.toList()) {
      final x = trackById(id);
      if (x == null ? !prem && !ownedT.contains(id) : !mayKeep(x.$1, x.$2)) await _delete(id);
    }
  }

  Future<void> _delete(String id) async {
    final path = _kept.remove(id);
    try {
      if (path != null) await File(path).delete();
    } catch (_) {
      // It is gone already.
    }
  }

  Future<void> forgetKept() async {
    keeping.clear();
    _kept.clear();
    try {
      await (await files.folder('songs'))?.delete(recursive: true);
    } catch (_) {
      // Nothing was there.
    }
  }

  Future<void> removeKept(Iterable<Track> songs) async {
    for (final t in songs) {
      keeping.remove(t.id);
      await _delete(t.id);
    }
    notifyListeners();
  }

  bool _fetching = false;

  /// One song at a time, so a slow connection finishes something.
  Future<void> keep(Iterable<Track> songs) async {
    for (final t in songs) {
      if (!isKept(t)) keeping.putIfAbsent(t.id, () => 0);
    }
    notifyListeners();
    if (_fetching) return;
    _fetching = true;
    final who = person;
    while (keeping.isNotEmpty && who == person && !disposed) {
      final id = keeping.keys.first, t = trackById(id)?.$1;
      try {
        final url = await songUrl(t!), folder = (await files.folder('songs'))!;
        final to = File('${folder.path}/$id.${url.path.split('.').last}');
        await PhoneFiles.fetch(url, to, (part) {
          if (!keeping.containsKey(id) || part - keeping[id]! < .02) return;
          keeping[id] = part;
          notifyListeners();
        });
        if (who == person && keeping.containsKey(id)) {
          _kept[id] = to.path;
        } else {
          await to.delete(); // no longer wanted
        }
      } catch (_) {
        if (who != person || disposed) break;
        keeping.clear();
        say('${t?.title ?? 'The song'} was not kept. Check your connection and the space on your phone, then try again.');
      }
      keeping.remove(id);
      notifyListeners();
    }
    _fetching = false;
  }
}
