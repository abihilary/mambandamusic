import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models.dart';
import '../../data/phone_files.dart';
import '../../data/repositories/catalogue_repository.dart' show OfflineException;
import '../../data/repositories/shop_repository.dart';
import '../../data/server.dart' show ServerException;
import 'library_area.dart' show LibraryArea;
import 'store_base.dart';

/// Letting people in to a show. With a connection the server has the last word,
/// so a ticket cannot get in through two doors. Without one, this phone decides
/// from its own list and tells the server later.
mixin DoorArea on StoreBase {
  ShopRepository get shop;
  PhoneFiles get files;

  Door? door;
  bool doorOnline = false;

  /// Set when this phone may no longer work the door, in words.
  String? doorProblem;
  DateTime doorRead = DateTime(0); // when the list last came from the server
  Timer? _doorTimer;
  Future<void> _doorWork = Future.value();

  static String _file(String event) => 'door-$event.json';

  Future<void> openDoor(String event, String code) async {
    final who = person, saved = await _saved(event, code);
    Door d;
    var online = true;
    try {
      d = await shop.door(event, code);
      doorRead = DateTime.now();
      if (saved != null) {
        d.queue.addAll(saved.queue);
        _markQueued(d);
      }
    } on OfflineException {
      if (saved == null) rethrow;
      d = saved;
      online = false;
    }
    if (who != person || disposed) return;
    door = d;
    doorOnline = online;
    doorProblem = null;
    _doorTimer?.cancel();
    _doorTimer = Timer.periodic(const Duration(seconds: 15), (_) => syncDoor());
    notifyListeners();
    unawaited(syncDoor());
  }

  /// Scans that were not sent yet still are, unless another door is opened.
  void leaveDoor() {
    if (door?.queue.isEmpty ?? true) closeDoor();
  }

  void closeDoor() {
    _doorTimer?.cancel();
    _doorTimer = null;
    door = null;
  }

  Future<Scan> letIn(String raw) async {
    final d = door!, hash = ticketHash(raw), now = DateTime.now(), t = d.tickets[hash];
    final scan = Scan(hash, t == null ? 'unknown' : t.used != null ? 'used' : 'ok', now, type: t?.type ?? '', before: t?.used);
    d.log.insert(0, scan);
    final entry = (hash: hash, at: now);
    // A ticket missing here may have been bought a minute ago, so ask.
    if (scan.result == 'ok' || t == null && doorOnline) {
      d.queue.add(entry);
      if (t != null) d.tickets[hash] = (type: t.type, used: now);
      unawaited(_keepDoor(d));
      if (doorOnline) await syncDoor().timeout(const Duration(seconds: 4), onTimeout: () {});
      if (t == null && d.queue.remove(entry)) unawaited(_keepDoor(d)); // turned away, so never send it
    }
    notifyListeners();
    return scan;
  }

  Future<void> syncDoor() => _doorWork = _doorWork.then((_) => _sync());

  Future<void> _sync() async {
    final d = door;
    if (d == null || disposed) return;
    try {
      while (d.queue.isNotEmpty) {
        final sent = d.queue.take(500).toList();
        final answers = await shop.sendScans(d, sent, await _phone());
        d.queue.removeWhere(sent.contains);
        for (final a in answers) {
          _answer(d, a);
        }
      }
      if (DateTime.now().difference(doorRead) > const Duration(minutes: 3)) {
        final fresh = await shop.door(d.event, d.code);
        doorRead = DateTime.now();
        d.tickets = fresh.tickets;
        _markQueued(d);
      }
      doorOnline = true;
      doorProblem = null;
    } catch (e) {
      doorOnline = false;
      if (e is ServerException && e.status == 422) doorProblem = e.message;
    }
    await _keepDoor(d);
    if (_doorPage == 0 && d.queue.isEmpty && identical(door, d)) closeDoor();
    notifyListeners();
  }

  /// The door page is open. Syncing stops after it closes and all is sent.
  int _doorPage = 0;
  void doorShown(bool on) {
    _doorPage += on ? 1 : -1;
    if (!on) leaveDoor();
  }

  void _answer(Door d, ({String hash, String result, DateTime? used}) a) {
    final scan = d.log.where((s) => s.hash == a.hash && s.result != 'used').firstOrNull;
    if (a.result == 'unknown') {
      d.tickets.remove(a.hash);
    } else {
      final type = d.tickets[a.hash]?.type;
      if (type == null) doorRead = DateTime(0); // new to this phone, so read the list again
      d.tickets[a.hash] = (type: type ?? '', used: a.used);
    }
    if (scan == null || scan.result == a.result) return;
    scan.result = a.result;
    if (a.result == 'used') scan.before = a.used;
  }

  static void _markQueued(Door d) {
    for (final q in d.queue) {
      final t = d.tickets[q.hash];
      if (t != null && t.used == null) d.tickets[q.hash] = (type: t.type, used: q.at);
    }
  }

  Future<String> _phone() async {
    final p = await SharedPreferences.getInstance(), had = p.getString('music.phone');
    if (had != null) return had;
    final id = LibraryArea.newId();
    await p.setString('music.phone', id);
    return id;
  }

  // ------------------------------------------------------------ on this phone

  Future<void> _keepDoor(Door d) => files.write(
      _file(d.event),
      jsonEncode({
        'event': d.event, 'code': d.code, 'title': d.title,
        'tickets': [for (final MapEntry(key: h, value: t) in d.tickets.entries) [h, t.type, t.used?.toIso8601String()]],
        'queue': [for (final q in d.queue) [q.hash, q.at.toIso8601String()]],
      }));

  Future<Door?> _saved(String event, [String? code]) async {
    final text = await files.read(_file(event));
    if (text == null) return null;
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      return Door(
        event: event, code: code ?? j['code'], title: j['title'],
        tickets: {for (final [String h, String type, String? used] in (j['tickets'] as List).cast<List<dynamic>>()) h: (type: type, used: used == null ? null : DateTime.parse(used))},
        queue: [for (final [String h, String at] in (j['queue'] as List).cast<List<dynamic>>()) (hash: h, at: DateTime.parse(at))],
      );
    } catch (_) {
      return null; // written by another version of the app
    }
  }

  /// Sends what was scanned before the app was closed with no connection.
  Future<void> sendLeftScans() async {
    for (final name in await files.names('door-')) {
      final d = await _saved(name.substring(5, name.length - 5));
      if (d == null || d.queue.isEmpty) continue;
      try {
        await shop.sendScans(d, d.queue, await _phone());
        d.queue.clear();
        await _keepDoor(d);
      } catch (_) {
        // Next time.
      }
    }
  }

  @override
  void dispose() {
    _doorTimer?.cancel();
    super.dispose();
  }
}
