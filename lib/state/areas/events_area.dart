import '../../core/fmt.dart';
import '../../data/models.dart';
import 'library_area.dart';
import 'settings_area.dart';
import 'wallet_area.dart';

/// Organiser tools: shows, early payouts and the door.
mixin EventsArea on SettingsArea, LibraryArea, WalletArea {
  void createEvent(EventItem e) { events.insert(0, e); notifyListeners(); }
  int advanceAvailable(EventItem e) => (e.gross * .97 * .5).round() - e.advance;
  void takeAdvance(EventItem e) {
    final amt = advanceAvailable(e), fee = (amt * .03).round();
    e.advance += amt;
    ledgerAdd('Early payout, ${e.title} (fee ${money(fee)})', amt - fee, 'tickets');
  }
  final Map<String, DoorState> doors = {};
  DoorState door(String evId) => doors.putIfAbsent(evId, () => DoorState());
  List<String> doorPool(EventItem e) => List.generate(5, (i) => 'MMB-D${i + 1}-${hashStr('${e.id}${i + 1}') % 9000 + 1000}');
  String scan(EventItem e, String raw) {
    final code = raw.trim().toUpperCase();
    final d = door(e.id);
    String res;
    final mineT = tickets.where((t) => t.evId == e.id && t.code == code && t.status == 'valid').isNotEmpty;
    if (d.used.contains(code)) {
      res = 'Already used';
    } else if (doorPool(e).contains(code) || mineT) {
      res = 'Valid';
      d.used.add(code);
      if (d.offline) d.queue.add(code);
    } else {
      res = 'Not a ticket for this event';
    }
    d.log.insert(0, (code: code, res: res, t: DateTime.now(), queued: res == 'Valid' && d.offline));
    notifyListeners();
    return res;
  }
  void syncDoor(EventItem e) { final d = door(e.id); d.queue.clear(); notifyListeners(); }
  void setDoorOffline(EventItem e, bool v) { door(e.id).offline = v; notifyListeners(); }
}
