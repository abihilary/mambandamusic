import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../data/seed.dart';
import '../state/player_service.dart';
import '../state/store.dart';
import 'common.dart';
import 'cover.dart';
import 'sheets.dart';
import '../features/player/full_player.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider);
    final s = ref.watch(storeProvider);
    final c = p.cur;
    if (c == null) return const SizedBox.shrink();
    final ad = p.adMode;
    return GestureDetector(
      onTap: ad ? null : () => openFullPlayer(context),
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        decoration: BoxDecoration(color: C.s2, borderRadius: BorderRadius.circular(18), border: Border.all(color: ad ? C.warn : C.line)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 4),
            child: Row(children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: Tween<double>(begin: .88, end: 1).animate(animation), child: child),
                ),
                child: CoverArt(c.r.id, key: ValueKey(c.t.id), size: 44, radius: 8, path: c.r.coverPath),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0, .12), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  child: ad
                      ? Column(key: ValueKey('ad${p.sponsorIx}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(kSponsors[p.sponsorIx].$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                          Text('Ad, your song starts in ${p.adLeft}s. Go Premium for no ads.', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.warn)),
                        ])
                      : Column(key: ValueKey(c.t.id), crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                          Text(p.problem ?? s.artist(c.r.artistId).name, maxLines: p.problem == null ? 1 : 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.problem == null ? C.mute : C.warn)),
                        ]),
                ),
              ),
              if (!ad) IconButton(onPressed: p.prev, icon: const Icon(Icons.skip_previous)),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.limeInk),
                onPressed: ad ? null : p.toggle,
                icon: p.loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.limeInk))
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                        child: Icon(p.playing ? Icons.pause : Icons.play_arrow, key: ValueKey(p.playing)),
                      ),
              ),
              if (!ad) IconButton(onPressed: p.next, icon: const Icon(Icons.skip_next)),
              IconButton(tooltip: 'Close player', onPressed: p.close, icon: const Icon(Icons.close, color: C.mute)),
            ]),
          ),
          if (!ad) _Bar(p) else Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: Meter((6 - p.adLeft) / 6, color: C.warn)),
        ]),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.p);
  final PlayerService p;
  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
        stream: p.position,
        builder: (_, snap) {
          final pos = snap.data ?? Duration.zero;
          final d = p.duration.inMilliseconds;
          return Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: Meter(d == 0 ? 0 : pos.inMilliseconds / d));
        },
      );
}

class CartFab extends ConsumerWidget {
  const CartFab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return IconButton(
      onPressed: () => showCart(context),
      icon: Badge(isLabelVisible: s.cartCount > 0, label: Text('${s.cartCount}'), backgroundColor: C.lime, textColor: C.limeInk, child: const Icon(Icons.shopping_bag_outlined)),
    );
  }
}
