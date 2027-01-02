import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/tiles.dart';
import '../studio/studio_page.dart';

/// Where fans buy songs, albums and tickets. Where no music is sold, only shows.
class MarketPage extends ConsumerStatefulWidget {
  const MarketPage({super.key});
  @override
  ConsumerState<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends ConsumerState<MarketPage> {
  String seg = 'Music', genre = 'All', city = 'All', sort = 'Popular';
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    var rels = s.live.where((r) => genre == 'All' || r.genre == genre).toList();
    rels.sort((a, b) => switch (sort) {
          'Newest' => b.date.compareTo(a.date),
          'Price, low to high' => a.price.compareTo(b.price),
          _ => b.sales.compareTo(a.sales),
        });
    final cities = {for (final e in s.events) if (!e.online) e.city}.toList()..sort(), place = cities.contains(city) ? city : 'All';
    final evs = s.events.where((e) => place == 'All' || e.city == place).toList()..sort((a, b) => a.date.compareTo(b.date));
    final music = s.sellsMusic && seg == 'Music';
    final songs = [for (final r in rels) for (final t in r.tracks) (t: t, r: r)]..sort((a, b) => b.t.plays.compareTo(a.t.plays));
    return Scaffold(
      body: SafeArea(
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 4, 0),
            child: Row(children: [Expanded(child: Text(s.sellsMusic ? 'Market' : 'Shows', style: display(22))), const CartFab()]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: Text(s.sellsMusic ? 'Buy songs and albums. Book tickets. Artists keep ${pct(100 - s.prices.musicFeePct)} of every sale.' : 'Concerts and live music near you.', style: const TextStyle(color: C.mute))),
          if (s.sellsMusic) ...[Chips(items: const ['Music', 'Shows'], value: seg, onChanged: (v) => setState(() => seg = v)), const SizedBox(height: 8)],
          if (music) ...[
            Chips(items: const ['All', ...kGenres], value: genre, onChanged: (v) => setState(() => genre = v)),
            const SizedBox(height: 8),
            Chips(items: const ['Popular', 'Newest', 'Price, low to high'], value: sort, onChanged: (v) => setState(() => sort = v)),
            if (rels.isEmpty) const Empty(Icons.storefront_outlined, 'Nothing here yet', 'Try another genre.')
            else ...[
              const SectionHead('Albums, EPs and singles'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: LayoutBuilder(builder: (context, box) {
                  final w = (box.maxWidth - 14) / 2;
                  // Square cover, then three lines of text that grow with the phone's text size.
                  final text = MediaQuery.textScalerOf(context).scale(66);
                  return GridView.builder(
                    shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: rels.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 16, mainAxisExtent: w + 12 + text),
                    itemBuilder: (_, i) => ReleaseCard(rels[i], w: w, showPrice: true),
                  );
                }),
              ),
              const SectionHead('Songs'),
              for (var i = 0; i < songs.length && i < 8; i++)
                TrackTile(songs[i].t, songs[i].r, showCover: true, queue: songs, queueIndex: i,
                    trailing: s.owns(songs[i].t, songs[i].r)
                        ? const Text('Yours', style: TextStyle(color: C.lime, fontWeight: FontWeight.w800))
                        : TextButton(
                            onPressed: () { final e = s.addTrack(songs[i].t.id); toast(context, e ?? 'Added to cart', bad: e != null); },
                            child: Text(s.money(songs[i].t.price), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900)))),
            ],
          ] else ...[
            if (cities.length > 1) Chips(items: ['All', ...cities], value: place, onChanged: (v) => setState(() => city = v)),
            const SizedBox(height: 14),
            if (evs.isEmpty) const Empty(Icons.confirmation_number_outlined, 'No shows yet', 'New shows appear here as soon as they are announced.')
            else for (final e in evs) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: EventCard(e)),
          ],
          if (s.demo && s.user?.role == 'artist') ...[
            const SectionHead('For artists'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [
                _promo(context, Icons.public, 'Mambanda Distribute', 'Put your music on Spotify, Apple Music, Boomplay and more. You keep 100%.', 'distribute'),
                const SizedBox(height: 10),
                _promo(context, Icons.rocket_launch_outlined, 'Mambanda Boost', 'Promote an album or a show to new fans with a campaign.', 'boost'),
              ]),
            ),
          ],
          const SizedBox(height: 28),
        ]),
      ),
    );
  }

  Widget _promo(BuildContext context, IconData i, String t, String d, String tab) => Panel(
        onTap: () { ref.read(studioTabProvider.notifier).state = tab; context.go('/studio'); },
        child: Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(14)), child: Icon(i, color: C.limeInk)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)), const SizedBox(height: 2), Text(d, style: const TextStyle(color: C.mute, fontSize: 13))])),
          const Icon(Icons.chevron_right, color: C.mute),
        ]),
      );
}
