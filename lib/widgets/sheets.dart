import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import 'common.dart';
import 'cover.dart';

// ------------------------------------------------------------ cart
void showCart(BuildContext context) {
  sheet(context, (_) => const _CartSheet());
}

class _CartSheet extends ConsumerWidget {
  const _CartSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final L = s.lines;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 18, 8, 6), child: Row(children: [
          Expanded(child: Text('Your cart', style: display(18))),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ])),
        if (L.isEmpty) const Empty(Icons.shopping_bag_outlined, 'Your cart is empty', 'Songs, albums and tickets you add will show up here.')
        else Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
            for (final l in L)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CoverArt(l.seed, size: 48, radius: 8, path: l.cover),
                title: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(l.sub, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(s.money(l.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(icon: const Icon(Icons.delete_outline, color: C.mute), onPressed: () => s.removeCart(l.item)),
                ]),
              ),
            const Divider(),
            Row2('Subtotal', s.money(s.subTotal)),
            if (s.bookingFee > 0) Row2('Ticket booking fee (${pct(s.prices.bookingFeePct)})', s.money(s.bookingFee)),
            Row2('Total', s.money(s.cartTotal), bold: true),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final nav = Navigator.of(context);
                final ctx = context;
                final ok = await showPay(ctx, amount: s.cartTotal, title: 'Pay for your order');
                if (ok) {
                  final rc = s.fulfill();
                  nav.pop();
                  if (ctx.mounted) showReceipt(ctx, ref, rc);
                }
              },
              child: const Text('Continue to demo checkout'),
            ),
            const SizedBox(height: 16),
          ]),
        ),
      ]),
    );
  }
}

void showReceipt(BuildContext context, WidgetRef ref, Receipt rc) {
  final s = ref.read(storeProvider);
  sheet(context, (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle, color: C.lime, size: 56),
            const SizedBox(height: 10),
            Text('Demo purchase complete', style: display(20)),
            const SizedBox(height: 6),
            Text('Simulated total: ${s.money(rc.total)} · no money moved', style: const TextStyle(color: C.mute), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            if (rc.music > 0) const Text('Your demo purchase is in Library, then Bought.', textAlign: TextAlign.center, style: TextStyle(color: C.mute)),
            if (rc.tickets > 0) const Text('Your tickets are in Library, then Tickets. Show the QR code at the door.', textAlign: TextAlign.center, style: TextStyle(color: C.mute)),
            if (rc.plan) const Text('Premium is on. No ads and up to 320 kbps.', textAlign: TextAlign.center, style: TextStyle(color: C.mute)),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
          ]),
        ),
      ));
}

// ------------------------------------------------------------ payment (shared: orders, campaigns, plans)
Future<bool> showPay(BuildContext context, {required int amount, required String title}) async {
  final r = await sheet<bool>(context, (_) => _PaySheet(amount, title));
  return r ?? false;
}

class _PaySheet extends ConsumerStatefulWidget {
  const _PaySheet(this.amount, this.title);
  final int amount;
  final String title;
  @override
  ConsumerState<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends ConsumerState<_PaySheet> {
  String method = 'MTN MoMo';
  bool busy = false;
  static const methods = ['MTN MoMo', 'Orange Money', 'Card', 'PayPal'];

  Future<void> pay() async {
    setState(() => busy = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    return SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
        Row(children: [Expanded(child: Text(widget.title, style: display(17))), IconButton(onPressed: () => Navigator.pop(context, false), icon: const Icon(Icons.close))]),
        Text('Total ${s.money(widget.amount)}', style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 18)),
        const SizedBox(height: 14),
        const Text('Choose a payment method to simulate', style: TextStyle(color: C.mute, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in methods)
            ChoiceChip(label: Text(m), selected: method == m, showCheckmark: false, onSelected: busy ? null : (_) => setState(() => method = m),
                selectedColor: C.lime, backgroundColor: C.s2, labelStyle: TextStyle(color: method == m ? C.limeInk : C.text, fontWeight: FontWeight.w800), side: BorderSide(color: method == m ? C.lime : C.line), shape: const StadiumBorder()),
        ]),
        const SizedBox(height: 16),
        const Panel(
          color: C.s2,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.science_outlined, color: C.lime),
            SizedBox(width: 10),
            Expanded(child: Text('Proposal demo only. No phone, card, or payment details are collected, and no money moves.', style: TextStyle(color: C.mute, height: 1.4))),
          ]),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : pay,
          child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: C.limeInk)) : const Text('Simulate payment'),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------ quality / playlist / tip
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
  sheet(context, (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tip ${a.name}', style: display(18)),
            const SizedBox(height: 6),
            const Text('95% of every tip goes straight to the artist.', style: TextStyle(color: C.mute)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [for (final v in [500, 1000, 2000, 5000]) ActionChip(label: Text(s.money(v)), onPressed: () { s.addTip(a.id, v); Navigator.pop(ctx); toast(context, 'Tip added to cart'); })]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: TextField(controller: custom, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(hintText: 'Other amount, FCFA'))),
              const SizedBox(width: 10),
              FilledButton(onPressed: () { final v = int.tryParse(custom.text) ?? 0; if (v < 200) { toast(context, 'The minimum tip is 200 FCFA', bad: true); return; } s.addTip(a.id, v); Navigator.pop(ctx); toast(context, 'Tip added to cart'); }, child: const Text('Add')),
            ]),
          ]),
        ),
      ));
}
