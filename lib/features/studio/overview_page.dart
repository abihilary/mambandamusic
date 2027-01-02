import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import 'studio_page.dart';
import 'wallet_page.dart' show LedgerRow;

class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider), w = s.wallet;
    final me = s.me;
    final streams = s.mine.fold(0, (a, r) => a + r.streams);
    void go(String t) => ref.read(studioTabProvider.notifier).state = t;
    final steps = [
      ('Release your first song', s.mine.any((r) => r.status != 'Draft'), 'releases'),
      ('Add the number that gets paid', w?.payee != null, 'wallet'),
      ('Put on a show', s.shows.isNotEmpty, 'shows'),
      if (s.demo) ...[
        ('Reach more stores with Distribute', s.mine.any((r) => r.plan != 'mambanda'), 'distribute'),
        ('Get your song rights ready', false, 'rights'),
        ('Run a Boost campaign', s.campaigns.isNotEmpty, 'boost'),
      ],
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
          Kpi('Available to withdraw', w == null ? '–' : s.money(w.available), sub: w == null ? null : '${s.money(w.pending)} on its way', accent: true),
          Kpi('Earned so far', w == null ? '–' : s.money(w.total), sub: 'Before withdrawals'),
          Kpi('Plays', compact(streams), sub: 'Across ${many(s.mine.length, 'release')}'),
          Kpi('Followers', compact(me.followers), sub: '${compact(me.listeners)} monthly ${me.listeners == 1 ? 'listener' : 'listeners'}'),
        ],
      ),
      const SizedBox(height: 18),
      if (steps.any((x) => !x.$2)) ...[
        Text('Get set up', style: display(16)),
        const SizedBox(height: 8),
        for (final x in steps)
          Panel(
            margin: const EdgeInsets.only(bottom: 8), pad: 12, onTap: () => go(x.$3),
            child: Row(children: [
              Icon(x.$2 ? Icons.check_circle : Icons.radio_button_unchecked, color: x.$2 ? C.lime : C.dim, semanticLabel: x.$2 ? 'Done' : 'To do'),
              const SizedBox(width: 12),
              Expanded(child: Text(x.$1, style: TextStyle(fontWeight: FontWeight.w800, decoration: x.$2 ? TextDecoration.lineThrough : null, color: x.$2 ? C.mute : C.text))),
              const Icon(Icons.chevron_right, color: C.mute),
            ]),
          ),
        const SizedBox(height: 16),
      ],
      if (w != null && w.history.isNotEmpty) ...[
        Text('Latest money', style: display(16)),
        const SizedBox(height: 8),
        for (final l in w.history.take(5)) LedgerRow(l),
      ],
    ]);
  }
}
