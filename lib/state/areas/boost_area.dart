import 'dart:math';

import '../../data/models.dart';
import '../../data/seed.dart';
import 'settings_area.dart';
import 'wallet_area.dart';

/// Paid campaigns.
mixin BoostArea on SettingsArea, WalletArea {
  final List<Campaign> campaigns = [
    Campaign(id: 'c1', name: 'Midnight In Douala launch', goal: 'Streams', target: 'r1', place: ['home', 'tiktok', 'audio'], budget: 24000, days: 14, spent: 9700, impr: 18420, clicks: 412, conv: 38, link: 'mamb.link/me/midnight-launch'),
    Campaign(id: 'c2', name: 'Album launch tickets', goal: 'Tickets', target: 'e1', place: ['meta'], budget: 16000, days: 10, spent: 16000, impr: 22100, clicks: 690, conv: 71, status: 'Ended', link: 'mamb.link/me/album-tickets'),
  ];
  ({int impr, int clicks, int res, int flat}) estimate(List<String> place, int budget, String goal) {
    final ps = kPlacements.where((p) => place.contains(p.key)).toList();
    final flat = ps.fold(0, (a, p) => a + p.flat);
    final cp = ps.where((p) => p.cpm > 0).toList();
    final rem = max(0, budget - flat);
    var impr = 0.0;
    for (final p in cp) { impr += rem / cp.length / p.cpm * 1000; }
    if (ps.any((p) => p.flat > 0)) impr += 4000;
    final rate = {'Streams': .35, 'Sales': .05, 'Tickets': .08, 'Followers': .2}[goal] ?? .1;
    final clicks = impr * .018;
    return (impr: impr.round(), clicks: clicks.round(), res: (clicks * rate).round(), flat: flat);
  }
  String? createCampaign(Campaign c, {required bool fromWallet}) {
    if (fromWallet && c.budget > avail) return 'Your wallet has ${money(avail)}. Lower the budget or pay with MoMo.';
    if (fromWallet) ledgerAdd('Campaign budget, ${c.name}', -c.budget, 'ads');
    campaigns.insert(0, c);
    notifyListeners();
    return null;
  }
  void toggleCampaign(Campaign c) { c.status = c.status == 'Running' ? 'Paused' : 'Running'; notifyListeners(); }
  int endCampaign(Campaign c) {
    final back = max(0, c.budget - c.spent);
    c.status = 'Ended';
    if (back > 0) ledgerAdd('Unspent budget returned, ${c.name}', back, 'ads');
    notifyListeners();
    return back;
  }
  void campaignTick() {
    var ch = false;
    final r = Random();
    for (final c in campaigns) {
      if (c.status != 'Running') continue;
      ch = true;
      final x = r.nextDouble();
      c.impr += 15 + (x * 40).round();
      if (x < .5) c.clicks += x < .15 ? 2 : 1;
      if (x < .12) c.conv++;
      c.spent = min(c.budget, c.spent + (c.budget / 260).round());
      if (c.spent >= c.budget) c.status = 'Ended';
    }
    if (ch) notifyListeners();
  }
  void adImpression() {
    for (final c in campaigns) {
      if (c.status == 'Running' && c.place.contains('audio')) { c.impr++; c.spent += 2; break; }
    }
  }
}
