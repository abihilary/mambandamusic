import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/pick.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/sheets.dart';
import '../../widgets/tiles.dart';
import 'tickets_tab.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});
  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  Future<void> _pick() async {
    final files = await pickSongs();
    if (files.isEmpty) return;
    final out = [for (final f in files) (path: f.path!, name: f.name, sec: await songLength(f.path!))];
    final n = await ref.read(storeProvider).addLocalFiles(out);
    if (mounted) toast(context, n == 1 ? '1 song added' : '$n songs added');
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final pl = ref.read(playerProvider);
    final bought = [for (final r in s.releases) for (final t in r.tracks) if (s.owns(t, r)) (t: t, r: r)], kept = [for (final (t, r) in s.keptSongs) (t: t, r: r)];
    final tabs = ['Liked', if (s.digital || bought.isNotEmpty) 'Bought', 'Tickets', 'Playlists', if (s.prem || bought.isNotEmpty || kept.isNotEmpty) 'Offline', 'On this device'];
    final chosen = ref.watch(libraryTabProvider), tab = tabs.contains(chosen) ? chosen : tabs.first;
    Widget songs(List<QItem> q) => Column(children: [for (var i = 0; i < q.length; i++) TrackTile(q[i].t, q[i].r, showCover: true, queue: q, queueIndex: i)]);
    Widget body;
    switch (tab) {
      case 'Liked':
        final q = [for (final id in s.likedT) if (s.trackById(id) != null) (t: s.trackById(id)!.$1, r: s.trackById(id)!.$2)];
        body = q.isEmpty ? const Empty(Icons.favorite_border, 'No liked songs yet', 'Tap the heart on a song to save it here.') : songs(q);
      case 'Bought':
        body = bought.isEmpty ? const Empty(Icons.shopping_bag_outlined, 'Nothing bought yet', 'Pay once for a song or an album, then play it any time, even with no connection.') : songs(bought);
      case 'Offline':
        body = kept.isEmpty ? const Empty(Icons.download_outlined, 'No songs kept yet', 'Open a release and tap the arrow to keep it on this phone. It then plays with no connection.') : songs(kept);
      case 'Tickets':
        body = const TicketsTab();
      case 'Playlists':
        body = Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: OutlinedButton.icon(onPressed: () => _newPl(context, s), icon: const Icon(Icons.add), label: const Text('New playlist'))),
          for (final p in [...s.playlists, ...s.moods])
            ListTile(
              leading: CoverArt('mood${p.id}', size: 52, radius: 10),
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${many(p.ids.length, 'song')}${s.moods.contains(p) ? ', by Mambanda' : ''}'),
              trailing: s.playlists.contains(p) ? IconButton(icon: const Icon(Icons.delete_outline, color: C.mute), onPressed: () => s.deletePlaylist(p)) : null,
              onTap: () => _openPl(context, s, pl, p),
            ),
        ]);
      default:
        final q = [for (final t in s.local) (t: t, r: s.localRelease)];
        body = Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.folder_open), label: const Text('Add songs from this phone'))),
          if (q.isEmpty) const Empty(Icons.phone_android, 'No local songs yet', 'Add mp3, m4a or wav files from your phone and play them here. They stay on your device.')
          else for (var i = 0; i < q.length; i++)
            TrackTile(q[i].t, q[i].r, showCover: true, queue: q, queueIndex: i, trailing: IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, color: C.mute, size: 20), onPressed: () => s.removeLocal(q[i].t.id))),
        ]);
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 10), child: Text('Your library', style: display(24))),
          Chips(items: tabs, value: tab, onChanged: (v) => ref.read(libraryTabProvider.notifier).state = v),
          const SizedBox(height: 10),
          body,
          const SizedBox(height: 24),
        ]),
      ),
    );
  }

  void _newPl(BuildContext context, AppStore s) {
    final c = TextEditingController();
    sheet(context, (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
          field('Playlist name', c, hint: 'Weekend vibes'),
          FilledButton(onPressed: () { if (c.text.trim().isEmpty) return; s.newPlaylist(c.text.trim()); Navigator.pop(ctx); }, child: const Text('Create')),
        ]))));
  }

  void _openPl(BuildContext context, AppStore s, PlayerService pl, Playlist p) {
    final q = [for (final id in p.ids) if (s.trackById(id) != null) (t: s.trackById(id)!.$1, r: s.trackById(id)!.$2)];
    sheet(context, (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(20), child: Row(children: [Expanded(child: Text(p.name, style: display(18))), FilledButton(onPressed: q.isEmpty ? null : () { pl.playList(q, 0); Navigator.pop(ctx); }, child: const Text('Play'))])),
            if (q.isEmpty) const Empty(Icons.queue_music, 'Empty playlist', 'Use the song menu, then Add to playlist.')
            else Flexible(child: ListView(shrinkWrap: true, children: [for (var i = 0; i < q.length; i++) TrackTile(q[i].t, q[i].r, showCover: true, queue: q, queueIndex: i)])),
          ]),
        ));
  }
}
