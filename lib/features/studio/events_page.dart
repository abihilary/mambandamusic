import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';

class EventsPage extends ConsumerWidget {
  const EventsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final list = s.myEvents;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      FilledButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _NewEvent())), icon: const Icon(Icons.add), label: const Text('Create a show')),
      const SizedBox(height: 14),
      if (list.isEmpty) const Empty(Icons.confirmation_number_outlined, 'No shows yet', 'Sell tickets in FCFA. You keep 97% and can take an early payout.'),
      for (final e in list)
        Panel(
          margin: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CoverArt('ev${e.id}', size: 56, path: e.cover), const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(e.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)), Text('${fmtDate(e.date)} - ${e.online ? 'Online' : e.city}', style: const TextStyle(color: C.mute, fontSize: 12))])),
            ]),
            const SizedBox(height: 12),
            Meter(e.cap == 0 ? 0 : e.sold / e.cap),
            const SizedBox(height: 6),
            Text('${e.sold} of ${e.cap} sold - ${s.money(e.gross)} gross', style: const TextStyle(color: C.mute, fontSize: 12)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => context.push('/event/${e.id}'), child: const Text('View'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DoorScanner(e.id))), child: const Text('Door scanner'))),
            ]),
            if (s.advanceAvailable(e) > 1000) ...[
              const SizedBox(height: 8),
              FilledButton(onPressed: () async { final a = s.advanceAvailable(e); if (await confirm(context, 'Early payout', 'Get ${s.money(a)} now, before the show. Fee 3%.', ok: 'Take payout')) { s.takeAdvance(e); if (context.mounted) toast(context, 'Added to your wallet'); } }, child: Text('Early payout, ${s.money(s.advanceAvailable(e))}')),
            ],
          ]),
        ),
    ]);
  }
}

class _NewEvent extends ConsumerStatefulWidget {
  const _NewEvent();
  @override
  ConsumerState<_NewEvent> createState() => _NewEventState();
}

class _NewEventState extends ConsumerState<_NewEvent> {
  final title = TextEditingController(), venue = TextEditingController(), desc = TextEditingController();
  final tierName = [TextEditingController(text: 'General'), TextEditingController(text: 'VIP')];
  final tierPrice = [TextEditingController(text: '2000'), TextEditingController(text: '8000')];
  final tierCap = [TextEditingController(text: '200'), TextEditingController(text: '30')];
  String city = 'Douala';
  bool online = false;
  DateTime date = DateTime.now().add(const Duration(days: 30, hours: 3));
  String? err;

  @override
  Widget build(BuildContext context) {
    final s = ref.read(storeProvider);
    return Scaffold(
      appBar: AppBar(title: Text('Create a show', style: display(17))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        field('Show name', title, hint: 'Album launch night'),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: online, onChanged: (v) => setState(() => online = v), activeThumbColor: C.lime, title: const Text('Online show')),
        if (!online) ...[
          field('Venue', venue, hint: 'Institut Francais'),
          DropdownButtonFormField<String>(initialValue: city, dropdownColor: C.s2, decoration: const InputDecoration(labelText: 'City'), items: [for (final c in kCities) DropdownMenuItem(value: c, child: Text(c))], onChanged: (v) => setState(() => city = v!)),
          const SizedBox(height: 14),
        ],
        ListTile(contentPadding: EdgeInsets.zero, title: const Text('Date and time', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('${fmtDate(date)} ${fmtTime(date)}'), trailing: const Icon(Icons.calendar_today, size: 18), onTap: () async {
          final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
          if (d == null || !context.mounted) return;
          final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(date));
          setState(() => date = DateTime(d.year, d.month, d.day, t?.hour ?? date.hour, t?.minute ?? date.minute));
        }),
        field('About the show', desc, lines: 3),
        Text('Ticket types', style: display(15)),
        const SizedBox(height: 8),
        for (var i = 0; i < 2; i++) Row(children: [
          Expanded(flex: 3, child: field('Name', tierName[i])), const SizedBox(width: 8),
          Expanded(flex: 2, child: field('Price', tierPrice[i], type: TextInputType.number)), const SizedBox(width: 8),
          Expanded(flex: 2, child: field('Seats', tierCap[i], type: TextInputType.number)),
        ]),
        Text('Leave a row empty to skip it. Fans pay a ${pct(s.prices.bookingFeePct)} booking fee on top. You keep 97%.', style: const TextStyle(color: C.dim, fontSize: 12)),
        if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () {
            final tiers = <Tier>[];
            for (var i = 0; i < 2; i++) {
              final p = int.tryParse(tierPrice[i].text), c = int.tryParse(tierCap[i].text);
              if (tierName[i].text.trim().isEmpty || p == null || c == null) continue;
              tiers.add(Tier('t$i', tierName[i].text.trim(), p, c, 0));
            }
            if (title.text.trim().length < 3) { setState(() => err = 'Add a show name.'); return; }
            if (!online && venue.text.trim().isEmpty) { setState(() => err = 'Add the venue.'); return; }
            if (tiers.isEmpty) { setState(() => err = 'Add at least one ticket type with a price and seats.'); return; }
            s.createEvent(EventItem('e${DateTime.now().millisecondsSinceEpoch}', title.text.trim(), s.meId, online ? 'Online' : venue.text.trim(), online ? 'Online' : city, date, tiers, online: online, desc: desc.text.trim()));
            Navigator.pop(context);
            toast(context, 'Show is on sale');
          },
          child: const Text('Put on sale'),
        ),
      ]),
    );
  }
}

/// Works with no signal: scans are checked on the phone and queued, then synced later.
class DoorScanner extends ConsumerStatefulWidget {
  const DoorScanner(this.evId, {super.key});
  final String evId;
  @override
  ConsumerState<DoorScanner> createState() => _DoorScannerState();
}

class _DoorScannerState extends ConsumerState<DoorScanner> {
  final manual = TextEditingController();
  String? last;
  DateTime _t = DateTime.fromMillisecondsSinceEpoch(0);

  void _scan(AppStore s, EventItem e, String raw) {
    if (DateTime.now().difference(_t).inMilliseconds < 1500) return;
    _t = DateTime.now();
    final res = s.scan(e, raw);
    setState(() => last = res);
    HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final e = s.ev(widget.evId);
    if (e == null) return const Scaffold();
    final d = s.door(e.id);
    return Scaffold(
      appBar: AppBar(title: Text('Door, ${e.title}', style: display(15))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SwitchListTile(contentPadding: EdgeInsets.zero, value: d.offline, activeThumbColor: C.lime, onChanged: (v) => s.setDoorOffline(e, v), title: const Text('Offline mode', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: const Text('Scan with no signal. Entries sync later.')),
        ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(height: 260, child: MobileScanner(onDetect: (cap) { final v = cap.barcodes.isEmpty ? null : cap.barcodes.first.rawValue; if (v != null) _scan(s, e, v); }, errorBuilder: (_, __, ___) => const Center(child: Text('Camera not available. Type the code below.', style: TextStyle(color: C.mute)))))),
        const SizedBox(height: 12),
        if (last != null) Panel(color: last == 'Valid' ? C.lime.withAlpha(30) : C.bad.withAlpha(30), border: last == 'Valid' ? C.lime : C.bad, child: Row(children: [Icon(last == 'Valid' ? Icons.check_circle : Icons.cancel, color: last == 'Valid' ? C.lime : C.bad), const SizedBox(width: 10), Text(last == 'Valid' ? 'Let them in' : last!, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))])),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: manual, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'Type ticket code'))),
          const SizedBox(width: 8),
          FilledButton(onPressed: () { if (manual.text.trim().isNotEmpty) { _scan(s, e, manual.text); manual.clear(); } }, child: const Text('Check')),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [for (final c in s.doorPool(e)) ActionChip(label: Text(c, style: const TextStyle(fontSize: 11)), onPressed: () { _t = DateTime.fromMillisecondsSinceEpoch(0); _scan(s, e, c); })]),
        const SizedBox(height: 4),
        const Text('Demo codes above. Tap one to simulate a scan.', style: TextStyle(color: C.dim, fontSize: 11)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text('${d.used.length} in, ${d.queue.length} waiting to sync', style: const TextStyle(fontWeight: FontWeight.w800))),
          if (d.queue.isNotEmpty) FilledButton(onPressed: d.offline ? null : () { s.syncDoor(e); toast(context, 'Synced'); }, child: const Text('Sync now')),
        ]),
        if (d.offline && d.queue.isNotEmpty) const Text('Turn off offline mode to sync.', style: TextStyle(color: C.warn, fontSize: 12)),
        const SizedBox(height: 10),
        for (final l in d.log.take(15)) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(l.res == 'Valid' ? Icons.check : Icons.close, color: l.res == 'Valid' ? C.lime : C.bad), title: Text(l.code), subtitle: Text('${l.res} - ${fmtTime(l.t)}${l.queued ? ' - queued' : ''}')),
      ]),
    );
  }
}
