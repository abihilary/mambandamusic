import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/sheets.dart';
import '../../widgets/tiles.dart';

class AlbumPage extends ConsumerWidget {
  const AlbumPage(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final pl = ref.read(playerProvider);
    final r = s.rel(id);
    if (r == null) {
      return Scaffold(
        extendBody: true,
        appBar: AppBar(),
        body: const Empty(Icons.album_outlined, 'Not found', 'This release is no longer available.'),
        bottomNavigationBar: const AppBottomArea(),
      );
    }
    final a = s.artist(r.artistId);
    final q = [for (final t in r.tracks) (t: t, r: r)];
    final owned = s.ownedR.contains(r.id);
    final sum = r.tracks.fold(0, (x, t) => x + t.price);
    final save = sum - r.price;
    final liked = s.likedR.contains(r.id);
    final may = [for (final t in r.tracks) if (s.mayKeep(t, r)) t], kept = may.isNotEmpty && may.every(s.isKept), coming = may.any((t) => s.keeping.containsKey(t.id));
    final more = s.live.where((x) => x.artistId == r.artistId && x.id != r.id).toList();
    return Scaffold(
      extendBody: true,
      appBar: AppBar(actions: [
        const CartFab(),
        ReportMenu('release', r.id, r.title),
      ]),
      body: ListView(padding: const EdgeInsets.only(bottom: 112), children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 60), child: CoverArt(r.id, radius: 18, path: r.coverPath)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title, style: display(24)),
            const SizedBox(height: 6),
            GestureDetector(onTap: () => context.push('/artist/${a.id}'), child: Text(a.name, style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 15))),
            const SizedBox(height: 4),
            Text('${r.type.label} - ${r.genre} - ${r.year} - ${r.tracks.length} ${r.tracks.length == 1 ? 'song' : 'songs'}, ${mmss(r.totalSec)}', style: const TextStyle(color: C.mute)),
            if (r.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(r.desc, style: const TextStyle(color: C.mute, height: 1.4))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: () => pl.playList(q, 0), icon: const Icon(Icons.play_arrow), label: const Text('Play'))),
              const SizedBox(width: 10),
              IconButton.outlined(tooltip: 'Shuffle', onPressed: () { final l = [...q]..shuffle(); pl.playList(l, 0); }, icon: const Icon(Icons.shuffle)),
              IconButton.outlined(tooltip: 'Like', onPressed: () => s.toggleLikeR(r.id), icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? C.lime : C.text)),
              if (may.isNotEmpty) IconButton.outlined(
                tooltip: kept ? 'Remove from this phone' : coming ? 'Stop' : 'Keep on this phone',
                onPressed: () => kept || coming ? s.removeKept(may.where((t) => kept || !s.isKept(t))) : s.keep(may),
                icon: Icon(kept ? Icons.download_done : coming ? Icons.close : Icons.download_outlined, color: kept ? C.lime : C.text),
              ),
            ]),
            const SizedBox(height: 12),
            if (owned) const Panel(child: Row(children: [Icon(Icons.check_circle, color: C.lime), SizedBox(width: 10), Expanded(child: Text('You own this. It is in Library, then Bought.', style: TextStyle(fontWeight: FontWeight.w700)))]))
            else if (s.sellsMusic) Panel(
              color: C.s2,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Buy the ${r.type.label.toLowerCase()}, ${s.money(r.price)}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  Text(save > 0 ? 'Saves ${s.money(save)} against buying each song' : 'Pay once, play it any time, even with no connection', style: const TextStyle(color: C.mute, fontSize: 12)),
                ])),
                FilledButton(onPressed: () { final e = s.addRelease(r.id); e == null ? showCart(context) : toast(context, e, bad: true); }, child: const Text('Buy')),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < r.tracks.length; i++)
          TrackTile(r.tracks[i], r, index: i, queue: q, queueIndex: i,
              trailing: owned || !s.sellsMusic ? null : s.owns(r.tracks[i], r) ? const Padding(padding: EdgeInsets.only(right: 4), child: Text('Yours', style: TextStyle(color: C.lime, fontWeight: FontWeight.w800, fontSize: 12))) : TextButton(onPressed: () { final e = s.addTrack(r.tracks[i].id); toast(context, e ?? 'Added to cart', bad: e != null); }, child: Text(s.money(r.tracks[i].price), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w800, fontSize: 12)))),
        if (more.isNotEmpty) ...[const SectionHead('More from this artist'), HScroll(height: 210, children: [for (final x in more) ReleaseCard(x)])],
      ]),
      bottomNavigationBar: const AppBottomArea(),
    );
  }
}
