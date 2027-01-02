import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// What this phone keeps for when there is no connection. On the web, or when
/// the phone refuses, it keeps nothing and the app works without.
class PhoneFiles {
  PhoneFiles([this._root]);
  Directory? _root;
  Future<void> _writing = Future.value();

  Future<Directory?> folder(String name) async {
    if (kIsWeb) return null;
    try {
      _root ??= await getApplicationSupportDirectory();
      return await Directory('${_root!.path}/$name').create(recursive: true);
    } catch (_) {
      return null;
    }
  }

  Future<String?> read(String name) async {
    final d = await folder('copies');
    try {
      return d == null ? null : await File('${d.path}/$name').readAsString();
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> names(String start) async {
    final d = await folder('copies');
    try {
      return d == null ? [] : [await for (final f in d.list()) f.uri.pathSegments.last].where((n) => n.startsWith(start) && n.endsWith('.json')).toList();
    } catch (_) {
      return [];
    }
  }

  /// Written beside the old copy first, so being cut off never leaves half of it.
  Future<void> write(String name, String text) => _writing = _writing.then((_) async {
        final d = await folder('copies');
        if (d == null) return;
        try {
          await (await File('${d.path}/$name.new').writeAsString(text, flush: true)).rename('${d.path}/$name');
        } catch (_) {
          // The phone may be full. The last copy is still there.
        }
      });

  Future<void> delete(String name) => _writing = _writing.then((_) async {
        final d = await folder('copies');
        try {
          if (d != null) await File('${d.path}/$name').delete();
        } catch (_) {
          // It was not there.
        }
      });

  /// Saves what [url] gives as [to]. Called again after a lost connection, it
  /// continues where it stopped.
  static Future<void> fetch(Uri url, File to, void Function(double part) onProgress, {http.Client? client}) async {
    final c = client ?? http.Client(), part = File('${to.path}.part');
    try {
      var at = part.existsSync() ? part.lengthSync() : 0;
      final answer = await c.send(http.Request('GET', url)..headers.addAll({if (at > 0) 'Range': 'bytes=$at-'})).timeout(const Duration(seconds: 30));
      if (answer.statusCode == 200) {
        at = 0;
      } else if (answer.statusCode != 206) {
        if (answer.statusCode == 416) part.deleteSync(); // nothing like what is there now
        throw HttpException('${answer.statusCode}');
      }
      final size = at + (answer.contentLength ?? 0);
      final out = part.openWrite(mode: at > 0 ? FileMode.append : FileMode.write);
      try {
        await for (final bytes in answer.stream.timeout(const Duration(seconds: 30))) {
          out.add(bytes);
          at += bytes.length;
          if (size > 0) onProgress(at / size);
        }
      } finally {
        await out.close();
      }
      if (size > 0 && at != size) throw const HttpException('cut off');
      await part.rename(to.path);
    } finally {
      if (client == null) c.close();
    }
  }
}
