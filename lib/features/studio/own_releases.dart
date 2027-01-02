import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../auth/welcome_page.dart' show problem;
import 'release_editor.dart';

/// An artist's releases as the server has them, from draft to live.
class OwnReleases extends ConsumerWidget {
  const OwnReleases({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    if (!s.canRelease) {
      return Empty(Icons.hourglass_empty, 'Nearly there', 'You can release music as soon as your artist profile is approved.', action: 'Check again', onAction: () async {
        final ok = await s.refresh();
        if (context.mounted && !s.canRelease) toast(context, ok ? 'We have not approved it yet.' : 'Could not refresh. Check your connection.', bad: !ok);
      });
    }
    if (!s.ownLoaded) {
      return s.ownFailed
          ? Empty(Icons.cloud_off, 'Your releases could not be loaded', 'Check your connection, then try again.', action: 'Try again', onAction: s.loadOwn)
          : const Center(child: CircularProgressIndicator(color: C.lime));
    }
    return RefreshIndicator(
      color: C.lime, backgroundColor: C.s2, onRefresh: s.refresh,
      child: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 30 + MediaQuery.paddingOf(context).bottom), children: [
        FilledButton.icon(onPressed: () => _open(context), icon: const Icon(Icons.add), label: const Text('New release')),
        const SizedBox(height: 14),
        if (s.own.isEmpty) const Empty(Icons.album_outlined, 'No releases yet', 'Add a cover and your songs, then send them to us for a quick check.'),
        for (final r in s.own) _card(context, s, r),
      ]),
    );
  }

  void _open(BuildContext context, [Release? r]) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReleaseEditor(release: r)));

  Widget _card(BuildContext context, AppStore s, Release r) {
    final open = r.status == 'Draft' || r.status == 'Needs changes', plays = r.streams;
    final sending = s.uploadsFor(r.id).length;
    final (words, color) = switch (r.status) {
      'Live' => ('Live · ${compact(plays)} ${plays == 1 ? 'play' : 'plays'}', C.lime),
      'Scheduled' => ('Approved. Goes live ${fmtDate(r.date)}', C.lime),
      'In review' => ('We are checking it', C.warn),
      'Needs changes' => ('Needs changes: ${r.note}', C.warn),
      'Taken down' => ('Taken down: ${r.note}', C.bad),
      _ => (sending > 0 ? 'Draft · $sending ${sending == 1 ? 'song' : 'songs'} uploading' : 'Draft', C.mute),
    };
    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
      } catch (e) {
        if (context.mounted) toast(context, problem(e), bad: true);
      }
    }

    return Panel(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: open ? () => _open(context, r) : r.status == 'Live' ? () => context.push('/album/${r.id}') : null,
      child: Row(children: [
        CoverArt(r.id, size: 60, path: r.coverPath),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          Text('${r.type.label} · ${r.tracks.length} ${r.tracks.length == 1 ? 'song' : 'songs'}', style: const TextStyle(color: C.mute, fontSize: 12)),
          const SizedBox(height: 4),
          Text(words, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
        ])),
        if (open) IconButton(tooltip: 'Delete draft', icon: const Icon(Icons.delete_outline, color: C.mute), onPressed: () async {
          if (await confirm(context, 'Delete “${r.title}”?', 'The draft and its songs are deleted. This cannot be undone.', ok: 'Delete')) await run(() => s.deleteOwn(r));
        }),
        if (r.status == 'In review') TextButton(onPressed: () => run(() => s.submitRelease(r, on: false)), child: const Text('Take back')),
      ]),
    );
  }
}
