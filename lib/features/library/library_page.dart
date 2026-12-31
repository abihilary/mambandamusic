import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/tiles.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});
  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  String tab = 'Liked';
  static const tabs = ['Liked', 'Bought', 'Tickets', 'Playlists', 'On this device'];

  Future<void> _pick() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
    if (res == null) return;
    final out = <({String path, String name, int sec})>[];
    for (final f in res.files) {
      if (f.path == null) continue;
      var sec = 0;
      try {
        final p = AudioPlayer();
        final d = await p.setFilePath(f.path!);
        sec = d?.inSeconds ?? 0;
        await p.dispose();
      } catch (_) {}
      out.add((path: f.path!, name: f.name, sec: sec));
    }
    final n = await ref.read(storeProvider).addLocalFiles(out);
    if (mounted) toast(context, n == 1 ? '1 song added' : '$n songs added');
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final pl = ref.read(playerProvider);
    Widget body;
    switch (tab) {
      case 'Liked':
        final q = [for (final id in s.likedT) if (s.trackById(id) != null) (t: s.trackById(id)!.$1, r: s.trackById(id)!.$2)];
        body = q.isEmpty ? const Empty(Icons.favorite_border, 'No liked songs yet', 'Tap the heart on a song to save it here.') : Column(children: [for (var i = 0; i < q.length; i++) TrackTile(q[i].t, q[i].r, showCover: true, queue: q, queueIndex: i)]);
      case 'Bought':
        final q = <QItem>[];
        for (final r in s.releases) { for (final t in r.tracks) { if (s.owns(t, r)) q.add((t: t, r: r)); } }
        body = q.isEmpty ? const Empty(Icons.shopping_bag_outlined, 'Nothing bought yet', 'Songs and albums you buy are yours to keep and play offline.') : Column(children: [for (var i = 0; i < q.length; i++) TrackTile(q[i].t, q[i].r, showCover: true, queue: q, queueIndex: i)]);
      case 'Tickets':
        body = s.tickets.isEmpty ? const Empty(Icons.confirmation_number_outlined, 'No tickets yet', 'Book a show in Market and your QR tickets appear here.') : Column(children: [for (final t in s.tickets) _ticket(context, s, t)]);
      case 'Playlists':
        body = Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: OutlinedButton.icon(onPressed: () => _newPl(context, s), icon: const Icon(Icons.add), label: const Text('New playlist'))),
          for (final p in [...s.playlists, ...s.moods])
            ListTile(
              leading: CoverArt('mood${p.id}', size: 52, radius: 10),
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${p.ids.length} songs${s.moods.contains(p) ? ' - by Mambanda' : ''}'),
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
          Chips(items: tabs, value: tab, onChanged: (v) => setState(() => tab = v)),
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

  Widget _ticket(BuildContext context, AppStore s, TicketItem t) {
    final e = s.ev(t.evId);
    if (e == null) return const SizedBox.shrink();
    final tier = e.tiers.firstWhere((x) => x.id == t.tierId, orElse: () => e.tiers.first);
    final dead = t.status != 'valid';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Panel(
        child: Column(children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              Text('${fmtDate(e.date)} - ${fmtTime(e.date)}', style: const TextStyle(color: C.lime, fontWeight: FontWeight.w800, fontSize: 13)),
              Text('${tier.name} - ${e.online ? 'Online' : e.venue}', style: const TextStyle(color: C.mute, fontSize: 13)),
            ])),
            StatusPill(t.status == 'valid' ? 'Valid' : t.status == 'listed' ? 'Scheduled' : t.status),
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: dead ? C.s3 : Colors.white, borderRadius: BorderRadius.circular(14)),
            child: QrImageView(data: t.code, size: 150, backgroundColor: dead ? C.s3 : Colors.white),
          ),
          const SizedBox(height: 8),
          Text(t.code, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          const SizedBox(height: 10),
          if (t.status == 'valid') Row(children: [
            Expanded(child: OutlinedButton(onPressed: () async { if (await confirm(context, 'Transfer ticket', 'Send this ticket to a friend? It stops working on your phone.')) { s.transferTicket(t); if (context.mounted) toast(context, 'Ticket transferred'); } }, child: const Text('Transfer'))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton(onPressed: () async { if (await confirm(context, 'Resell at face value', 'Resale is capped at ${s.money(t.face)}, what you paid. Mambanda keeps the price fair for fans.', ok: 'List ticket')) { s.listTicket(t); if (context.mounted) toast(context, 'Listed for ${s.money(t.face)}'); } }, child: const Text('Resell'))),
          ]),
          if (t.status == 'listed') OutlinedButton(onPressed: () => s.unlistTicket(t), child: const Text('Take off sale')),
        ]),
      ),
    );
  }
}
