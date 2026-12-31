import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Split;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/sheets.dart';

/// Six steps: details, songs (real file upload with preview), cover, splits, distribution plan, review.
class ReleaseWizard extends ConsumerStatefulWidget {
  const ReleaseWizard({super.key, this.edit});
  final Release? edit;
  @override
  ConsumerState<ReleaseWizard> createState() => _ReleaseWizardState();
}

class _ReleaseWizardState extends ConsumerState<ReleaseWizard> {
  int step = 0;
  late Release r;
  final title = TextEditingController(), desc = TextEditingController();
  String? err;
  bool busy = false;
  static const names = ['Details', 'Songs', 'Cover', 'Splits', 'Distribution', 'Review'];

  @override
  void initState() {
    super.initState();
    r = widget.edit ??
        Release(id: 'new${DateTime.now().millisecondsSinceEpoch}', artistId: kMe, title: '', type: RType.single, genre: 'Makossa', year: DateTime.now().year, tracks: [], status: 'Draft',
            date: DateTime.now(), splits: [Split(ref.read(storeProvider).me.name, 'Artist', 100)]);
    title.text = r.title;
    desc.text = r.desc;
  }

  Future<void> _pickSongs() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
    if (res == null) return;
    for (final f in res.files) {
      if (f.path == null) continue;
      var sec = 0;
      try { final p = AudioPlayer(); final d = await p.setFilePath(f.path!); sec = d?.inSeconds ?? 0; await p.dispose(); } catch (_) {}
      final n = r.tracks.length + 1;
      r.tracks.add(Track('${r.id}t$n', f.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' '), sec, 0, price: r.type == RType.single ? 300 : 300, path: f.path, isrc: 'CM-MMB-26-${10000 + n * 137}'));
    }
    setState(() {});
  }

  Future<void> _pickCover() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    if (res?.files.single.path != null) setState(() => r.coverPath = res!.files.single.path);
  }

  bool _validate() {
    String? e;
    switch (step) {
      case 0:
        if (title.text.trim().length < 2) e = 'Give your release a title.';
        if (r.type == RType.single && r.tracks.length > 1) e = 'A single has one song. Pick EP or Album, or remove songs.';
      case 1:
        if (r.tracks.isEmpty) e = 'Add at least one audio file.';
        if (r.type == RType.single && r.tracks.length != 1) e = 'A single has exactly one song.';
        if (r.type == RType.ep && r.tracks.length > 6) e = 'An EP has up to 6 songs.';
        if (r.tracks.any((t) => t.title.trim().isEmpty)) e = 'Every song needs a title.';
      case 3:
        if (r.splits.fold(0, (a, x) => a + x.pct) != 100) e = 'Splits must add up to 100%. Now ${r.splits.fold(0, (a, x) => a + x.pct)}%.';
    }
    setState(() => err = e);
    return e == null;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final pl = ref.read(playerProvider);
    r.title = title.text.trim();
    r.desc = desc.text.trim();
    return Scaffold(
      appBar: AppBar(
        title: Text(names[step], style: display(17)),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () async { if (r.title.isNotEmpty || r.tracks.isNotEmpty) { s.saveDraft(r); toast(context, 'Saved as draft'); } Navigator.pop(context); }),
        bottom: PreferredSize(preferredSize: const Size.fromHeight(6), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Meter((step + 1) / names.length))),
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (step == 0) ...[
          Wrap(spacing: 8, children: [for (final t in RType.values) ChoiceChip(label: Text('${t.label}, ${t.basePrice} FCFA'), selected: r.type == t, onSelected: (_) => setState(() { r.type = t; r.price = t.basePrice; }))]),
          const SizedBox(height: 16),
          field('Title', title, hint: 'Midnight In Douala'),
          DropdownButtonFormField<String>(value: r.genre, dropdownColor: C.s2, decoration: const InputDecoration(labelText: 'Genre'), items: [for (final g in kGenres) DropdownMenuItem(value: g, child: Text(g))], onChanged: (v) => setState(() => r.genre = v!)),
          const SizedBox(height: 14),
          field('About this release (optional)', desc, lines: 3),
          ListTile(contentPadding: EdgeInsets.zero, title: const Text('Release date', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(fmtDate(r.date)), trailing: const Icon(Icons.calendar_today, size: 18), onTap: () async {
            final d = await showDatePicker(context: context, initialDate: r.date, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
            if (d != null) setState(() => r.date = d);
          }),
        ],
        if (step == 1) ...[
          const Text('Add your audio files. WAV or MP3, any length. Tap play to check them.', style: TextStyle(color: C.mute)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _pickSongs, icon: const Icon(Icons.upload_file), label: const Text('Choose audio files')),
          const SizedBox(height: 12),
          for (var i = 0; i < r.tracks.length; i++)
            Panel(
              margin: const EdgeInsets.only(bottom: 8), pad: 10,
              child: Row(children: [
                IconButton(onPressed: () => pl.playOne(r.tracks[i], r), icon: const Icon(Icons.play_circle_fill, color: C.lime, size: 32)),
                Expanded(child: TextFormField(initialValue: r.tracks[i].title, onChanged: (v) => r.tracks[i].title = v, decoration: const InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false))),
                Text(mmss(r.tracks[i].dur), style: const TextStyle(color: C.dim, fontSize: 12)),
                IconButton(onPressed: () => setState(() => r.tracks.removeAt(i)), icon: const Icon(Icons.close, color: C.mute, size: 18)),
              ]),
            ),
          if (r.tracks.isEmpty) const Empty(Icons.audio_file_outlined, 'No songs yet', 'Choose files from your phone to upload them.'),
        ],
        if (step == 2) ...[
          Center(child: CoverArt(r.id, size: 220, radius: 20, path: r.coverPath)),
          const SizedBox(height: 16),
          OutlinedButton.icon(onPressed: _pickCover, icon: const Icon(Icons.image_outlined), label: Text(r.coverPath == null ? 'Upload cover art' : 'Change cover art')),
          const SizedBox(height: 8),
          const Text('Use a square image, at least 1400 by 1400 pixels. No cover? We make one for you.', style: TextStyle(color: C.mute, fontSize: 13), textAlign: TextAlign.center),
        ],
        if (step == 3) ...[
          const Text('Who gets paid? Splits are paid out automatically to each person.', style: TextStyle(color: C.mute)),
          const SizedBox(height: 12),
          for (var i = 0; i < r.splits.length; i++)
            Panel(
              margin: const EdgeInsets.only(bottom: 8), pad: 12,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextFormField(initialValue: r.splits[i].name, onChanged: (v) => r.splits[i].name = v, decoration: const InputDecoration(hintText: 'Name', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none)),
                  Text(r.splits[i].role, style: const TextStyle(color: C.mute, fontSize: 12)),
                ])),
                SizedBox(width: 70, child: TextFormField(initialValue: '${r.splits[i].pct}', keyboardType: TextInputType.number, onChanged: (v) => setState(() => r.splits[i].pct = int.tryParse(v) ?? 0), decoration: const InputDecoration(suffixText: '%'))),
                if (i > 0) IconButton(onPressed: () => setState(() => r.splits.removeAt(i)), icon: const Icon(Icons.close, size: 18, color: C.mute)),
              ]),
            ),
          OutlinedButton.icon(onPressed: () => setState(() => r.splits.add(Split('', 'Producer', 0))), icon: const Icon(Icons.add), label: const Text('Add a person')),
          const SizedBox(height: 8),
          Text('Total ${r.splits.fold(0, (a, x) => a + x.pct)}%', style: TextStyle(fontWeight: FontWeight.w900, color: r.splits.fold(0, (a, x) => a + x.pct) == 100 ? C.lime : C.warn)),
        ],
        if (step == 4) ...[
          const Text('Where should your music go?', style: TextStyle(color: C.mute)),
          const SizedBox(height: 12),
          for (final p in _plans) Panel(
            margin: const EdgeInsets.only(bottom: 10), color: r.plan == p.$1 ? C.lime.withAlpha(22) : C.s1, border: r.plan == p.$1 ? C.lime : C.line,
            onTap: () => setState(() => r.plan = p.$1),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(p.$2, style: display(15))), Text(p.$3 == 0 ? 'Free' : s.money(p.$3), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900))]),
              const SizedBox(height: 6),
              Text(p.$4, style: const TextStyle(color: C.mute, fontSize: 13)),
            ]),
          ),
        ],
        if (step == 5) ...[
          Row(children: [CoverArt(r.id, size: 84, path: r.coverPath), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.title, style: display(18)), Text('${r.type.label} - ${r.genre} - ${r.tracks.length} songs', style: const TextStyle(color: C.mute))]))]),
          const SizedBox(height: 16),
          Panel(child: Column(children: [
            Row2('Release date', fmtDate(r.date)),
            Row2('Splits', r.splits.map((x) => '${x.name} ${x.pct}%').join(', ')),
            Row2('Distribution', _plans.firstWhere((p) => p.$1 == r.plan).$2),
            Row2('Fee', _plans.firstWhere((p) => p.$1 == r.plan).$3 == 0 ? 'Free' : s.money(_plans.firstWhere((p) => p.$1 == r.plan).$3)),
            const Row2('ISRC and UPC', 'Created for you'),
          ])),
          const SizedBox(height: 10),
          const Text('By publishing you confirm you own the rights to this music.', style: TextStyle(color: C.dim, fontSize: 12)),
        ],
        if (err != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(err!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
        const SizedBox(height: 24),
        Row(children: [
          if (step > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() { step--; err = null; }), child: const Text('Back'))),
          if (step > 0) const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: busy ? null : () async {
                if (!_validate()) return;
                if (step < 5) { setState(() => step++); return; }
                final fee = AppStore.distFees[r.plan] ?? 0;
                if (fee > s.avail) { setState(() => err = 'Your wallet has ${s.money(s.avail)}. You need ${s.money(fee)}. Pick a cheaper plan or top up.'); return; }
                setState(() => busy = true);
                final wasDraft = widget.edit != null;
                s.publish(r, wasDraft: wasDraft);
                if (mounted) { Navigator.pop(context); toast(context, r.plan == 'mambanda' ? 'Your release is live on Mambanda' : 'Sent to stores. Track progress in Distribute.'); }
              },
              child: Text(step < 5 ? 'Next' : 'Publish'),
            ),
          ),
        ]),
        if (step == 5) TextButton(onPressed: () { s.saveDraft(r); Navigator.pop(context); toast(context, 'Saved as draft'); }, child: const Text('Save as draft', style: TextStyle(color: C.mute))),
      ]),
    );
  }

  static const _plans = [
    ('mambanda', 'Mambanda only', 0, 'Live on Mambanda right away. You keep all your royalties.'),
    ('all', 'All stores', 10000, 'Spotify, Apple Music, YouTube Music, Boomplay, Audiomack, Deezer and TikTok. 10,000 FCFA a year. You keep 100%.'),
    ('managed', 'Managed launch', 50000, 'We do it for you: store pitching, a release plan and a first Boost campaign.'),
  ];
}
