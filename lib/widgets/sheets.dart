import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/fmt.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/problem.dart';
import '../data/repositories/shop_repository.dart' show UsedCode;
import '../state/store.dart';
import 'common.dart';
import 'cover.dart';
import 'forms.dart';

// ------------------------------------------------------------ cart
void showCart(BuildContext context) => sheet<void>(context, (_) => const _CartSheet());

class _CartSheet extends ConsumerStatefulWidget {
  const _CartSheet();
  @override
  ConsumerState<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends ConsumerState<_CartSheet> {
  late final AppStore _store;
  String? _message;

  @override
  void initState() {
    super.initState();
    _store = ref.read(storeProvider);
  }

  /// Closing the cart while MTN or Orange are still busy is fine: the store
  /// keeps asking, and says when the payment arrives.
  @override
  void dispose() {
    _store.stopWaiting();
    super.dispose();
  }

  Future<void> _pay() async {
    setState(() => _message = null);
    final nav = Navigator.of(context);
    String? message;
    try {
      final o = await _store.pay();
      if (!mounted) return;
      switch (o.status) {
        case 'paid':
          nav.pop();
          showReceipt(nav.context, o);
          return;
        case 'check' || 'refunded':
          message = 'Your payment arrived, but it needs a closer look. We will deliver it or send your money back. Your order number is ${o.number}.';
        case 'open':
          message = 'We have no answer yet. If you paid, what you bought will arrive by itself. If you did not, you can try again.';
        default:
          message = 'The payment did not go through, so nothing was bought. You can try again.';
      }
    } catch (e) {
      message = problem(e);
      await _store.again(); // the price or the seats may have changed
    }
    if (mounted) setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final all = s.lines, guest = s.user?.guest ?? true;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 8, 6), child: Row(children: [
          Expanded(child: Text('Your cart', style: display(18))),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ])),
        if (s.payStep != null) _progress(s)
        else if (all.isEmpty) Empty(Icons.shopping_bag_outlined, 'Your cart is empty', _message ?? (s.sellsMusic ? 'Songs, albums and tickets you add will show up here.' : 'Tickets you add will show up here.'))
        else Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
            for (final l in all)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CoverArt(l.seed, size: 48, radius: 8, path: l.cover),
                title: Text(l.item.qty > 1 ? '${l.item.qty} × ${l.title}' : l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(l.sub, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(s.money(l.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(tooltip: 'Remove', icon: const Icon(Icons.delete_outline, color: C.mute), onPressed: () => s.removeCart(l.item)),
                ]),
              ),
            const Divider(),
            if (s.bookingFee > 0) ...[
              Row2('Subtotal', s.money(s.subTotal)),
              Row2('Booking fee (${pct(s.prices.bookingFeePct)})', s.money(s.bookingFee)),
            ],
            Row2('Total', s.money(s.cartTotal), bold: true),
            const SizedBox(height: 12),
            if (_message != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Semantics(liveRegion: true, child: Text(_message!, style: const TextStyle(color: C.warn, fontWeight: FontWeight.w700, height: 1.4)))),
            if (guest) ...[
              const Text('Sign in first, so what you buy is yours on any phone.', style: TextStyle(color: C.mute)),
              const SizedBox(height: 12),
              FilledButton(onPressed: () { Navigator.pop(context); s.leaveGuest(); }, child: const Text('Sign in or create an account')),
            ] else ...[
              FilledButton(onPressed: _pay, child: Text(s.cartTotal == 0 ? 'Get it' : 'Pay ${s.money(s.cartTotal)}')),
              if (s.cartTotal > 0) const Padding(padding: EdgeInsets.only(top: 10), child: Text('With MTN MoMo or Orange Money, on the page that opens.', textAlign: TextAlign.center, style: TextStyle(color: C.mute, fontSize: 13))),
            ],
            const SizedBox(height: 20),
          ]),
        ),
      ]),
    );
  }

  Widget _progress(AppStore s) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: C.lime),
          const SizedBox(height: 22),
          Text(switch (s.payStep!) { PayStep.asking => 'Preparing your order', PayStep.page => 'Pay on the page that opens', PayStep.waiting => 'Waiting for MTN or Orange' }, textAlign: TextAlign.center, style: display(18)),
          if (s.payStep == PayStep.waiting) ...[
            const SizedBox(height: 8),
            const Text('Approve the payment on your phone. This closes by itself once it is confirmed.', textAlign: TextAlign.center, style: TextStyle(color: C.mute, height: 1.4)),
            const SizedBox(height: 14),
            TextButton(onPressed: s.stopWaiting, child: const Text('I did not pay', style: TextStyle(color: C.mute, fontWeight: FontWeight.w700))),
          ],
        ]),
      );
}

final libraryTabProvider = StateProvider<String>((ref) => 'Liked');

void showReceipt(BuildContext context, Order o) => sheet<void>(context, (_) => Consumer(builder: (ctx, ref, _) {
      final s = ref.read(storeProvider), tickets = o.has('ticket'), music = o.has('track') || o.has('release');
      return SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
          const Icon(Icons.check_circle, color: C.lime, size: 52),
          const SizedBox(height: 10),
          Text(o.total == 0 ? 'It is yours' : 'Paid. Thank you', textAlign: TextAlign.center, style: display(20)),
          const SizedBox(height: 16),
          OrderLines(o),
          const SizedBox(height: 6),
          Text('Order ${o.number}', style: const TextStyle(color: C.mute, fontSize: 13)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (!tickets && !music) return;
              ref.read(libraryTabProvider.notifier).state = tickets ? 'Tickets' : 'Bought';
              GoRouter.of(context).go('/library');
            },
            child: Text(tickets ? 'Show my tickets' : music ? 'Open my library' : 'Done'),
          ),
          if (o.has('plan') && !tickets && !music) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Premium is on until ${fmtDate(s.premium?.until ?? DateTime.now().add(const Duration(days: 30)))}.', textAlign: TextAlign.center, style: const TextStyle(color: C.mute))),
        ]),
      );
    }));

class OrderLines extends ConsumerWidget {
  const OrderLines(this.o, {super.key});
  final Order o;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.read(storeProvider);
    return Column(children: [
      for (final l in o.lines) Row2(l.qty > 1 ? '${l.qty} × ${l.label}' : l.label, s.money(l.qty * l.unit)),
      if (o.fee > 0) Row2('Booking fee', s.money(o.fee)),
      Row2('Total', s.money(o.total), bold: true),
    ]);
  }
}

// ------------------------------------------------------------ quality / playlist / tip / codes
void showQuality(BuildContext context, WidgetRef ref) {
  sheet(context, (ctx) => Consumer(builder: (ctx, ref, _) {
        final s = ref.watch(storeProvider);
        final opts = [('auto', 'Automatic', 'Best quality for your plan and connection'), ('64', 'Data saver, 64 kbps', 'Uses the least data'), ('128', 'Normal, 128 kbps', 'Good for most phones'), ('320', 'High, 320 kbps', 'Premium only')];
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(20), child: Align(alignment: Alignment.centerLeft, child: Text('Streaming quality', style: display(17)))),
            for (final o in opts)
              ListTile(
                enabled: !(o.$1 == '320' && !s.prem),
                title: Text(o.$2, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(o.$1 == '320' && !s.prem ? 'Premium only' : o.$3),
                trailing: s.quality == o.$1 ? const Icon(Icons.check_circle, color: C.lime) : null,
                onTap: () { s.setQuality(o.$1); Navigator.pop(ctx); },
              ),
            const SizedBox(height: 12),
          ]),
        );
      }));
}

void showAddToPlaylist(BuildContext context, WidgetRef ref, String trackId) {
  final s = ref.read(storeProvider);
  final name = TextEditingController();
  sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(20), child: Align(alignment: Alignment.centerLeft, child: Text('Add to playlist', style: display(17)))),
          Flexible(child: ListView(shrinkWrap: true, children: [
            for (final p in s.playlists)
              ListTile(leading: const Icon(Icons.queue_music), title: Text(p.name), subtitle: Text('${p.ids.length} ${p.ids.length == 1 ? 'song' : 'songs'}'), onTap: () { s.addToPlaylist(p, trackId); Navigator.pop(ctx); toast(context, 'Added to ${p.name}'); }),
          ])),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Row(children: [
              Expanded(child: TextField(controller: name, decoration: const InputDecoration(hintText: 'New playlist name'))),
              const SizedBox(width: 10),
              FilledButton(onPressed: () { if (name.text.trim().isEmpty) return; s.newPlaylist(name.text.trim(), trackId); Navigator.pop(ctx); toast(context, 'Playlist created'); }, child: const Text('Create')),
            ]),
          ),
        ]),
      )));
}

void showTip(BuildContext context, WidgetRef ref, Artist a) {
  final s = ref.read(storeProvider);
  final custom = TextEditingController();
  sheet<void>(context, (ctx) {
    void add(int amount) {
      s.addTip(a.id, amount);
      Navigator.pop(ctx);
      showCart(context);
    }

    return SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: [
        Text('Tip ${a.name}', style: display(18)),
        const SizedBox(height: 6),
        Text('${pct(100 - s.prices.tipFeePct)} goes to the artist.', style: const TextStyle(color: C.mute)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, children: [for (final v in [500, 1000, 2000, 5000]) ActionChip(label: Text(s.money(v)), onPressed: () => add(v))]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: TextField(controller: custom, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], decoration: const InputDecoration(hintText: 'Other amount, FCFA'))),
          const SizedBox(width: 10),
          FilledButton(onPressed: () { final v = int.tryParse(custom.text) ?? 0; v < 200 ? toast(context, 'The smallest tip is 200 FCFA', bad: true) : add(v); }, child: const Text('Add')),
        ]),
      ]),
    );
  });
}

/// A friend's ticket, a place in someone's Premium, or a door to work at.
/// Answers what the code was once it is accepted.
Future<UsedCode?> askForCode(BuildContext context, AppStore s) async {
  final code = TextEditingController();
  UsedCode? used;
  await formSheet(context,
      title: 'Enter a code', intro: 'For a ticket from a friend, a place in someone’s Premium, or the door of a show you help at.', button: 'Use this code',
      fields: (_) => [TextField(controller: code, autofocus: true, textCapitalization: TextCapitalization.characters, autocorrect: false, decoration: const InputDecoration(labelText: 'Code'))],
      onSave: () async {
        if (code.text.trim().isEmpty) return 'Enter the code.';
        used = await s.useCode(code.text);
        return null;
      });
  return used;
}

/// The menu at the top of a release, a show or an artist.
class ReportMenu extends ConsumerWidget {
  const ReportMenu(this.what, this.id, this.title, {super.key});
  final String what, id, title;
  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<int>(
        tooltip: 'More',
        onSelected: (_) => showReport(context, ref.read(storeProvider), id, title),
        itemBuilder: (_) => [PopupMenuItem(value: 0, child: Text('Report this $what'))],
      );
}

/// Something wrong, told to the people who run Mambanda Music.
Future<void> showReport(BuildContext context, AppStore s, String id, String title) async {
  if (s.user?.guest ?? true) return toast(context, 'Sign in to send a report.', bad: true);
  final details = TextEditingController();
  var kind = 'copyright';
  const kinds = {'copyright': 'It uses someone else’s music, picture or name', 'content': 'It is harmful or offensive', 'other': 'Something else'};
  final sent = await formSheet(context,
      title: 'Report “$title”', intro: 'We read every report. The artist is not told who sent it.', button: 'Send report',
      fields: (set) => [
            RadioGroup<String>(
              groupValue: kind, onChanged: (v) => set(() => kind = v!),
              child: Column(children: [for (final k in kinds.entries) RadioListTile(contentPadding: EdgeInsets.zero, value: k.key, title: Text(k.value))]),
            ),
            const SizedBox(height: 8),
            TextField(controller: details, maxLength: 2000, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'What is wrong', counterText: '')),
          ],
      onSave: () async {
        if (details.text.trim().isEmpty) return 'Say what is wrong.';
        await s.shop.report(id, kind, details.text.trim());
        return null;
      });
  if (sent && context.mounted) toast(context, 'Thank you. We will look at it.');
}
