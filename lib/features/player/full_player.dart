import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/sheets.dart';

void openFullPlayer(BuildContext context) {
  showModalBottomSheet(
    context: context, isScrollControlled: true, useSafeArea: true, backgroundColor: C.bg,
    builder: (_) => const FullPlayer(),
  );
}

class FullPlayer extends ConsumerStatefulWidget {
  const FullPlayer({super.key});
  @override
  ConsumerState<FullPlayer> createState() => _FullPlayerState();
}

class _FullPlayerState extends ConsumerState<FullPlayer> {
  double? drag;
  @override
  Widget build(BuildContext context) {
    final p = ref.watch(playerProvider);
    final s = ref.watch(storeProvider);
    final c = p.cur;
    if (c == null) return const SizedBox.shrink();
    final liked = s.likedT.contains(c.t.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.keyboard_arrow_down, size: 30)),
          const Spacer(),
          const Text('Now playing', style: TextStyle(color: C.mute, fontWeight: FontWeight.w700)),
          const Spacer(),
          IconButton(tooltip: 'Close player', onPressed: () { p.close(); Navigator.pop(context); }, icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 8),
        Expanded(child: Center(child: CoverArt(c.r.id, radius: 22, path: c.r.coverPath))),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(21)),
            const SizedBox(height: 4),
            Text(p.problem ?? s.artist(c.r.artistId).name, style: TextStyle(color: p.problem == null ? C.mute : C.warn, fontWeight: FontWeight.w700)),
          ])),
          if (!c.r.local) IconButton(onPressed: () => s.toggleLikeT(c.t.id), icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? C.lime : C.text)),
        ]),
        const SizedBox(height: 10),
        StreamBuilder<Duration>(
          stream: p.position,
          builder: (_, snap) {
            final pos = snap.data ?? Duration.zero;
            final max = p.duration.inMilliseconds.toDouble();
            final v = drag ?? pos.inMilliseconds.toDouble().clamp(0, max == 0 ? 1 : max).toDouble();
            return Column(children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(trackHeight: 4, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), activeTrackColor: C.lime, inactiveTrackColor: C.s3, thumbColor: C.lime, overlayColor: C.lime.withAlpha(30)),
                child: Slider(value: v, max: max == 0 ? 1 : max, onChanged: (x) => setState(() => drag = x), onChangeEnd: (x) { p.seek(Duration(milliseconds: x.round())); setState(() => drag = null); }),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(mmss(v / 1000), style: const TextStyle(color: C.dim, fontSize: 12)),
                Text(mmss(p.duration.inSeconds), style: const TextStyle(color: C.dim, fontSize: 12)),
              ])),
            ]);
          },
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(onPressed: p.toggleShuffle, icon: Icon(Icons.shuffle, color: p.shuffle ? C.lime : C.mute)),
          IconButton(iconSize: 38, onPressed: p.prev, icon: const Icon(Icons.skip_previous)),
          IconButton.filled(
            iconSize: 36, style: IconButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.limeInk, minimumSize: const Size(68, 68)),
            onPressed: p.toggle, icon: Icon(p.playing ? Icons.pause : Icons.play_arrow),
          ),
          IconButton(iconSize: 38, onPressed: p.next, icon: const Icon(Icons.skip_next)),
          IconButton(onPressed: p.toggleRepeat, icon: Icon(Icons.repeat, color: p.repeat ? C.lime : C.mute)),
        ]),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          if (s.demo) TextButton.icon(onPressed: () => showQuality(context, ref), icon: const Icon(Icons.graphic_eq, size: 18), label: Text('${s.kbps} kbps')),
          TextButton.icon(onPressed: () => _sleep(context, p), icon: const Icon(Icons.bedtime_outlined, size: 18), label: Text(p.sleepLeft == null ? 'Sleep timer' : mmss(p.sleepLeft!.inSeconds))),
          TextButton.icon(onPressed: () => _queue(context, p, s), icon: const Icon(Icons.queue_music, size: 18), label: const Text('Queue')),
        ]),
        if (s.demo && !s.prem) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Free plan: an ad plays every 3rd song. Premium removes ads.', style: TextStyle(fontSize: 11, color: C.dim), textAlign: TextAlign.center)),
        if (s.demo) const Text('Demo audio plays a generated beat, up to 75 seconds.', style: TextStyle(fontSize: 11, color: C.dim)),
      ]),
    );
  }

  void _sleep(BuildContext context, PlayerService p) {
    sheet(context, (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(20), child: Align(alignment: Alignment.centerLeft, child: Text('Sleep timer', style: display(17)))),
            for (final m in [5, 15, 30, 60]) ListTile(title: Text('$m minutes'), onTap: () { p.setSleep(m); Navigator.pop(ctx); }),
            if (p.sleepLeft != null) ListTile(title: const Text('Turn off', style: TextStyle(color: C.bad)), onTap: () { p.setSleep(null); Navigator.pop(ctx); }),
            const SizedBox(height: 12),
          ]),
        ));
  }

  void _queue(BuildContext context, PlayerService p, AppStore s) {
    sheet(context, (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(20), child: Align(alignment: Alignment.centerLeft, child: Text('Up next', style: display(17)))),
            Flexible(child: ListView.builder(
              shrinkWrap: true, itemCount: p.queue.length,
              itemBuilder: (_, i) {
                final q = p.queue[i];
                return ListTile(
                  leading: CoverArt(q.r.id, size: 42, radius: 8, path: q.r.coverPath),
                  title: Text(q.t.title, style: TextStyle(fontWeight: FontWeight.w800, color: i == p.index ? C.lime : C.text)),
                  subtitle: Text(s.artist(q.r.artistId).name),
                  onTap: () { p.playList(p.queue, i); Navigator.pop(ctx); },
                );
              },
            )),
          ]),
        ));
  }
}
