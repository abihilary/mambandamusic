import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import 'own_releases.dart';
import 'release_wizard.dart';
import 'studio_page.dart';

class ReleasesPage extends ConsumerWidget {
  const ReleasesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    if (s.studio != null) return const OwnReleases();
    final list = s.mine;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      FilledButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReleaseWizard())), icon: const Icon(Icons.add), label: const Text('New release')),
      const SizedBox(height: 14),
      if (list.isEmpty) const Empty(Icons.album_outlined, 'No releases yet', 'Upload your first song. It takes about five minutes.'),
      for (final r in list)
        Panel(
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => r.status == 'Draft' ? Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReleaseWizard(edit: r))) : context.push('/album/${r.id}'),
          child: Column(children: [
            Row(children: [
              CoverArt(r.id, size: 60, path: r.coverPath),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                Text('${r.type.label} - ${r.tracks.length} songs - ${fmtDate(r.date)}', style: const TextStyle(color: C.mute, fontSize: 12)),
                const SizedBox(height: 6),
                Text('${r.status} · ${r.plan == 'mambanda' ? 'Mambanda only' : r.plan == 'all' ? 'All stores' : 'Managed'}', style: TextStyle(color: statusColor(r.status), fontSize: 13, fontWeight: FontWeight.w700)),
              ])),
            ]),
            if (r.status != 'Draft') ...[
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _stat('Streams', compact(r.streams)), _stat('Sales', '${r.sales}'), _stat('UPC', r.upc.isEmpty ? '-' : r.upc.substring(0, 6)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => ref.read(studioTabProvider.notifier).state = 'boost', child: const Text('Boost'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton(onPressed: () => ref.read(studioTabProvider.notifier).state = 'distribute', child: const Text('Distribute'))),
              ]),
            ] else ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReleaseWizard(edit: r))), child: const Text('Continue editing'))),
                IconButton(onPressed: () async { if (await confirm(context, 'Delete draft', 'This cannot be undone.', ok: 'Delete')) s.deleteRelease(r); }, icon: const Icon(Icons.delete_outline, color: C.mute)),
              ]),
            ],
          ]),
        ),
    ]);
  }

  Widget _stat(String k, String v) => Column(children: [Text(v, style: display(16)), Text(k, style: const TextStyle(color: C.mute, fontSize: 11))]);
}
