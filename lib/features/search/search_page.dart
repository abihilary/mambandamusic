import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../data/seed.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/tiles.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final ctl = TextEditingController();
  String q = '';
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final ql = q.toLowerCase().trim();
    final rels = s.live.where((r) => r.title.toLowerCase().contains(ql) || s.artist(r.artistId).name.toLowerCase().contains(ql) || r.genre.toLowerCase().contains(ql)).toList();
    final arts = s.artists.where((a) => a.id != kMe && (a.name.toLowerCase().contains(ql) || a.genre.toLowerCase().contains(ql))).toList();
    final tracks = [for (final r in s.live) for (final t in r.tracks) if (t.title.toLowerCase().contains(ql)) (t: t, r: r)];
    final evs = s.events.where((e) => e.title.toLowerCase().contains(ql) || e.city.toLowerCase().contains(ql)).toList();
    return Scaffold(
      body: SafeArea(
        child: ListView(children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 6), child: Text('Search', style: display(24))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: TextField(controller: ctl, onChanged: (v) => setState(() => q = v), textInputAction: TextInputAction.search,
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Songs, albums, artists, shows', suffixIcon: q.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () { ctl.clear(); setState(() => q = ''); }))),
          ),
          if (ql.isEmpty) ...[
            const SectionHead('Browse by genre'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, runSpacing: 8, children: [for (final g in kGenres) ActionChip(label: Text(g), backgroundColor: C.s2, side: const BorderSide(color: C.line), onPressed: () { ctl.text = g; setState(() => q = g); })]),
            ),
            const SectionHead('Artists'),
            HScroll(height: 140, children: [for (final a in s.artists.where((a) => a.id != kMe)) ArtistBubble(a)]),
          ] else ...[
            if (arts.isNotEmpty) ...[const SectionHead('Artists'), HScroll(height: 140, children: [for (final a in arts) ArtistBubble(a)])],
            if (rels.isNotEmpty) ...[const SectionHead('Albums, EPs and singles'), HScroll(height: 210, children: [for (final r in rels) ReleaseCard(r)])],
            if (tracks.isNotEmpty) ...[const SectionHead('Songs'), for (var i = 0; i < tracks.length && i < 12; i++) TrackTile(tracks[i].t, tracks[i].r, showCover: true, queue: tracks, queueIndex: i)],
            if (evs.isNotEmpty) ...[const SectionHead('Shows'), for (final e in evs) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: EventCard(e))],
            if (arts.isEmpty && rels.isEmpty && tracks.isEmpty && evs.isEmpty) Empty(Icons.search_off, 'Nothing for "$q"', 'Check the spelling or try a genre like Makossa.'),
          ],
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
