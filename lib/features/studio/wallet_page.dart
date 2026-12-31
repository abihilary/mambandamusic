import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final src = {'streams': 'Streams', 'sales': 'Music sales', 'tickets': 'Tickets', 'tips': 'Tips'};
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      Panel(
        color: C.lime, border: C.lime,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Available to withdraw', style: TextStyle(color: C.limeInk, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(s.money(s.avail), style: display(30, color: C.limeInk)),
          const SizedBox(height: 4),
          Text('${s.money(s.pending)} still clearing. Sales clear after 24 hours.', style: TextStyle(color: C.limeInk.withAlpha(190), fontSize: 12)),
          const SizedBox(height: 14),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.limeInk, foregroundColor: C.lime), onPressed: () => s.methods.isEmpty ? _addMethod(context, s) : _withdraw(context, s), child: const Text('Withdraw')),
        ]),
      ),
      const SizedBox(height: 16),
      Text('Where it comes from', style: display(16)),
      const SizedBox(height: 8),
      for (final e in src.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700)), Text(s.money(s.earn[e.key]!), style: const TextStyle(fontWeight: FontWeight.w900))]),
            const SizedBox(height: 6),
            Meter(s.totalEarn == 0 ? 0 : s.earn[e.key]! / s.totalEarn),
          ]),
        ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: Text('Payout methods', style: display(16))),
        TextButton(onPressed: () => _addMethod(context, s), child: const Text('Add', style: TextStyle(color: C.lime, fontWeight: FontWeight.w900))),
      ]),
      for (final m in s.methods)
        Panel(
          margin: const EdgeInsets.only(bottom: 8), pad: 12,
          child: Row(children: [
            Icon(m.type == 'Bank' ? Icons.account_balance : Icons.smartphone, color: C.lime),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${m.type}  ${m.num}', style: const TextStyle(fontWeight: FontWeight.w800)), Text(m.name, style: const TextStyle(color: C.mute, fontSize: 12))])),
            if (m.def) const Pill('Default', color: C.lime) else PopupMenuButton<String>(
              onSelected: (v) => v == 'def' ? s.setDefaultMethod(m) : s.removeMethod(m),
              itemBuilder: (_) => const [PopupMenuItem(value: 'def', child: Text('Make default')), PopupMenuItem(value: 'rm', child: Text('Remove'))],
            ),
          ]),
        ),
      const SizedBox(height: 6),
      Panel(pad: 12, child: Row(children: [const Icon(Icons.verified_user, color: C.lime), const SizedBox(width: 12), Expanded(child: Text('Identity check: ${s.kyc}. You can withdraw up to ${s.money(s.prices.monthlyWithdrawal)} a month.', style: const TextStyle(fontWeight: FontWeight.w700)))])),
      const SizedBox(height: 18),
      Text('History', style: display(16)),
      const SizedBox(height: 6),
      for (final l in s.ledger)
        ListTile(
          contentPadding: EdgeInsets.zero, dense: true,
          title: Text(l.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(ago(l.t), style: const TextStyle(color: C.dim)),
          trailing: Text('${l.amt >= 0 ? '+' : ''}${s.money(l.amt)}', style: TextStyle(fontWeight: FontWeight.w900, color: l.amt >= 0 ? C.lime : C.text)),
        ),
    ]);
  }

  void _withdraw(BuildContext context, AppStore s) {
    final c = TextEditingController();
    var m = s.methods.firstWhere((x) => x.def, orElse: () => s.methods.first);
    String? err;
    sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
          final amt = int.tryParse(c.text) ?? 0;
          return SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
              Text('Withdraw', style: display(18)),
              const SizedBox(height: 4),
              Text('Available ${s.money(s.avail)}. Minimum ${s.money(s.prices.minWithdrawal)}.', style: const TextStyle(color: C.mute)),
              const SizedBox(height: 14),
              field('Amount in FCFA', c, hint: '10000', type: TextInputType.number, onChanged: (_) => set(() {})),
              DropdownButtonFormField<PayoutMethod>(
                initialValue: m, dropdownColor: C.s2, decoration: const InputDecoration(labelText: 'Send to'),
                items: [for (final x in s.methods) DropdownMenuItem(value: x, child: Text('${x.type} ${x.num}'))],
                onChanged: (v) => set(() => m = v!),
              ),
              const SizedBox(height: 14),
              if (amt >= s.prices.minWithdrawal) ...[Row2('Fee', s.money(s.withdrawFee(amt, m))), Row2('You receive', s.money(amt - s.withdrawFee(amt, m)), bold: true)],
              if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
              const SizedBox(height: 14),
              FilledButton(onPressed: () { final e = s.withdraw(amt, m); if (e != null) { set(() => err = e); } else { Navigator.pop(ctx); toast(context, 'Withdrawal sent to ${m.type}'); } }, child: const Text('Withdraw')),
            ]),
          );
        }));
  }

  void _addMethod(BuildContext context, AppStore s) {
    final c = TextEditingController();
    var type = 'MTN MoMo';
    String? err;
    sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
            Text('Add payout method', style: display(18)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [for (final t in ['MTN MoMo', 'Orange Money', 'Bank']) ChoiceChip(label: Text(t), selected: type == t, onSelected: (_) => set(() => type = t))]),
            const SizedBox(height: 14),
            field(type == 'Bank' ? 'Account number' : 'Phone number', c, type: TextInputType.phone, prefix: type == 'Bank' ? null : '+237  '),
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: const TextStyle(color: C.bad))),
            FilledButton(
              onPressed: () {
                final ok = type == 'Bank' ? c.text.length >= 8 : validPhone(c.text, type);
                if (!ok) { set(() => err = type == 'Bank' ? 'Enter the full account number.' : 'Enter a valid $type number.'); return; }
                final v = c.text.replaceAll(' ', '');
                s.addMethod(PayoutMethod('m${DateTime.now().millisecondsSinceEpoch}', type, '${v.substring(0, 3)} *** ${v.substring(v.length - 3)}', s.user?.name ?? 'Account holder'));
                Navigator.pop(ctx);
              },
              child: const Text('Save method'),
            ),
          ]),
        )));
  }
}
