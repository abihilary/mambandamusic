import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';

/// Mambanda Boost: promote an album, song or show with a paid campaign.
class BoostPage extends ConsumerWidget {
  const BoostPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final running = s.campaigns.where((c) => c.status == 'Running').length;
    final impr = s.campaigns.fold(0, (a, c) => a + c.impr);
    final conv = s.campaigns.fold(0, (a, c) => a + c.conv);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      Panel(
        color: C.lime, border: C.lime,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Mambanda Boost', style: display(20, color: C.limeInk)),
          const SizedBox(height: 6),
          Text('Put your album or show in front of fans on Mambanda, Instagram, TikTok and YouTube. Pay only the budget you set.', style: TextStyle(color: C.limeInk.withAlpha(220), height: 1.4)),
          const SizedBox(height: 12),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.limeInk, foregroundColor: C.lime), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CampaignBuilder())), child: const Text('New campaign')),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: Kpi('Running', '$running')), const SizedBox(width: 10),
        Expanded(child: Kpi('Seen', compact(impr))), const SizedBox(width: 10),
        Expanded(child: Kpi('Results', '$conv')),
      ]),
      const SizedBox(height: 18),
      Text('Quick boost', style: display(16)),
      const SizedBox(height: 8),
      SizedBox(
        height: 160,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final r in s.mine.where((r) => r.status == 'Live'))
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CampaignBuilder(target: r.id, goal: 'Streams'))),
                child: SizedBox(width: 110, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [CoverArt(r.id, size: 110, path: r.coverPath), const SizedBox(height: 6), Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)), const Text('Boost this', style: TextStyle(color: C.lime, fontSize: 12, fontWeight: FontWeight.w800))])),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 14),
      Text('Your campaigns', style: display(16)),
      const SizedBox(height: 8),
      if (s.campaigns.isEmpty) const Empty(Icons.rocket_launch_outlined, 'No campaigns yet', 'Start one to reach new fans.'),
      for (final c in s.campaigns) _card(context, s, c),
    ]);
  }

  Widget _card(BuildContext context, AppStore s, Campaign c) {
    final ctr = c.impr == 0 ? 0.0 : c.clicks / c.impr * 100;
    return Panel(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))), StatusText(c.status)]),
        Text('${c.goal} - ${c.place.length} placements - ${c.days} days', style: const TextStyle(color: C.mute, fontSize: 12)),
        const SizedBox(height: 10),
        Meter(c.budget == 0 ? 0 : c.spent / c.budget),
        const SizedBox(height: 6),
        Text('${s.money(c.spent)} of ${s.money(c.budget)} spent', style: const TextStyle(color: C.mute, fontSize: 12)),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _m('Seen', compact(c.impr)), _m('Clicks', fmtN(c.clicks)), _m('CTR', '${ctr.toStringAsFixed(1)}%'), _m('Results', fmtN(c.conv)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text(c.link, style: const TextStyle(color: C.lime, fontSize: 12, fontWeight: FontWeight.w700))),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () { Clipboard.setData(ClipboardData(text: 'https://${c.link}')); toast(context, 'Link copied'); }, icon: const Icon(Icons.copy, size: 18, color: C.mute)),
        ]),
        if (c.status != 'Ended') Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => s.toggleCampaign(c), child: Text(c.status == 'Running' ? 'Pause' : 'Resume'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(onPressed: () async { if (await confirm(context, 'End campaign', 'Unspent budget returns to your wallet.', ok: 'End')) { final b = s.endCampaign(c); if (context.mounted) toast(context, b > 0 ? '${s.money(b)} returned to your wallet' : 'Campaign ended'); } }, child: const Text('End'))),
        ]),
      ]),
    );
  }

  Widget _m(String k, String v) => Column(children: [Text(v, style: display(15)), Text(k, style: const TextStyle(color: C.mute, fontSize: 11))]);
}

class CampaignBuilder extends ConsumerStatefulWidget {
  const CampaignBuilder({super.key, this.target, this.goal});
  final String? target, goal;
  @override
  ConsumerState<CampaignBuilder> createState() => _CampaignBuilderState();
}

class _CampaignBuilderState extends ConsumerState<CampaignBuilder> {
  int step = 0;
  late String goal = widget.goal ?? 'Streams';
  String? target;
  final place = <String>{'home', 'audio'};
  double budget = 10000, days = 7;
  bool fromWallet = true;
  final name = TextEditingController();
  String? err;
  static const goals = {'Streams': 'Get more plays on an album or song', 'Sales': 'Sell more songs and albums', 'Tickets': 'Fill a show', 'Followers': 'Grow your fan base'};

  @override
  void initState() {
    super.initState();
    target = widget.target;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final isEvent = goal == 'Tickets';
    final opts = isEvent ? s.shows.map((e) => (e.id, e.title)).toList() : s.mine.where((r) => r.status == 'Live').map((r) => (r.id, r.title)).toList();
    if (target == null || !opts.any((o) => o.$1 == target)) target = opts.isEmpty ? null : opts.first.$1;
    final est = s.estimate(place.toList(), budget.round(), goal);
    return Scaffold(
      appBar: AppBar(title: Text('New campaign', style: display(17)), bottom: PreferredSize(preferredSize: const Size.fromHeight(6), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Meter((step + 1) / 3)))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (step == 0) ...[
          Text('What do you want?', style: display(18)),
          const SizedBox(height: 12),
          for (final g in goals.entries) Panel(margin: const EdgeInsets.only(bottom: 8), color: goal == g.key ? C.lime.withAlpha(22) : C.s1, border: goal == g.key ? C.lime : C.line, onTap: () => setState(() => goal = g.key), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(g.key, style: const TextStyle(fontWeight: FontWeight.w900)), Text(g.value, style: const TextStyle(color: C.mute, fontSize: 13))])), if (goal == g.key) const Icon(Icons.check_circle, color: C.lime)])),
          const SizedBox(height: 10),
          if (goal != 'Followers') DropdownButtonFormField<String>(
            initialValue: target, dropdownColor: C.s2, decoration: InputDecoration(labelText: isEvent ? 'Which show' : 'Which release'),
            items: [for (final o in opts) DropdownMenuItem(value: o.$1, child: Text(o.$2))], onChanged: (v) => setState(() => target = v),
          ),
          if (goal != 'Followers' && opts.isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(isEvent ? 'Create a show in Events first.' : 'Publish a release first.', style: const TextStyle(color: C.warn))),
        ],
        if (step == 1) ...[
          Text('Where should it show?', style: display(18)),
          const SizedBox(height: 12),
          for (final p in kPlacements) Panel(
            margin: const EdgeInsets.only(bottom: 8), pad: 12, color: place.contains(p.key) ? C.lime.withAlpha(22) : C.s1, border: place.contains(p.key) ? C.lime : C.line,
            onTap: () => setState(() => place.contains(p.key) ? place.remove(p.key) : place.add(p.key)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: const TextStyle(fontWeight: FontWeight.w900)), Text(p.note, style: const TextStyle(color: C.mute, fontSize: 12)), if (p.external) const Text('We run this for you', style: TextStyle(color: C.warn, fontSize: 11))])),
              Text(p.flat > 0 ? s.money(p.flat) : '${s.money(p.cpm)} per 1,000', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              Checkbox(value: place.contains(p.key), onChanged: (_) => setState(() => place.contains(p.key) ? place.remove(p.key) : place.add(p.key)), activeColor: C.lime, checkColor: C.limeInk),
            ]),
          ),
        ],
        if (step == 2) ...[
          Text('Budget and time', style: display(18)),
          const SizedBox(height: 12),
          field('Campaign name', name, hint: '${goal == 'Tickets' ? 'Show' : 'Album'} push'),
          Text('Budget, ${s.money(budget.round())}', style: const TextStyle(fontWeight: FontWeight.w800)),
          Slider(value: budget, min: 5000, max: 200000, divisions: 39, activeColor: C.lime, onChanged: (v) => setState(() => budget = v)),
          Text('Run for ${days.round()} days', style: const TextStyle(fontWeight: FontWeight.w800)),
          Slider(value: days, min: 3, max: 30, divisions: 27, activeColor: C.lime, onChanged: (v) => setState(() => days = v)),
          const SizedBox(height: 8),
          Panel(color: C.s2, child: Column(children: [
            Row2('People reached', '~${compact(est.impr)}'),
            Row2('Clicks', '~${compact(est.clicks)}'),
            Row2(goal == 'Streams' ? 'Extra streams' : goal == 'Tickets' ? 'Tickets' : goal == 'Followers' ? 'New followers' : 'Sales', '~${compact(est.res)}'),
            if (est.flat > 0) Row2('Includes editor pitch', s.money(est.flat)),
          ])),
          const SizedBox(height: 14),
          const Text('Pay with', style: TextStyle(fontWeight: FontWeight.w800)),
          RadioGroup<bool>(groupValue: fromWallet, onChanged: (v) => setState(() => fromWallet = v!), child: Column(children: [
          RadioListTile<bool>(value: true, activeColor: C.lime, title: Text('Wallet, ${s.money(s.avail)} available')),
          const RadioListTile<bool>(value: false, activeColor: C.lime, title: Text('MTN MoMo, Orange Money or card')),
          ])),
          const Text('Estimates only. Real reach depends on the audience at the time.', style: TextStyle(color: C.dim, fontSize: 12)),
        ],
        if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
        const SizedBox(height: 22),
        Row(children: [
          if (step > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() { step--; err = null; }), child: const Text('Back'))),
          if (step > 0) const SizedBox(width: 12),
          Expanded(flex: 2, child: FilledButton(onPressed: () => _next(s), child: Text(step < 2 ? 'Next' : 'Launch, ${s.money(budget.round())}'))),
        ]),
      ]),
    );
  }

  Future<void> _next(AppStore s) async {
    if (step == 0 && goal != 'Followers' && target == null) { setState(() => err = isEventMsg()); return; }
    if (step == 1 && place.isEmpty) { setState(() => err = 'Pick at least one place.'); return; }
    if (step < 2) { setState(() { step++; err = null; }); return; }
    if (!fromWallet) {
      final ok = await showPay(context, amount: budget.round(), title: 'Campaign budget');
      if (!ok) return;
      s.ledgerAdd('Campaign budget top up (MoMo)', budget.round(), 'ads');
    }
    final c = Campaign(
      id: 'c${DateTime.now().millisecondsSinceEpoch}', name: name.text.trim().isEmpty ? '$goal campaign' : name.text.trim(), goal: goal, target: target ?? s.me.id,
      place: place.toList(), budget: budget.round(), days: days.round(), link: 'mamb.link/me/${(name.text.trim().isEmpty ? goal : name.text.trim()).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
    );
    final e = s.createCampaign(c, fromWallet: true);
    if (e != null) { setState(() => err = e); return; }
    if (mounted) { Navigator.pop(context); toast(context, 'Campaign is live'); }
  }

  String isEventMsg() => goal == 'Tickets' ? 'Create a show in Events first.' : 'Publish a release first.';
}

// ------------------------------------------------------------ the demo's pretend payment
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
