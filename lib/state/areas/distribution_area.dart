import 'dart:async';

import '../../data/models.dart';
import '../../data/seed.dart';
import 'catalogue_area.dart';
import 'settings_area.dart';
import 'wallet_area.dart';

/// Yearly fee in FCFA for each distribution plan.
const kDistFees = {'mambanda': 0, 'all': 10000, 'managed': 50000};

/// Publishing releases and sending them to stores.
mixin DistributionArea on SettingsArea, CatalogueArea, WalletArea {
  Release publish(Release r, {required bool wasDraft}) {
    final fee = kDistFees[r.plan] ?? 0;
    if (fee > 0) ledgerAdd('Distribution fee, ${r.plan == 'managed' ? 'Managed launch' : 'All stores'}, ${r.title}', -fee, 'fee');
    final future = r.date.difference(DateTime.now()).inHours > 24;
    r.status = r.plan == 'mambanda' ? (future ? 'Scheduled' : 'Live') : 'In review';
    if (r.plan != 'mambanda') { for (final s in kStores) { r.stores[s] = 'Submitted'; } advanceStores(r); }
    final i = releases.indexWhere((x) => x.id == r.id);
    if (i >= 0) { releases[i] = r; } else { releases.insert(0, r); }
    notifyListeners();
    return r;
  }
  void saveDraft(Release r) {
    r.status = 'Draft';
    final i = releases.indexWhere((x) => x.id == r.id);
    if (i >= 0) { releases[i] = r; } else { releases.insert(0, r); }
    notifyListeners();
  }
  void deleteRelease(Release r) { releases.remove(r); notifyListeners(); }
  String? upgradeDistribution(Release r, String plan) {
    final fee = kDistFees[plan]!;
    if (fee > avail) return 'Your wallet has ${money(avail)}. You need ${money(fee)}.';
    ledgerAdd('Distribution fee, ${plan == 'managed' ? 'Managed launch' : 'All stores'}, ${r.title}', -fee, 'fee');
    r.plan = plan;
    for (final s in kStores) { r.stores[s] = 'Submitted'; }
    advanceStores(r);
    notifyListeners();
    return null;
  }

  void advanceStores(Release r) {
    var k = 0;
    for (final s in kStores) {
      final cur = r.stores[s];
      k++;
      if (cur == 'Live') continue;
      var t1 = 0;
      if (cur == 'Submitted') {
        t1 = 2500 + k * 700;
        Timer(Duration(milliseconds: t1), () { if (r.stores[s] == 'Submitted') { r.stores[s] = 'In review'; notifyListeners(); } });
      }
      Timer(Duration(milliseconds: t1 + 4500 + k * 1100), () {
        r.stores[s] = 'Live';
        if (r.stores.values.every((v) => v == 'Live') && r.status != 'Draft') r.status = 'Live';
        notifyListeners();
      });
    }
  }
}
