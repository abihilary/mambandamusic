import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});
  static const _sources = {'sales': 'Music sales', 'tickets': 'Tickets', 'tips': 'Tips', 'streams': 'Premium listening'};
  static const _mute = TextStyle(color: C.mute, height: 1.4);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider), w = s.wallet;
    if (!s.demo && !s.canRelease) return const Empty(Icons.hourglass_empty, 'Nearly there', 'Your wallet opens as soon as your artist profile is approved.');
    if (w == null) {
      return s.walletFailed
          ? Empty(Icons.cloud_off, 'Your wallet could not be loaded', 'Check your connection, then try again.', action: 'Try again', onAction: s.loadWallet)
          : const Center(child: CircularProgressIndicator(color: C.lime));
    }
    final payee = w.payee, enough = w.available >= s.prices.minWithdrawal;
    return RefreshIndicator(
      color: C.lime, backgroundColor: C.s2, onRefresh: s.loadWallet,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        Panel(
          color: C.lime, border: C.lime,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Available to withdraw', style: TextStyle(color: C.limeInk, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.money(w.available), style: display(30, color: C.limeInk)),
            const SizedBox(height: 4),
            Text('${w.pending > 0 ? '${s.money(w.pending)} on its way. ' : ''}${s.digital ? 'Sales arrive after a day, tickets a day after the show.' : 'Ticket money arrives a day after the show.'}', style: TextStyle(color: C.limeInk.withAlpha(200), fontSize: 13)),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.limeInk, foregroundColor: C.lime, disabledBackgroundColor: C.limeInk.withAlpha(60), disabledForegroundColor: C.limeInk.withAlpha(170)),
              onPressed: payee == null ? () => _payee(context, s) : enough ? () => _withdraw(context, s, w) : null,
              child: Text(payee == null ? 'Add your number' : enough ? 'Withdraw' : 'From ${s.money(s.prices.minWithdrawal)}'),
            ),
          ]),
        ),
        for (final o in w.offers) _offer(context, s, o),
        if (w.payouts.isNotEmpty) ...[
          _head('Withdrawals'),
          for (final p in w.payouts.take(5))
            Panel(
              margin: const EdgeInsets.only(bottom: 8), pad: 14,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s.money(p.amount - p.fee)} to ${p.network} ${p.phone}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    switch (p.state) { 'waiting' => 'Asked ${ago(p.at)}. We send it by hand, usually within a day.', 'sent' => 'Sent ${fmtDay(p.at)}. Reference ${p.reference}', _ => 'Not sent: ${p.note}. The money is back in your wallet.' },
                    style: TextStyle(color: p.state == 'refused' ? C.warn : C.mute, fontSize: 13),
                  ),
                ])),
              ]),
            ),
        ],
        _head('Where it comes from'),
        for (final e in _sources.entries.where((e) => s.digital || e.key == 'tickets' || (w.earned[e.key] ?? 0) > 0))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700)), Text(s.money(w.earned[e.key] ?? 0), style: const TextStyle(fontWeight: FontWeight.w900))]),
              const SizedBox(height: 6),
              ExcludeSemantics(child: Meter(w.total == 0 ? 0 : (w.earned[e.key] ?? 0) / w.total)),
            ]),
          ),
        if (payee != null) ...[
          _head('Your number'),
          Panel(
            pad: 14, onTap: () => _payee(context, s),
            child: Row(children: [
              const Icon(Icons.smartphone, color: C.lime),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${payee.network} ${payee.phone}', style: const TextStyle(fontWeight: FontWeight.w800)), Text(payee.name, style: _mute)])),
              const Text('Change', style: TextStyle(color: C.lime, fontWeight: FontWeight.w800)),
            ]),
          ),
        ],
        _head('History'),
        if (w.history.isEmpty) const Text('What you earn and withdraw is listed here.', style: _mute),
        for (final l in w.history) LedgerRow(l),
      ]),
    );
  }

  Widget _head(String t) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text(t, style: display(16)));

  Widget _offer(BuildContext context, AppStore s, ShareOffer o) {
    Future<void> answer(bool yes) async {
      if (!yes && o.state == 'accepted' && !await confirm(context, 'Give up your part?', 'You will no longer earn from “${o.release}”.', ok: 'Give it up')) return;
      try {
        await s.answerShare(o.id, yes);
      } catch (e) {
        if (context.mounted) toast(context, problem(e), bad: true);
      }
    }

    return Panel(
      margin: const EdgeInsets.only(top: 12), border: o.state == 'offered' ? C.lime : C.line,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${o.pct}% of “${o.release}”', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        Text('${o.state == 'offered' ? 'Offered by' : 'With'} ${o.artist}, as ${o.role}', style: _mute),
        if (o.state == 'offered') Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(children: [
            Expanded(child: FilledButton(onPressed: () => answer(true), child: const Text('Accept'))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton(onPressed: () => answer(false), child: const Text('Decline'))),
          ]),
        ) else TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => answer(false), child: const Text('Give up this part', style: TextStyle(color: C.mute))),
      ]),
    );
  }

  Future<void> _payee(BuildContext context, AppStore s) => payeeSheet(context,
      title: 'Your mobile money number', intro: 'We send your withdrawals here. It must be in your own name.', button: 'Save', start: s.wallet?.payee, onSave: s.savePayee);

  Future<void> _withdraw(BuildContext context, AppStore s, Wallet w) async {
    final c = TextEditingController(text: '${w.available}');
    final done = await formSheet(context,
        title: 'Withdraw', intro: 'To ${w.payee!.network} ${w.payee!.phone}, ${w.payee!.name}. You have ${s.money(w.available)}.', button: 'Withdraw',
        fields: (set) {
          final amount = int.tryParse(c.text) ?? 0, fee = s.prices.withdrawFee(amount);
          return [
            TextField(controller: c, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)], onChanged: (_) => set(() {}), decoration: const InputDecoration(labelText: 'Amount, FCFA')),
            const SizedBox(height: 14),
            if (amount >= s.prices.minWithdrawal) ...[Row2('Fee', s.money(fee)), Row2('You receive', s.money(amount - fee), bold: true)]
            else Text('The smallest withdrawal is ${s.money(s.prices.minWithdrawal)}.', style: _mute),
          ];
        },
        onSave: () async {
          await s.withdraw(int.tryParse(c.text) ?? 0);
          return null;
        });
    if (done && context.mounted) toast(context, 'Asked. We send it by hand, usually within a day.');
  }
}

class LedgerRow extends ConsumerWidget {
  const LedgerRow(this.l, {super.key});
  final LedgerEntry l;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
        contentPadding: EdgeInsets.zero, dense: true,
        title: Text(l.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(ago(l.t), style: const TextStyle(color: C.mute)),
        trailing: Text('${l.amt >= 0 ? '+' : ''}${ref.read(storeProvider).money(l.amt)}', style: TextStyle(fontWeight: FontWeight.w900, color: l.amt >= 0 ? C.lime : C.text)),
      );
}
