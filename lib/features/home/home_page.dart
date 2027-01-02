import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/tiles.dart';
import '../reels/reels_section.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});
  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String genre = 'All';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final pl = ref.read(playerProvider);
    final live = s.live.where((r) => genre == 'All' || r.genre == genre).toList();
    final newest = [...live]..sort((a, b) => b.date.compareTo(a.date));
    final albums = live.where((r) => r.type == RType.album).toList()..sort((a, b) => b.streams.compareTo(a.streams));
    final singles = live.where((r) => r.type == RType.single).toList()..sort((a, b) => b.streams.compareTo(a.streams));
    final chart = live.expand((r) => r.tracks.map((t) => (t: t, r: r))).toList()
      ..sort((a, b) => b.t.plays.compareTo(a.t.plays));
    final sponsored = s.campaigns.where((c) => c.status == 'Running' && c.place.contains('home')).firstOrNull;
    final sponsoredRelease = sponsored == null ? null : s.rel(sponsored.target);
    final recent = s.recent.map(s.rel).whereType<Release>().toList();
    final slides = <_HeroSlide>[];
    for (final h in s.home) {
      final r = h.releaseId == null ? null : s.rel(h.releaseId!);
      final e = h.eventId == null ? null : s.ev(h.eventId!);
      if (r == null && e == null) continue;
      final detail = h.subtitle.isNotEmpty ? h.subtitle : r != null ? s.artist(r.artistId).name : fmtDate(e!.date);
      slides.add(_HeroSlide(
        title: h.title, subtitle: h.sponsored ? 'Sponsored · $detail' : detail,
        cover: r?.id ?? 'ev${e!.id}', path: r != null ? r.coverPath : e!.cover,
        onTap: () => context.push(r != null ? '/album/${r.id}' : '/event/${e!.id}'),
      ));
    }
    if (sponsoredRelease != null) {
      slides.add(_HeroSlide(
        title: sponsoredRelease.title,
        subtitle: 'Sponsored · ${s.artist(sponsoredRelease.artistId).name} · ${sponsoredRelease.type.label}',
        cover: sponsoredRelease.id, path: sponsoredRelease.coverPath, onTap: () => context.push('/album/${sponsoredRelease.id}'),
      ));
    }
    if (s.sellsMusic && !s.prem) {
      slides.add(_HeroSlide(
        title: 'Play it with no connection',
        subtitle: 'Premium keeps any song on your phone. ${s.money(s.prices.premium.first.price)} for 30 days.',
        cover: albums.isNotEmpty ? albums.first.id : 'premium', path: albums.firstOrNull?.coverPath,
        onTap: () => context.go('/premium'),
      ));
    }
    for (final r in albums.take(3)) {
      if (r.id == sponsoredRelease?.id || s.home.any((h) => h.releaseId == r.id)) continue;
      slides.add(_HeroSlide(
        title: r.title,
        subtitle: '${s.artist(r.artistId).name} · ${r.genre}', cover: r.id, path: r.coverPath,
        onTap: () => context.push('/album/${r.id}'),
      ));
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(onRefresh: () async {
          final ok = await s.refresh();
          if (!ok && context.mounted) toast(context, 'Could not refresh. Check your connection.', bad: true);
        }, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 28), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 4, 12),
            child: Row(children: [
              Image.asset('assets/logo.png', width: 34, height: 34, fit: BoxFit.contain),
              const SizedBox(width: 10),
              Expanded(child: Text('Mambanda', style: display(18))),
              const CartFab(),
              IconButton(tooltip: 'Profile and settings', onPressed: () => context.push('/profile'), icon: CoverArt('av${s.user?.name}', size: 32, round: true)),
            ]),
          ),
          Chips(items: const ['All', ...kGenres], value: genre, onChanged: (value) => setState(() => genre = value)),
          if (slides.isNotEmpty) ...[
            const SectionHead('Featured for you'),
            _HeroCarousel(key: ValueKey(slides.map((slide) => slide.cover).join('|')), slides: slides),
          ],
          if (live.isEmpty) genre == 'All'
              ? const Empty(Icons.library_music_outlined, 'Music is on its way', 'The first releases will show here. Pull down to check again.')
              : Empty(Icons.library_music_outlined, 'No $genre yet', 'Try another genre.'),
          if (s.reels.isNotEmpty) ...[
            const SectionHead('Reels'),
            const ReelsSection(),
          ],
          if (recent.isNotEmpty) ...[
            const SectionHead('Pick up where you left off'),
            HScroll(height: 200, children: [for (final r in recent) ReleaseCard(r)]),
          ],
          if (albums.isNotEmpty) ...[
            const SectionHead('Popular albums'),
            HScroll(height: 210, children: [for (final r in albums.take(8)) ReleaseCard(r)]),
          ],
          if (singles.isNotEmpty) ...[
            const SectionHead('Popular singles'),
            HScroll(height: 210, children: [for (final r in singles.take(8)) ReleaseCard(r)]),
          ],
          if (s.demo && chart.isNotEmpty) ...[
            const SectionHead('Top 10 · simulated chart'),
            for (var i = 0; i < chart.length && i < 10; i++)
              TrackTile(chart[i].t, chart[i].r, index: i, queue: chart, queueIndex: i),
          ],
          if (s.moods.isNotEmpty) const SectionHead('Made for you'),
          if (s.moods.isNotEmpty) HScroll(height: 164, children: [
            for (final m in s.moods)
              GestureDetector(
                onTap: () {
                  final q = m.ids.map(s.trackById).whereType<(Track, Release)>().map((x) => (t: x.$1, r: x.$2)).toList();
                  if (q.isNotEmpty) pl.playList(q, 0);
                },
                child: SizedBox(width: 128, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CoverArt('mood${m.id}', size: 128), const SizedBox(height: 6),
                  Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                ])),
              ),
          ]),
          if (newest.isNotEmpty) ...[
            const SectionHead('New releases'),
            HScroll(height: 210, children: [for (final r in newest.take(8)) ReleaseCard(r)]),
          ],
          if (s.artists.any((a) => a.id != kMe)) ...[
            const SectionHead('Artists'),
            HScroll(height: 140, children: [for (final a in s.artists.where((a) => a.id != kMe).take(8)) ArtistBubble(a)]),
          ],
          if (s.events.isNotEmpty) SectionHead('Shows', action: 'See all', onAction: () => context.go('/market')),
          for (final e in s.events.take(3)) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: EventCard(e)),
        ])),
      ),
    );
  }

}

class _HeroSlide {
  const _HeroSlide({required this.title, required this.subtitle, required this.cover, required this.onTap, this.path});
  final String title, subtitle, cover;
  final String? path;
  final VoidCallback onTap;
}

class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel({super.key, required this.slides});
  final List<_HeroSlide> slides;
  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: .9);
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || widget.slides.length < 2) return;
      final next = (_index + 1) % widget.slides.length;
      _controller.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 198,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.slides.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) {
              final slide = widget.slides[i];
              return Padding(
                padding: const EdgeInsets.only(left: 20, right: 6),
                child: GestureDetector(
                  onTap: slide.onTap,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(fit: StackFit.expand, children: [
                      CoverArt(slide.cover, radius: 0, path: slide.path),
                      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                        begin: Alignment.centerRight, end: Alignment.centerLeft,
                        colors: [Colors.black.withAlpha(80), Colors.black.withAlpha(235)],
                      ))),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                          Text(slide.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(18)),
                          const SizedBox(height: 4),
                          Text(slide.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.mute, fontSize: 12)),
                        ]),
                      ),
                      const Positioned(right: 16, bottom: 16, child: Icon(Icons.arrow_forward, color: C.lime)),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.slides.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < widget.slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _index == i ? 18 : 6, height: 6,
                  decoration: BoxDecoration(color: _index == i ? C.lime : C.dim, borderRadius: BorderRadius.circular(8)),
                ),
            ]),
          ),
      ]);
}
