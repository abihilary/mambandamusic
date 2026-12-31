import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/sheets.dart';

class EventPage extends ConsumerStatefulWidget {
  const EventPage(this.id, {super.key});
  final String id;
  @override
  ConsumerState<EventPage> createState() => _EventPageState();
}

class _EventPageState extends ConsumerState<EventPage> {
  final Map<String, int> qty = {};
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final e = s.ev(widget.id);
    if (e == null) {
      return Scaffold(
      extendBody: true,
      appBar: AppBar(),
      body: const Empty(Icons.event_busy, 'Not found', 'This show is no longer listed.'),
      bottomNavigationBar: AppBottomArea(selectedIndex: AppBottomArea.lastSelectedIndex, onDestinationSelected: (i) => context.go(appTabRoutes[i])),
    );
    }
    final a = s.artist(e.artistId);
    final picked = qty.entries.fold(0, (x, q) => x + q.value);
    final sub = qty.entries.fold(0, (x, q) => x + q.value * e.tiers.firstWhere((t) => t.id == q.key).price);
    return Scaffold(
      extendBody: true,
      appBar: AppBar(actions: const [CartFab()]),
      body: ListView(padding: const EdgeInsets.only(bottom: 112), children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: AspectRatio(aspectRatio: 16 / 9, child: CoverArt('ev${e.id}', radius: 20, path: e.cover))),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${fmtDate(e.date)} - ${fmtTime(e.date)}', style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(e.title, style: display(24)),
            const SizedBox(height: 8),
            GestureDetector(onTap: a.id.isEmpty ? null : () => context.push('/artist/${a.id}'), child: Text('By ${a.name}', style: const TextStyle(color: C.mute, fontWeight: FontWeight.w800))),
            const SizedBox(height: 4),
            Text(e.online ? 'Online show' : '${e.venue}, ${e.city}', style: const TextStyle(color: C.mute)),
            if (e.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(e.desc, style: const TextStyle(color: C.mute, height: 1.4))),
            const SizedBox(height: 18),
            Text('Tickets', style: display(16)),
            const SizedBox(height: 8),
            for (final t in e.tiers)
              Panel(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.name, style: const TextStyle(fontWeight: FontWeight.w900)),
                    Text(t.sold >= t.cap ? 'Sold out' : '${t.cap - t.sold} left', style: TextStyle(color: t.sold >= t.cap ? C.bad : C.mute, fontSize: 12)),
                    Text(s.money(t.price), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900)),
                  ])),
                  if (t.sold < t.cap) Row(children: [
                    IconButton.outlined(onPressed: (qty[t.id] ?? 0) > 0 ? () => setState(() => qty[t.id] = qty[t.id]! - 1) : null, icon: const Icon(Icons.remove)),
                    SizedBox(width: 30, child: Text('${qty[t.id] ?? 0}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                    IconButton.outlined(onPressed: (qty[t.id] ?? 0) < 6 && (qty[t.id] ?? 0) < t.cap - t.sold ? () => setState(() => qty[t.id] = (qty[t.id] ?? 0) + 1) : null, icon: const Icon(Icons.add)),
                  ]),
                ]),
              ),
            if (picked > 0) ...[
              Row2('Tickets ($picked)', s.money(sub)),
              Row2('Booking fee (${pct(s.prices.bookingFeePct)})', s.money(s.prices.bookingFee(sub))),
              const SizedBox(height: 8),
              FilledButton(onPressed: () { s.addTickets(e.id, qty); setState(qty.clear); showCart(context); }, child: Text('Add to cart, ${s.money(sub + s.prices.bookingFee(sub))}')),
            ],
          ]),
        ),
      ]),
      bottomNavigationBar: AppBottomArea(selectedIndex: AppBottomArea.lastSelectedIndex, onDestinationSelected: (i) => context.go(appTabRoutes[i])),
    );
  }
}
