import '../../data/models.dart';
import 'catalogue_area.dart';
import 'settings_area.dart';
import 'wallet_area.dart';

/// What a counted stream earns the artist.
mixin RoyaltiesArea on SettingsArea, CatalogueArea, WalletArea {
  void onStream(Track t, Release r) {
    t.plays++;
    final rate = prem ? 3 : 1;
    if (r.artistId == meId) {
      earn['streams'] = earn['streams']! + rate;
      pending += rate;
      final day = DateTime.now();
      final i = ledger.indexWhere((l) => l.kind == 'streams' && l.desc.startsWith('Stream royalties today') && day.difference(l.t).inHours < 24);
      if (i >= 0) { ledger[i].amt += rate; } else { ledger.insert(0, LedgerEntry('ls${day.microsecondsSinceEpoch}', 'Stream royalties today', rate, 'streams', day)); }
    }
    notifyListeners();
  }
}
