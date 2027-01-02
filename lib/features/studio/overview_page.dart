import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import 'studio_page.dart';

class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final me = s.me;
    final streams = s.mine.fold(0, (a, r) => a + r.streams);
    void go(String t) => ref.read(studioTabProvider.notifier).state = t;
    final steps = [
      ('Release your first song', s.mine.any((r) => r.status != 'Draft'), 'releases'),
      ('Reach more stores with Distribute', s.mine.any((r) => r.plan != 'mambanda'), 'distribute'),
      ('Add a payout method', s.methods.isNotEmpty, 'wallet'),
      ('Get your song rights ready', false, 'rights'),
      ('Run a Boost campaign', s.campaigns.isNotEmpty, 'boost'),
      ('Sell tickets to a show', s.myEvents.isNotEmpty, 'events'),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      if (s.profile?.state == 'pending') ...[
        Text('We are checking your artist profile', style: display(18)),
        const SizedBox(height: 6),
        Text('Listeners will see ${me.name} once it is approved.', style: const TextStyle(color: C.mute)),
        const SizedBox(height: 18),
      ],
      GridView(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, mainAxisExtent: 46 + MediaQuery.textScalerOf(context).scale(86)),
        children: [
          Kpi('Available to withdraw', s.money(s.avail), sub: '${s.money(s.pending)} clearing', accent: true),
          Kpi('Total earned', s.money(s.totalEarn), sub: 'Streams, sales, tickets, tips'),
          Kpi('Streams', compact(streams), sub: 'Across ${s.mine.length} ${s.mine.length == 1 ? 'release' : 'releases'}'),
          Kpi('Followers', compact(me.followers), sub: '${compact(me.listeners)} monthly ${me.listeners == 1 ? 'listener' : 'listeners'}'),
        ],
      ),
      const SizedBox(height: 18),
      Text('Get set up', style: display(16)),
      const SizedBox(height: 8),
      for (final x in steps)
        Panel(
          margin: const EdgeInsets.only(bottom: 8), pad: 12, onTap: () => go(x.$3),
          child: Row(children: [
            Icon(x.$2 ? Icons.check_circle : Icons.radio_button_unchecked, color: x.$2 ? C.lime : C.dim),
            const SizedBox(width: 12),
            Expanded(child: Text(x.$1, style: TextStyle(fontWeight: FontWeight.w800, decoration: x.$2 ? TextDecoration.lineThrough : null, color: x.$2 ? C.mute : C.text))),
            const Icon(Icons.chevron_right, color: C.mute),
          ]),
        ),
      const SizedBox(height: 16),
      Text('Latest activity', style: display(16)),
      const SizedBox(height: 8),
      for (final l in s.ledger.take(5))
        ListTile(
          contentPadding: EdgeInsets.zero, dense: true,
          title: Text(l.desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(ago(l.t), style: const TextStyle(color: C.dim)),
          trailing: Text('${l.amt >= 0 ? '+' : ''}${s.money(l.amt)}', style: TextStyle(fontWeight: FontWeight.w900, color: l.amt >= 0 ? C.lime : C.text)),
        ),
    ]);
  }
}
