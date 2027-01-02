import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';

/// The Premium that runs now, and who shares it.
class PlanSection extends ConsumerWidget {
  const PlanSection({super.key});

  Future<void> _remove(BuildContext context, AppStore s, String? id, String title, String text) async {
    if (!await confirm(context, title, text, ok: id == null ? 'Leave' : 'Remove')) return;
    try {
      await s.removeMember(id);
    } catch (e) {
      if (context.mounted) toast(context, problem(e), bad: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider), p = s.premium;
    if (p == null || !s.prem) return const SizedBox.shrink();
    final free = p.places - 1 - p.members.length;
    return Panel(
      color: C.lime.withAlpha(22), border: C.lime,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Premium ${s.prices.option(p.tier).name}', style: display(16)),
        const SizedBox(height: 4),
        Text(p.mine ? 'Runs until ${fmtDate(p.until)}' : 'Shared by ${p.owner}, until ${fmtDate(p.until)}', style: const TextStyle(color: C.mute)),
        if (!p.mine) TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => _remove(context, s, null, 'Leave this plan?', 'You lose Premium, and the songs it keeps on your phone.'),
          child: const Text('Leave this plan', style: TextStyle(color: C.mute)),
        ),
        if (p.mine && p.places > 1) ...[
          const SizedBox(height: 14),
          for (final m in p.members) Row(children: [
            Expanded(child: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800))),
            TextButton(onPressed: () => _remove(context, s, m.id, 'Remove ${m.name}?', 'They lose Premium. Their place is free for someone else.'), child: const Text('Remove', style: TextStyle(color: C.mute))),
          ]),
          if (free > 0 && p.invite != null) ...[
            Text('${many(free, 'place')} left. Send this code to someone you want to add. They enter it in their Library, under Tickets.', style: const TextStyle(color: C.mute, height: 1.4)),
            Row(children: [
              Expanded(child: SelectableText(inGroups(p.invite!), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 1.2))),
              IconButton(tooltip: 'Copy', onPressed: () { Clipboard.setData(ClipboardData(text: inGroups(p.invite!))); toast(context, 'Copied'); }, icon: const Icon(Icons.copy, size: 20)),
            ]),
          ],
        ],
      ]),
    );
  }
}
