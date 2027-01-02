import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/fmt.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/player_service.dart';
import '../state/store.dart';
import 'common.dart';
import 'cover.dart';
import 'sheets.dart';

class ReleaseCard extends ConsumerWidget {
  const ReleaseCard(this.r, {super.key, this.w = 150, this.showPrice = false});
  final Release r;
  final double w;
  final bool showPrice;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return AnimatedTap(
      onTap: () => context.push('/album/${r.id}'),
      child: SizedBox(
        width: w,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoverArt(r.id, size: w, path: r.coverPath),
          const SizedBox(height: 8),
          Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('${r.type.label} - ${s.artist(r.artistId).name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.mute)),
          if (showPrice) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.money(r.price), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 13))),
        ]),
      ),
    );
  }
}

class HScroll extends StatelessWidget {
  const HScroll({super.key, required this.height, required this.children});
  final double height;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: children.length, separatorBuilder: (_, __) => const SizedBox(width: 14), itemBuilder: (_, i) => children[i],
        ),
      );
}

class ArtistBubble extends StatelessWidget {
  const ArtistBubble(this.a, {super.key});
  final Artist a;
  @override
  Widget build(BuildContext context) => AnimatedTap(
        onTap: () => context.push('/artist/${a.id}'),
        child: SizedBox(
          width: 96,
          child: Column(children: [
            CoverArt('av${a.id}', size: 96, round: true, path: a.photo),
            const SizedBox(height: 8),
            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            Text(a.genre, style: const TextStyle(fontSize: 11, color: C.mute)),
          ]),
        ),
      );
}

class TrackTile extends ConsumerStatefulWidget {
  const TrackTile(this.t, this.r, {super.key, this.index, this.queue, this.queueIndex = 0, this.showCover = false, this.trailing});
  final Track t;
  final Release r;
  final int? index;
  final List<QItem>? queue;
  final int queueIndex;
  final bool showCover;
  final Widget? trailing;
  @override
  ConsumerState<TrackTile> createState() => _TrackTileState();
}

class _TrackTileState extends ConsumerState<TrackTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.t, r = widget.r;
    final s = ref.watch(storeProvider);
    final pl = ref.watch(playerProvider);
    final on = pl.cur?.t.id == t.id;
    final liked = s.likedT.contains(t.id);
    final owned = s.owns(t, r);
    return AnimatedScale(
      scale: _pressed ? .99 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: InkWell(
      onTap: () => widget.queue != null ? pl.playList(widget.queue!, widget.queueIndex) : pl.playOne(t, r),
      onHighlightChanged: (value) { if (_pressed != value) setState(() => _pressed = value); },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          if (widget.index != null) SizedBox(width: 28, child: on && pl.playing ? const Icon(Icons.graphic_eq, color: C.lime, size: 18) : Text('${widget.index! + 1}', style: TextStyle(color: on ? C.lime : C.dim, fontWeight: FontWeight.w800))),
          if (widget.showCover) ...[CoverArt(r.id, size: 46, radius: 8, path: r.coverPath), const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: on ? C.lime : C.text)),
              Text('${s.artist(r.artistId).name}${t.plays > 0 ? ' - ${compact(t.plays)} ${t.plays == 1 ? 'play' : 'plays'}' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.mute)),
            ]),
          ),
          if (widget.trailing != null) widget.trailing!,
          if (!r.local) IconButton(
            visualDensity: VisualDensity.compact,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
              child: Icon(liked ? Icons.favorite : Icons.favorite_border, key: ValueKey(liked), color: liked ? C.lime : C.mute, size: 20),
            ),
            onPressed: () => s.toggleLikeT(t.id),
          ),
          Text(mmss(t.dur), style: const TextStyle(color: C.dim, fontSize: 12)),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.more_vert, color: C.mute, size: 20), onPressed: () => trackMenu(context, ref, t, r, owned)),
        ]),
      ),
    ));
  }
}

void trackMenu(BuildContext context, WidgetRef ref, Track t, Release r, bool owned) {
  final s = ref.read(storeProvider), pl = ref.read(playerProvider);
  sheet(context, (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: CoverArt(r.id, size: 44, radius: 8, path: r.coverPath), title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(s.artist(r.artistId).name)),
          const Divider(height: 1),
          ListTile(leading: const Icon(Icons.queue_play_next), title: const Text('Play next'), onTap: () { pl.playNextUp(t, r); Navigator.pop(ctx); toast(context, 'Playing next'); }),
          ListTile(leading: const Icon(Icons.playlist_add), title: const Text('Add to playlist'), onTap: () { Navigator.pop(ctx); showAddToPlaylist(context, ref, t.id); }),
          if (!r.local && !owned) ListTile(leading: const Icon(Icons.shopping_bag_outlined, color: C.lime), title: Text('Buy song, ${s.money(t.price)}'), onTap: () { Navigator.pop(ctx); final e = s.addTrack(t.id); toast(context, e ?? 'Added to cart', bad: e != null); }),
          if (!r.local) ListTile(leading: const Icon(Icons.album_outlined), title: const Text('Go to album'), onTap: () { Navigator.pop(ctx); context.push('/album/${r.id}'); }),
          if (!r.local) ListTile(leading: const Icon(Icons.person_outline), title: const Text('Go to artist'), onTap: () { Navigator.pop(ctx); context.push('/artist/${r.artistId}'); }),
        ]),
      ));
}

class EventCard extends ConsumerWidget {
  const EventCard(this.e, {super.key});
  final EventItem e;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final f = e.from;
    return Panel(
      pad: 0, onTap: () => context.push('/event/${e.id}'),
      child: Row(children: [
        SizedBox(width: 96, height: 96, child: ClipRRect(borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)), child: CoverArt('ev${e.id}', radius: 0, path: e.cover))),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${fmtDate(e.date)} - ${fmtTime(e.date)}', style: const TextStyle(color: C.lime, fontSize: 12, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
              Text(e.online ? 'Online' : '${e.venue}, ${e.city}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.mute)),
              const SizedBox(height: 6),
              Text(f == null ? 'Sold out' : 'From ${s.money(f)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: f == null ? C.bad : C.text)),
            ]),
          ),
        ),
      ]),
    );
  }
}
