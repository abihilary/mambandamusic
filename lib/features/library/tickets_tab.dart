import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';
import '../../widgets/sheets.dart';
import '../studio/door_page.dart';

/// Asks for a code, then goes where it leads.
Future<void> enterCode(BuildContext context, AppStore s) async {
  final used = await askForCode(context, s);
  if (used == null || !context.mounted) return;
  switch (used.kind) {
    case 'door':
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DoorPage(event: used.event, code: used.code, title: used.title)));
    case 'premium':
      toast(context, 'You now share ${used.title}’s Premium');
    default:
      toast(context, 'Your ticket for ${used.title} is here');
  }
}

/// Tickets, and money on its way back to the buyer.
class TicketsTab extends ConsumerWidget {
  const TicketsTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final next = s.tickets.where((t) => !t.over && !t.used).toList()..sort((a, b) => a.date.compareTo(b.date));
    final past = s.tickets.where((t) => t.over || t.used).toList()..sort((a, b) => b.date.compareTo(a.date));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (s.awaiting) const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 14), child: Text('We are waiting for MTN or Orange to confirm your payment. Your tickets will appear here by themselves.', style: TextStyle(color: C.warn, height: 1.4))),
        for (final o in s.owed) _owed(context, s, o),
        for (final t in next) _Ticket(t),
        if (s.tickets.isEmpty) const Empty(Icons.confirmation_number_outlined, 'No tickets yet', 'Tickets you buy appear here. They open with no connection.'),
        if (!(s.user?.guest ?? true)) OutlinedButton.icon(onPressed: () => enterCode(context, s), icon: const Icon(Icons.keyboard_outlined), label: const Text('Enter a code')),
        if (past.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(4, 24, 4, 10), child: Text('Past shows', style: display(16))),
          for (final t in past) _Ticket(t),
        ],
      ]),
    );
  }

  Widget _owed(BuildContext context, AppStore s, Owed o) => Panel(
        margin: const EdgeInsets.only(bottom: 12), border: o.state == 'sent' ? C.line : C.lime,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.money(o.amount)} for you', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 2),
          Text(o.label, style: const TextStyle(color: C.mute)),
          const SizedBox(height: 8),
          Text(
            switch (o.state) {
              'number' => o.note.isEmpty ? 'Tell us where to send it.' : 'We could not send it: ${o.note}',
              'waiting' => 'On its way to ${o.network} ${o.phone}.',
              _ => 'Sent to ${o.network} ${o.phone}. Reference ${o.reference}.',
            },
            style: TextStyle(color: o.state == 'number' && o.note.isNotEmpty ? C.warn : C.text),
          ),
          if (o.state == 'number') ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => payeeSheet(context, title: 'Where should we send it?', intro: 'We send ${s.money(o.amount)} to this account.', button: 'Save', onSave: (to) => s.sendOwed(o, to)),
              child: const Text('Add your number'),
            ),
          ],
        ]),
      );
}

class _Ticket extends ConsumerWidget {
  const _Ticket(this.t);
  final TicketItem t;

  Future<void> _try(BuildContext context, Future<void> change) async {
    try {
      await change;
    } catch (e) {
      if (context.mounted) toast(context, problem(e), bad: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.read(storeProvider), live = !t.used && !t.over;
    const mute = TextStyle(color: C.mute, height: 1.4);
    return Panel(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        Text('${fmtDate(t.date)}, ${fmtTime(t.date)}', style: TextStyle(color: live ? C.lime : C.mute, fontWeight: FontWeight.w800)),
        Text('${t.type}, ${t.online ? 'online' : '${t.venue}, ${t.city}'}', style: mute),
        if (!live) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t.used ? 'Used' : 'Not used', style: mute))
        else if (t.listed) ...[
          const SizedBox(height: 10),
          Text('For sale at ${s.money(t.price)}. If someone buys it, we send you the money.', style: mute),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => _try(context, s.sellTicket(t, null)), child: const Text('Take off sale')),
        ] else ...[
          const SizedBox(height: 14),
          if (t.online) SizedBox(width: double.infinity, child: FilledButton(
            onPressed: t.link.isEmpty ? null : () => launchUrl(Uri.parse(t.link), mode: LaunchMode.externalApplication),
            child: const Text('Open the show'),
          )) else Center(
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: QrImageView(data: t.code, size: 180, padding: EdgeInsets.zero, backgroundColor: Colors.white, semanticsLabel: 'Ticket code for the door'),
              ),
              const SizedBox(height: 10),
              SelectableText(inGroups(t.code), style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
            ]),
          ),
          const SizedBox(height: 14),
          if (t.gift case final gift?) ...[
            const Text('Send this code to your friend. They enter it in their Library, under Tickets. The ticket stays yours until they do.', style: mute),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: SelectableText(inGroups(gift), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 1.2))),
              IconButton(tooltip: 'Copy', onPressed: () { Clipboard.setData(ClipboardData(text: inGroups(gift))); toast(context, 'Copied'); }, icon: const Icon(Icons.copy, size: 20)),
              TextButton(onPressed: () => _try(context, s.giftTicket(t, false)), child: const Text('Cancel it', style: TextStyle(color: C.mute))),
            ]),
          ] else Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _try(context, s.giftTicket(t, true)), child: const Text('Send to a friend', textAlign: TextAlign.center))),
            if (t.price > 0) ...[
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(
                onPressed: () => payeeSheet(context,
                    title: 'Sell this ticket', intro: 'We offer it at ${s.money(t.price)}, what the ticket cost. If someone buys it, we send you that amount. It cannot be used while it is for sale.',
                    button: 'Put up for sale', onSave: (to) => s.sellTicket(t, to)),
                child: const Text('Sell it'),
              )),
            ],
          ]),
        ],
      ]),
    );
  }
}
