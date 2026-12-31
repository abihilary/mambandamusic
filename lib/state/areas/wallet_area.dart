import 'dart:async';
import 'dart:math';

import '../../data/models.dart';
import 'settings_area.dart';

/// Artist balance, ledger and payout methods.
mixin WalletArea on SettingsArea {
  int avail = 73700, pending = 14500;
  final Map<String, int> earn = {'streams': 39400, 'sales': 62500, 'tickets': 73800, 'tips': 12700};
  int get totalEarn => earn.values.fold(0, (a, b) => a + b);
  late final List<LedgerEntry> ledger = [
    LedgerEntry('l1', 'Ticket sales, Album launch', 17000, 'tickets', DateTime.now().subtract(const Duration(hours: 2))),
    LedgerEntry('l2', 'Album sale, Midnight In Douala (x3)', 3960, 'sales', DateTime.now().subtract(const Duration(hours: 26))),
    LedgerEntry('l3', 'Payout to MTN MoMo 8834', -60000, 'payout', DateTime.now().subtract(const Duration(days: 3))),
    LedgerEntry('l4', 'Fan tips (12 tips)', 4600, 'tips', DateTime.now().subtract(const Duration(days: 4))),
    LedgerEntry('l5', 'Stream royalties, week 47', 9750, 'streams', DateTime.now().subtract(const Duration(days: 6))),
    LedgerEntry('l6', 'Distribution fee, all stores plan', -10000, 'fee', DateTime.now().subtract(const Duration(days: 8))),
  ];
  final List<PayoutMethod> methods = [
    PayoutMethod('m1', 'MTN MoMo', '670 *** 834', 'Jules Mbarga', def: true),
    PayoutMethod('m2', 'Orange Money', '690 *** 123', 'Jules Mbarga'),
    PayoutMethod('m3', 'Bank', 'Afriland First Bank ... 4590', 'Jules Mbarga'),
  ];
  String kyc = 'Verified';

  void ledgerAdd(String desc, int amt, String kind, {bool pending = false}) {
    ledger.insert(0, LedgerEntry('l${DateTime.now().microsecondsSinceEpoch}', desc, amt, kind, DateTime.now()));
    if (amt > 0 && pending) {
      this.pending += amt;
      final earner = person;
      Timer(const Duration(seconds: 15), () { if (earner != person) return; this.pending = max(0, this.pending - amt); avail += amt; notifyListeners(); }); // 24 h in production
    } else {
      avail += amt;
    }
    notifyListeners();
  }

  int withdrawFee(int amt, PayoutMethod m) => m.type == 'Bank' ? 250 : max(50, (amt * .015).round());
  String? withdraw(int amt, PayoutMethod m) {
    if (amt < prices.minWithdrawal) return 'The minimum withdrawal is ${money(prices.minWithdrawal)}.';
    if (amt > avail) return 'You only have ${money(avail)} available. Money still clearing cannot be withdrawn yet.';
    if (amt > prices.monthlyWithdrawal) return 'The monthly limit is ${money(prices.monthlyWithdrawal)}.';
    ledgerAdd('Payout to ${m.type} ${m.num.substring(max(0, m.num.length - 4))} (fee ${money(withdrawFee(amt, m))})', -amt, 'payout');
    return null;
  }
  void addMethod(PayoutMethod m) { methods.add(m); notifyListeners(); }
  void setDefaultMethod(PayoutMethod m) { for (final x in methods) { x.def = x == m; } notifyListeners(); }
  void removeMethod(PayoutMethod m) { final was = m.def; methods.remove(m); if (was && methods.isNotEmpty) methods.first.def = true; notifyListeners(); }
}
