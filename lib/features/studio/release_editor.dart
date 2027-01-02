import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/pick.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart' show kGenres;
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../auth/welcome_page.dart' show problem;

/// An artist's draft: details, cover and songs, then off for review.
class ReleaseEditor extends ConsumerStatefulWidget {
  const ReleaseEditor({super.key, this.release});
  final Release? release;
  @override
  ConsumerState<ReleaseEditor> createState() => _ReleaseEditorState();
}

class _ReleaseEditorState extends ConsumerState<ReleaseEditor> {
  late final Release _first = widget.release ?? ref.read(storeProvider).newRelease();
  late final _title = TextEditingController(text: _first.title), _about = TextEditingController(text: _first.desc);
  late RType _type = _first.type;
  late String _genre = _first.genre.isEmpty ? kGenres.first : _first.genre;
  late DateTime _date = _first.date;
  bool _busy = false, _changed = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _about.dispose();
    super.dispose();
  }

  /// The draft on the server, or null before the first save.
  Release? get _saved => ref.read(storeProvider).own.where((r) => r.id == _first.id).firstOrNull;

  Future<bool> _run(Future<void> Function(AppStore s) action) async {
    if (_busy) return false;
    setState(() { _busy = true; _error = null; });
    try {
      await action(ref.read(storeProvider));
      return true;
    } catch (e) {
      if (mounted) setState(() => _error = problem(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _check(bool ok, String message) {
    if (!ok) setState(() => _error = message);
    return ok;
  }

  Release _filled() {
    final r = Release(id: _first.id, artistId: _first.artistId, title: _title.text.trim(), type: _type, genre: _genre, year: _date.year, tracks: [], date: _date, desc: _about.text.trim());
    return r..coverFile = _saved?.coverFile;
  }

  Future<bool> _save() async {
    if (!_check(_title.text.trim().isNotEmpty, 'Give your release a title.')) return false;
    final ok = await _run((s) => s.saveRelease(_filled()));
    if (ok && mounted) setState(() => _changed = false);
    return ok;
  }

  Future<void> _cover() async {
    final path = await pickImage();
    if (path == null || !mounted) return;
    final wrong = await imageProblem(path, side: 1400);
    if (!mounted || !_check(wrong == null, wrong ?? '')) return;
    await _run((s) => s.saveCover(_filled(), File(path)));
  }

  Future<void> _songs() async {
    final files = await pickSongs(endings: const ['mp3', 'm4a']);
    final refused = <String>[];
    setState(() => _error = null);
    for (final f in files) {
      final seconds = await songLength(f.path!);
      if (!mounted) return;
      final wrong = songProblem(name: f.name, bytes: f.size, seconds: seconds);
      if (wrong != null) { refused.add('${f.name}: $wrong'); continue; }
      ref.read(storeProvider).addSong(_saved!, file: File(f.path!), title: songTitle(f.name), seconds: seconds);
    }
    if (refused.isNotEmpty) setState(() => _error = refused.join('\n'));
  }

  Future<void> _rename(Release r, Track t) async {
    final c = TextEditingController(text: t.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Song title'),
        content: TextField(controller: c, autofocus: true, maxLength: 200, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Title', counterText: '')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save'))],
      ),
    );
    if (title != null && title.isNotEmpty && title != t.title) await _run((s) => s.renameSong(r, t, title));
  }

  Future<void> _send() async {
    if (_changed && !await _save()) return;
    final r = _saved;
    if (r == null || !mounted) return;
    if (!await confirm(context, 'Send “${r.title}” for review?', 'By sending it you confirm you own the rights to this music. You can’t change it while we check it.', ok: 'Send')) return;
    if (await _run((s) => s.submitRelease(r)) && mounted) {
      Navigator.pop(context);
      toast(context, 'Sent. We will check it before it goes live.');
    }
  }

  void _edit(VoidCallback change) => setState(() { change(); _changed = true; });

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final r = s.own.where((r) => r.id == _first.id).firstOrNull;
    final waiting = s.uploadsFor(_first.id);
    return Scaffold(
      appBar: AppBar(title: Text(r?.title ?? 'New release', style: display(17))),
      body: ListView(padding: EdgeInsets.fromLTRB(20, 12, 20, 40 + MediaQuery.paddingOf(context).bottom), children: [
        if (r?.status == 'Needs changes') ...[
          Text('What to change', style: display(16)),
          const SizedBox(height: 6),
          Text(r!.note, style: const TextStyle(color: C.warn, height: 1.4)),
          const SizedBox(height: 20),
        ],
        Wrap(spacing: 8, children: [for (final t in RType.values) ChoiceChip(label: Text(t.label), selected: _type == t, onSelected: (_) => _edit(() => _type = t))]),
        const SizedBox(height: 14),
        TextField(controller: _title, onChanged: (_) => _edit(() {}), maxLength: 200, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Title', counterText: '')),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _genre, dropdownColor: C.s2, decoration: const InputDecoration(labelText: 'Genre'),
          items: [for (final g in {...kGenres, _genre}) DropdownMenuItem(value: g, child: Text(g))], onChanged: (v) => _edit(() => _genre = v!),
        ),
        const SizedBox(height: 14),
        TextField(controller: _about, onChanged: (_) => _edit(() {}), maxLength: 4000, minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'About this release (optional)', counterText: '')),
        ListTile(
          contentPadding: EdgeInsets.zero, title: const Text('Release date', style: TextStyle(fontWeight: FontWeight.w800)), trailing: const Icon(Icons.calendar_today, size: 18),
          subtitle: Text(_date.isAfter(DateTime.now()) ? fmtDate(_date) : 'As soon as it is approved'),
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(context: context, initialDate: _date.isAfter(now) ? _date : now, firstDate: now, lastDate: now.add(const Duration(days: 364)));
            if (d != null) _edit(() => _date = d);
          },
        ),
        if (r == null || _changed) ...[
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _save, child: Text(r == null ? 'Save and add songs' : 'Save changes'))),
        ],
        if (r != null) ...[
          const SizedBox(height: 26),
          Text('Cover', style: display(16)),
          const SizedBox(height: 10),
          Row(children: [
            CoverArt(r.id, size: 110, path: r.coverPath),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OutlinedButton(onPressed: _busy || kIsWeb ? null : _cover, child: Text(r.coverFile == null ? 'Add cover' : 'Change cover')),
              const SizedBox(height: 6),
              const Text('A square image, at least 1400 by 1400 pixels.', style: TextStyle(color: C.mute, fontSize: 13)),
            ])),
          ]),
          const SizedBox(height: 26),
          Text('Songs', style: display(16)),
          const SizedBox(height: 10),
          for (final t in r.tracks) _song(r, t),
          for (final u in waiting) _upload(s, u),
          OutlinedButton.icon(onPressed: _busy || kIsWeb ? null : _songs, icon: const Icon(Icons.add), label: const Text('Add songs')),
          const SizedBox(height: 6),
          Text(kIsWeb ? 'Use the phone app to add covers and songs.' : waiting.isEmpty ? 'MP3 or M4A, up to 50 MB each.' : 'Keep the app open until the songs are uploaded.', style: const TextStyle(color: C.mute, fontSize: 13)),
          const SizedBox(height: 26),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy || waiting.isNotEmpty ? null : _send, child: const Text('Send for review'))),
        ],
        if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator(color: C.lime, backgroundColor: C.s3)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Semantics(liveRegion: true, child: Text(_error!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700)))),
      ]),
    );
  }

  Widget _song(Release r, Track t) => Panel(
        margin: const EdgeInsets.only(bottom: 8), pad: 8,
        child: Row(children: [
          IconButton(tooltip: 'Play', onPressed: () => ref.read(playerProvider).playOne(t, r), icon: const Icon(Icons.play_circle_fill, color: C.lime, size: 32)),
          Expanded(child: InkWell(onTap: () => _rename(r, t), child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800))))),
          Text(mmss(t.dur), style: const TextStyle(color: C.mute, fontSize: 12)),
          IconButton(
            tooltip: 'Remove', icon: const Icon(Icons.close, color: C.mute, size: 18),
            onPressed: () async { if (await confirm(context, 'Remove “${t.title}”?', 'The file is deleted from this release.', ok: 'Remove')) await _run((s) => s.deleteOwn(r, t)); },
          ),
        ]),
      );

  Widget _upload(AppStore s, SongUpload u) => Panel(
        margin: const EdgeInsets.only(bottom: 8), pad: 12,
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u.track.title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (u.error == null) Meter(u.progress) else Text(problem(u.error!), style: const TextStyle(color: C.bad, fontSize: 13)),
            if (u.error == null && u.waiting) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Waiting for a connection', style: TextStyle(color: C.warn, fontSize: 13))),
          ])),
          const SizedBox(width: 10),
          if (u.error == null) Text('${(u.progress * 100).round()}%', style: const TextStyle(color: C.mute, fontSize: 12))
          else TextButton(onPressed: () => s.retryUpload(u), child: const Text('Try again')),
          IconButton(tooltip: 'Cancel', onPressed: () => s.cancelUpload(u), icon: const Icon(Icons.close, color: C.mute, size: 18)),
        ]),
      );
}
