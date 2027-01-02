import 'dart:math';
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
  /// Starts from what is in the cart already.
  final Map<String, int> _qty = {};

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider), e = s.ev(widget.id);
    if (e == null) {
      return Scaffold(
        extendBody: true,
        appBar: AppBar(),
        body: const Empty(Icons.event_busy, 'Not found', 'This show is no longer listed.'),
        bottomNavigationBar: const AppBottomArea(),
      );
    }
    final a = s.artist(e.artistId), sells = s.sellsShow(e) && !e.over;
    int qty(Tier t) => min(_qty[t.id] ?? s.ticketsInCart(e.id, t.id), t.left);
    final picked = e.tiers.fold(0, (x, t) => x + qty(t)), sub = e.tiers.fold(0, (x, t) => x + qty(t) * t.price), fee = s.prices.bookingFee(sub);
    return Scaffold(
      extendBody: true,
      appBar: AppBar(actions: [const CartFab(), ReportMenu('show', e.id, e.title)]),
      body: ListView(padding: const EdgeInsets.only(bottom: 112), children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: AspectRatio(aspectRatio: 16 / 9, child: CoverArt('ev${e.id}', radius: 20, path: e.cover))),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${fmtDate(e.date)}, ${fmtTime(e.date)}', style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(e.title, style: display(24)),
            const SizedBox(height: 8),
            if (a.id.isNotEmpty) GestureDetector(onTap: () => context.push('/artist/${a.id}'), child: Text('By ${a.name}', style: const TextStyle(color: C.mute, fontWeight: FontWeight.w800))),
            const SizedBox(height: 4),
            Text(e.online ? 'Online show' : '${e.venue}, ${e.city}', style: const TextStyle(color: C.mute)),
            if (e.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(e.desc, style: const TextStyle(color: C.mute, height: 1.4))),
            const SizedBox(height: 18),
            if (e.online && !s.digital && !sells) const Text('Tickets for online shows are not sold in this app.', style: TextStyle(color: C.mute))
            else ...[
              Text('Tickets', style: display(16)),
              const SizedBox(height: 8),
              for (final t in e.tiers)
                Panel(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.name, style: const TextStyle(fontWeight: FontWeight.w900)),
                      Text(t.price == 0 ? 'Free' : s.money(t.price), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900)),
                      if (t.left <= 0) const Text('Sold out', style: TextStyle(color: C.bad, fontSize: 13)) else if (t.left <= 20) Text('Only ${t.left} left', style: const TextStyle(color: C.warn, fontSize: 13)),
                    ])),
                    if (sells && t.left > 0) Row(children: [
                      IconButton.outlined(tooltip: 'One fewer', onPressed: qty(t) > 0 ? () => setState(() => _qty[t.id] = qty(t) - 1) : null, icon: const Icon(Icons.remove)),
                      SizedBox(width: 30, child: Text('${qty(t)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                      IconButton.outlined(tooltip: 'One more', onPressed: qty(t) < min(CartArea.most, t.left) ? () => setState(() => _qty[t.id] = qty(t) + 1) : null, icon: const Icon(Icons.add)),
                    ]),
                  ]),
                ),
              if (e.over) const Text('This show has started, so tickets are no longer sold.', style: TextStyle(color: C.mute))
              else if (!sells) const Text('Tickets are not on sale yet.', style: TextStyle(color: C.mute)),
              if (sells && picked > 0) ...[
                Row2(many(picked, 'ticket'), s.money(sub)),
                if (fee > 0) Row2('Booking fee (${pct(s.prices.bookingFeePct)})', s.money(fee)),
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: FilledButton(
                  onPressed: () {
                    s.addTickets(e.id, {for (final t in e.tiers) t.id: qty(t)});
                    setState(_qty.clear);
                    showCart(context);
                  },
                  child: Text(sub == 0 ? 'Get tickets' : 'Buy, ${s.money(sub + fee)}'),
                )),
              ],
            ],
          ]),
        ),
      ]),
      bottomNavigationBar: const AppBottomArea(),
    );
  }
}
