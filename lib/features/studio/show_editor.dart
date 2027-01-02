import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/pick.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';

/// A show and its tickets. We check it, then it goes on sale.
class ShowEditor extends ConsumerStatefulWidget {
  const ShowEditor({super.key, this.show});
  final EventItem? show;
  @override
  ConsumerState<ShowEditor> createState() => _ShowEditorState();
}

class _TicketRow {
  _TicketRow([this.old])
      : name = TextEditingController(text: old?.name), price = TextEditingController(text: old == null ? '' : '${old.price}'), seats = TextEditingController(text: old == null ? '' : '${old.cap}');
  final Tier? old;
  final TextEditingController name, price, seats;
  void dispose() { name.dispose(); price.dispose(); seats.dispose(); }
}

class _ShowEditorState extends ConsumerState<ShowEditor> {
  late final EventItem _e = widget.show ?? ref.read(storeProvider).newShow();
  late final _title = TextEditingController(text: _e.title), _venue = TextEditingController(text: _e.venue), _city = TextEditingController(text: _e.city),
      _link = TextEditingController(text: _e.link), _about = TextEditingController(text: _e.desc);
  late final _tickets = [for (final t in _e.tiers) _TicketRow(t)];
  late bool _online = _e.online;
  late DateTime _date = _e.date;
  File? _poster;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_tickets.isEmpty) {
      _tickets.add(_TicketRow());
      final d = _e.date;
      _date = DateTime(d.year, d.month, d.day, 20);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _venue, _city, _link, _about]) { c.dispose(); }
    for (final t in _tickets) { t.dispose(); }
    super.dispose();
  }

  Future<void> _pick() async {
    final path = await pickImage();
    if (path == null) return;
    final wrong = await imageProblem(path, side: 600, square: false);
    if (mounted) setState(() { _error = wrong; if (wrong == null) _poster = File(path); });
  }

  Future<void> _when() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date.isAfter(now) ? _date : now, firstDate: now, lastDate: now.add(const Duration(days: 540)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (mounted) setState(() => _date = DateTime(d.year, d.month, d.day, t?.hour ?? _date.hour, t?.minute ?? _date.minute));
  }

  String? _wrong() {
    if (_title.text.trim().isEmpty) return 'Give the show a name.';
    if (!_online && (_venue.text.trim().isEmpty || _city.text.trim().isEmpty)) return 'Add the venue and the city.';
    if (_online && !_link.text.trim().startsWith('https://')) return 'Add the link where people will watch. It starts with https://';
    for (final t in _tickets) {
      final name = t.name.text.trim(), price = int.tryParse(t.price.text), seats = int.tryParse(t.seats.text);
      if (name.isEmpty || price == null || seats == null || seats < 1) return 'Fill in the name, price and number of seats of every ticket type. A free ticket costs 0.';
      if (price > 0 && price < 100) return 'A ticket costs at least 100 FCFA, or 0 if it is free.';
    }
    return null;
  }

  Future<void> _send() async {
    final wrong = _wrong();
    if (wrong != null) return setState(() => _error = wrong);
    setState(() { _busy = true; _error = null; });
    final s = ref.read(storeProvider);
    final e = EventItem(
      _e.id, _title.text.trim(), _e.artistId, _online ? '' : _venue.text.trim(), _online ? '' : _city.text.trim(), _date,
      [for (final t in _tickets) Tier(t.old?.id ?? '', t.name.text.trim(), int.parse(t.price.text), int.parse(t.seats.text), 0)],
      online: _online, desc: _about.text.trim(), link: _online ? _link.text.trim() : '', coverFile: _e.coverFile,
    );
    try {
      await s.saveShow(e, poster: _poster);
      if (!mounted) return;
      Navigator.pop(context);
      toast(context, 'Sent. We will check it before tickets go on sale.');
    } catch (x) {
      if (mounted) setState(() { _busy = false; _error = problem(x); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.read(storeProvider), digits = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)];
    Widget gap([double h = 14]) => SizedBox(height: h);
    return Scaffold(
      appBar: AppBar(title: Text(widget.show?.title ?? 'New show', style: display(17))),
      body: ListView(padding: EdgeInsets.fromLTRB(20, 12, 20, 40 + MediaQuery.paddingOf(context).bottom), children: [
        if (_e.status == 'returned') ...[
          Text('What to change', style: display(16)),
          gap(6),
          Text(_e.note, style: const TextStyle(color: C.warn, height: 1.4)),
          gap(20),
        ],
        TextField(controller: _title, maxLength: 200, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Name of the show', counterText: '')),
        gap(),
        Wrap(spacing: 8, children: [for (final (on, label) in const [(false, 'At a venue'), (true, 'Online')]) ChoiceChip(label: Text(label), selected: _online == on, onSelected: (_) => setState(() => _online = on))]),
        gap(),
        if (_online) TextField(controller: _link, maxLength: 500, keyboardType: TextInputType.url, autocorrect: false, decoration: const InputDecoration(labelText: 'Link where people watch', hintText: 'https://', counterText: ''))
        else ...[
          TextField(controller: _venue, maxLength: 200, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Venue', counterText: '')),
          gap(),
          TextField(controller: _city, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'City', counterText: '')),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero, title: const Text('Date and time', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('${fmtDate(_date)} ${_date.year}, ${fmtTime(_date)}'),
          trailing: const Icon(Icons.calendar_today, size: 18), onTap: _when,
        ),
        gap(6),
        TextField(controller: _about, maxLength: 4000, minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'About the show (optional)', counterText: '')),
        gap(26),
        Text('Poster', style: display(16)),
        gap(10),
        if (_poster != null || _e.cover != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: AspectRatio(aspectRatio: 16 / 9, child: CoverArt('ev${_e.id}', radius: 16, path: _poster?.path ?? _e.cover))),
        OutlinedButton(onPressed: _busy || kIsWeb ? null : _pick, child: Text(_poster == null && _e.coverFile == null ? 'Add a poster' : 'Change the poster')),
        gap(6),
        const Text(kIsWeb ? 'Use the phone app to add a poster.' : 'Best when it is wide. At least 600 pixels high.', style: TextStyle(color: C.mute, fontSize: 13)),
        gap(26),
        Text('Tickets', style: display(16)),
        gap(6),
        Text('Buyers pay a ${pct(s.prices.bookingFeePct)} booking fee on top. You keep ${pct(100 - s.prices.ticketFeePct)} of the price, and get it a day after the show.', style: const TextStyle(color: C.mute, height: 1.4)),
        gap(12),
        for (final t in _tickets)
          Panel(
            key: ObjectKey(t), margin: const EdgeInsets.only(bottom: 10), pad: 12,
            child: Column(children: [
              Row(children: [
                Expanded(child: TextField(controller: t.name, maxLength: 80, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Type', hintText: 'Standard', counterText: ''))),
                if (_tickets.length > 1) IconButton(tooltip: 'Remove this type', onPressed: () => setState(() => _tickets.remove(t)), icon: const Icon(Icons.close, color: C.mute, size: 20)),
              ]),
              gap(10),
              Row(children: [
                Expanded(child: TextField(controller: t.price, keyboardType: TextInputType.number, inputFormatters: digits, decoration: const InputDecoration(labelText: 'Price, FCFA'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: t.seats, keyboardType: TextInputType.number, inputFormatters: digits, decoration: const InputDecoration(labelText: 'Seats'))),
              ]),
            ]),
          ),
        if (_tickets.length < 10) OutlinedButton.icon(onPressed: () => setState(() => _tickets.add(_TicketRow())), icon: const Icon(Icons.add), label: const Text('Another ticket type')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 16), child: Semantics(liveRegion: true, child: Text(_error!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700)))),
        gap(22),
        FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending…' : 'Send for review')),
      ]),
    );
  }
}
