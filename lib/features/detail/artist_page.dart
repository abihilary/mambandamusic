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

class ArtistPage extends ConsumerWidget {
  const ArtistPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final pl = ref.watch(playerProvider);
    final a = s.artist(id);
    final releases = s.live.where((r) => r.artistId == id).toList()
      ..sort((x, y) => y.date.compareTo(x.date));
    final songs = [for (final r in releases) for (final t in r.tracks) (t: t, r: r)]
      ..sort((x, y) => y.t.plays.compareTo(x.t.plays));
    final following = s.following.contains(id);
    final events = s.events.where((e) => e.artistId == id).toList();
    final playlists = s.moods.where((m) => m.ids.any((trackId) => s.trackById(trackId)?.$2.artistId == id)).toList();
    final featured = s.live.where((r) => r.artistId != id && r.splits.any((split) => split.name == a.name)).toList();

    return Scaffold(
      extendBody: true,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            centerTitle: true,
            expandedHeight: 330,
            actions: const [CartFab()],
            flexibleSpace: FlexibleSpaceBar(
              title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(17)),
              titlePadding: const EdgeInsetsDirectional.only(start: 72, end: 56, bottom: 16),
              background: Stack(fit: StackFit.expand, children: [
                CoverArt('av${a.id}', radius: 0, path: a.photo),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x11000000), Color(0xBB000000), C.bg],
                      stops: [0, .58, 1],
                    ),
                  ),
                ),
                if (a.listeners > 0) Positioned(
                  left: 20,
                  bottom: 64,
                  child: Text(
                    '${compact(a.listeners)} monthly ${a.listeners == 1 ? 'listener' : 'listeners'}',
                    style: const TextStyle(color: C.text, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black, blurRadius: 8)]),
                  ),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${a.genre} · ${a.city}', style: const TextStyle(color: C.mute)),
                const SizedBox(height: 14),
                Row(children: [
                  OutlinedButton(
                    onPressed: () => s.toggleFollow(id),
                    child: Text(following ? 'Following' : 'Follow'),
                  ),
                  const SizedBox(width: 10),
                  IconButton.outlined(
                    tooltip: 'Tip this artist',
                    onPressed: () => showTip(context, ref, a),
                    icon: const Icon(Icons.volunteer_activism_outlined),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Shuffle songs',
                    onPressed: songs.isEmpty ? null : () { pl.toggleShuffle(); pl.playList(songs, 0); },
                    icon: const Icon(Icons.shuffle, color: C.lime),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Play artist',
                    style: IconButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.limeInk),
                    onPressed: songs.isEmpty ? null : () => pl.playList(songs, 0),
                    icon: const Icon(Icons.play_arrow),
                  ),
                ]),
              ]),
            ),
          ),
          if (songs.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHead('Popular', action: s.prem ? null : 'Free account')),
            SliverList.builder(
              itemCount: songs.length < 5 ? songs.length : 5,
              itemBuilder: (context, i) => Stack(children: [
                TrackTile(songs[i].t, songs[i].r, index: i, showCover: true, queue: songs, queueIndex: i),
                if (!s.prem)
                  const Positioned.fill(
                    child: IgnorePointer(child: ColoredBox(color: Color(0x55000000))),
                  ),
              ]),
            ),
          ],
          if (releases.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHead('Popular releases')),
            SliverList.builder(
              itemCount: releases.length,
              itemBuilder: (context, i) {
                final r = releases[i];
                return InkWell(
                  onTap: () => context.push('/album/${r.id}'),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Row(children: [
                      CoverArt(r.id, size: 92, radius: 10, path: r.coverPath),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (i == 0) ...[
                          const Text('Latest release', style: TextStyle(color: C.mute, fontSize: 12)),
                          const SizedBox(height: 4),
                        ],
                        Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('${r.type.label} · ${r.year}', style: const TextStyle(color: C.mute)),
                      ])),
                      const Icon(Icons.chevron_right, color: C.dim),
                    ]),
                  ),
                );
              },
            ),
          ],
          if (playlists.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHead('Artist playlists')),
            SliverToBoxAdapter(
              child: HScroll(height: 172, children: [
                for (final playlist in playlists)
                  GestureDetector(
                    onTap: () {
                      final queue = playlist.ids.map(s.trackById).whereType<(Track, Release)>().map((x) => (t: x.$1, r: x.$2)).toList();
                      if (queue.isNotEmpty) pl.playList(queue, 0);
                    },
                    child: SizedBox(width: 138, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CoverArt('mood${playlist.id}', size: 138, radius: 10),
                      const SizedBox(height: 7),
                      Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ])),
                  ),
              ]),
            ),
          ],
          if (featured.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHead('Featuring ${a.name}')),
            SliverToBoxAdapter(child: HScroll(height: 210, children: [for (final r in featured) ReleaseCard(r)])),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('About', style: display(17)),
                const SizedBox(height: 12),
                Panel(
                  pad: 0,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                      child: AspectRatio(aspectRatio: 1.65, child: CoverArt('av${a.id}', radius: 0, path: a.photo)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(a.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
                          OutlinedButton(onPressed: () => s.toggleFollow(id), child: Text(following ? 'Following' : 'Follow')),
                        ]),
                        if (a.listeners > 0) Text('${compact(a.listeners)} monthly ${a.listeners == 1 ? 'listener' : 'listeners'}', style: const TextStyle(color: C.mute)),
                        const SizedBox(height: 14),
                        Text(a.bio, maxLines: 5, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.mute, height: 1.45)),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          if (events.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHead('Shows')),
            SliverList.builder(
              itemCount: events.length,
              itemBuilder: (context, i) => Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: EventCard(events[i])),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 112)),
        ],
      ),
      bottomNavigationBar: AppBottomArea(
        selectedIndex: AppBottomArea.lastSelectedIndex,
        onDestinationSelected: (i) => context.go(appTabRoutes[i]),
      ),
    );
  }
}
