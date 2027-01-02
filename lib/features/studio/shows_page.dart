import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import 'door_page.dart';
import 'show_editor.dart';

/// An artist's own shows, from the first draft to the door.
class ShowsPage extends ConsumerWidget {
  const ShowsPage({super.key});
  static const _mute = TextStyle(color: C.mute, height: 1.4);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    if (!s.demo && !s.canRelease) return const Empty(Icons.hourglass_empty, 'Nearly there', 'You can put on shows as soon as your artist profile is approved.');
    if (!s.showsLoaded) {
      return s.showsFailed
          ? Empty(Icons.cloud_off, 'Your shows could not be loaded', 'Check your connection, then try again.', action: 'Try again', onAction: s.loadShows)
          : const Center(child: CircularProgressIndicator(color: C.lime));
    }
    return RefreshIndicator(
      color: C.lime, backgroundColor: C.s2, onRefresh: s.loadShows,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        FilledButton.icon(onPressed: () => _open(context), icon: const Icon(Icons.add), label: const Text('New show')),
        const SizedBox(height: 14),
        if (s.shows.isEmpty) Empty(Icons.confirmation_number_outlined, 'No shows yet', 'Sell tickets in FCFA. You keep ${pct(100 - s.prices.ticketFeePct)} of the ticket price.'),
        for (final e in s.shows) _card(context, s, e),
      ]),
    );
  }

  void _open(BuildContext context, [EventItem? e]) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShowEditor(show: e)));

  Widget _card(BuildContext context, AppStore s, EventItem e) {
    final live = e.status == 'live', open = e.status == 'draft' || e.status == 'review' || e.status == 'returned';
    final done = e.date.isBefore(DateTime.now().subtract(const Duration(hours: 12)));
    final (words, color) = switch (e.status) {
      'live' => (done ? 'This show is over' : '', C.mute),
      'returned' => ('Needs changes: ${e.note}', C.warn),
      'cancelled' => ('Cancelled. Buyers get their money back.', C.bad),
      'review' => ('We are checking it. Tickets go on sale once it is approved.', C.warn),
      _ => ('Draft', C.mute),
    };
    return Panel(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: open ? () => _open(context, e) : live ? () => context.push('/event/${e.id}') : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoverArt('ev${e.id}', size: 60, path: e.cover),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text('${fmtDate(e.date)}, ${fmtTime(e.date)}', style: _mute),
            Text(e.online ? 'Online' : '${e.venue}, ${e.city}', style: _mute),
            if (words.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(words, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13))),
          ])),
          if (open) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline, color: C.mute), onPressed: () async {
            if (!await confirm(context, 'Delete “${e.title}”?', 'This cannot be undone.', ok: 'Delete')) return;
            try {
              await s.deleteShow(e);
            } catch (x) {
              if (context.mounted) toast(context, problem(x), bad: true);
            }
          }),
        ]),
        if (live) ...[
          const SizedBox(height: 14),
          ExcludeSemantics(child: Meter(e.cap == 0 ? 0 : e.sold / e.cap)),
          const SizedBox(height: 8),
          Text('${fmtN(e.sold)} of ${many(e.cap, 'ticket')} sold${e.inside > 0 ? ', ${many(e.inside, 'person', 'people')} let in' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
          if (!s.demo) Text('Your part is ${s.money(e.share)}', style: _mute),
          if (!e.online && !done) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DoorPage(event: e.id, code: e.doorCode, title: e.title))),
              icon: const Icon(Icons.qr_code_scanner), label: const Text('Check tickets at the door'),
            )),
            if (e.doorCode.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('To have someone help at the door, send them this code. They enter it in their Library, under Tickets. They see tickets, not your money.', style: _mute),
              Row(children: [
                Expanded(child: SelectableText(inGroups(e.doorCode), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: 1.2))),
                IconButton(tooltip: 'Copy', onPressed: () { Clipboard.setData(ClipboardData(text: inGroups(e.doorCode))); toast(context, 'Copied'); }, icon: const Icon(Icons.copy, size: 20)),
              ]),
            ],
          ],
        ],
      ]),
    );
  }
}
