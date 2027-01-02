import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import 'release_wizard.dart';

/// Mambanda Distribute: get music onto every store without understanding music distribution.
class DistributePage extends ConsumerWidget {
  const DistributePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final list = s.mine.where((r) => r.status != 'Draft').toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      Panel(
        color: C.lime, border: C.lime,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Mambanda Distribute', style: display(20, color: C.limeInk)),
          const SizedBox(height: 6),
          Text('Your music on Spotify, Apple Music, YouTube Music, Boomplay, Audiomack, Deezer and TikTok. We handle the codes, the forms and the store checks. You keep 100% of royalties.', style: TextStyle(color: C.limeInk.withAlpha(220), height: 1.4)),
        ]),
      ),
      const SizedBox(height: 16),
      Text('How it works', style: display(16)),
      const SizedBox(height: 8),
      for (final x in const [('1', 'Upload once', 'Songs, cover and who gets paid.'), ('2', 'We check and send', 'We create ISRC and UPC codes and submit to each store.'), ('3', 'Get paid in FCFA', 'Store royalties land in your wallet, then MoMo or Orange Money.')])
        ListTile(contentPadding: EdgeInsets.zero, leading: CircleAvatar(backgroundColor: C.s3, child: Text(x.$1, style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900))), title: Text(x.$2, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(x.$3)),
      const SizedBox(height: 8),
      Text('Plans', style: display(16)),
      const SizedBox(height: 8),
      _plan(s, 'Mambanda only', 0, 'Live on Mambanda right away.'),
      _plan(s, 'All stores', 10000, 'Seven stores. Per release, per year.'),
      _plan(s, 'Managed launch', 50000, 'Store pitching, release plan and a first Boost campaign.'),
      const SizedBox(height: 14),
      Text('Your releases', style: display(16)),
      const SizedBox(height: 8),
      if (list.isEmpty) Empty(Icons.public, 'Nothing to distribute yet', 'Create a release and choose All stores.', action: 'New release', onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReleaseWizard()))),
      for (final r in list) _release(context, s, r),
    ]);
  }

  Widget _plan(AppStore s, String n, int p, String d) => Panel(
        margin: const EdgeInsets.only(bottom: 8), pad: 14,
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: const TextStyle(fontWeight: FontWeight.w900)), Text(d, style: const TextStyle(color: C.mute, fontSize: 13))])),
          Text(p == 0 ? 'Free' : s.money(p), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900)),
        ]),
      );

  Widget _release(BuildContext context, AppStore s, Release r) {
    final live = r.stores.values.where((v) => v == 'Live').length;
    return Panel(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CoverArt(r.id, size: 48, radius: 8, path: r.coverPath), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.title, style: const TextStyle(fontWeight: FontWeight.w900)), Text(r.plan == 'mambanda' ? 'Mambanda only' : '$live of ${kStores.length} stores live', style: const TextStyle(color: C.mute, fontSize: 12))])),
          StatusText(r.status),
        ]),
        if (r.plan == 'mambanda') ...[
          const SizedBox(height: 10),
          const Text('Only fans on Mambanda can hear this. Reach everyone with All stores.', style: TextStyle(color: C.mute, fontSize: 13)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _up(context, s, r, 'all'), child: Text('All stores, ${s.money(10000)}'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () => _up(context, s, r, 'managed'), child: const Text('Managed'))),
          ]),
        ] else ...[
          const SizedBox(height: 10),
          Meter(live / kStores.length),
          const SizedBox(height: 8),
          for (final st in kStores) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Expanded(child: Text(st)), StatusText(r.stores[st] ?? 'Submitted')])),
          const SizedBox(height: 6),
          Text('UPC ${r.upc}  -  ISRC on every song', style: const TextStyle(color: C.dim, fontSize: 12)),
        ],
      ]),
    );
  }

  Future<void> _up(BuildContext context, AppStore s, Release r, String plan) async {
    final fee = s.prices.distribution[plan]!;
    if (!await confirm(context, plan == 'all' ? 'Send to all stores' : 'Managed launch', 'This costs ${s.money(fee)}, taken from your wallet.', ok: 'Pay ${s.money(fee)}')) return;
    final e = s.upgradeDistribution(r, plan);
    if (context.mounted) toast(context, e ?? 'Sent to stores. Watch the status here.', bad: e != null);
  }
}
