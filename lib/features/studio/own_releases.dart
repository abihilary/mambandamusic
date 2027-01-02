import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/problem.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/forms.dart';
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
    final shared = r.shares.where((x) => x.state == 'accepted' || x.state == 'offered').toList();
    final (words, color) = switch (r.status) {
      'Live' => ('Live. ${[many(plays, 'play'), if (r.sales > 0) many(r.sales, 'sale')].join(', ')}', C.lime),
      'Scheduled' => ('Approved. Goes live ${fmtDate(r.date)}', C.lime),
      'In review' => ('We are checking it', C.warn),
      'Needs changes' => ('Needs changes: ${r.note}', C.warn),
      'Taken down' => ('Taken down: ${r.note}', C.bad),
      _ => (sending > 0 ? 'Draft. ${many(sending, 'song')} uploading' : 'Draft', C.mute),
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
          Text('${r.type.label}, ${many(r.tracks.length, 'song')}', style: const TextStyle(color: C.mute, fontSize: 12)),
          const SizedBox(height: 4),
          Text(words, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
          if (shared.isNotEmpty) Text('Shared with ${many(shared.length, 'person', 'people')}', style: const TextStyle(color: C.mute, fontSize: 13)),
        ])),
        if (open) IconButton(tooltip: 'Delete draft', icon: const Icon(Icons.delete_outline, color: C.mute), onPressed: () async {
          if (await confirm(context, 'Delete “${r.title}”?', 'The draft and its songs are deleted. This cannot be undone.', ok: 'Delete')) await run(() => s.deleteOwn(r));
        }),
        if (r.status == 'Live' || r.status == 'Scheduled') IconButton(tooltip: 'Share the income', icon: const Icon(Icons.group_add_outlined, color: C.mute), onPressed: () => _share(context, s, r)),
        if (r.status == 'In review') TextButton(onPressed: () => run(() => s.submitRelease(r, on: false)), child: const Text('Take back')),
      ]),
    );
  }

  Future<void> _share(BuildContext context, AppStore s, Release r) async {
    final email = TextEditingController(), role = TextEditingController(), part = TextEditingController();
    final sent = await formSheet(context,
        title: 'Share the income', intro: 'Someone who worked on “${r.title}” can get a part of everything it earns. They need an artist profile, and accept it in their wallet.', button: 'Send the offer',
        fields: (_) => [
              for (final x in r.shares) Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Expanded(child: Text('${x.pct}% ${x.role}, ${x.email}\n${switch (x.state) { 'accepted' => 'Accepted', 'offered' => 'No answer yet', _ => 'Declined' }}', style: const TextStyle(color: C.mute, height: 1.4))),
                  if (x.state == 'offered') TextButton(
                    onPressed: () async {
                      Navigator.pop(context);
                      try {
                        await s.answerShare(x.id, false);
                        await s.loadOwn();
                      } catch (e) {
                        if (context.mounted) toast(context, problem(e), bad: true);
                      }
                    },
                    child: const Text('Take back'),
                  ),
                ]),
              ),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Their email on Mambanda')),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(flex: 2, child: TextField(controller: role, maxLength: 60, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'What they did', hintText: 'Producer', counterText: ''))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: part, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)], decoration: const InputDecoration(labelText: 'Part, %'))),
              ]),
            ],
        onSave: () async {
          await s.shop.offerShare(r.id, email.text.trim(), role.text.trim(), int.tryParse(part.text) ?? 0);
          await s.loadOwn();
          return null;
        });
    if (sent && context.mounted) toast(context, 'Offer sent. They will find it in their wallet.');
  }
}
