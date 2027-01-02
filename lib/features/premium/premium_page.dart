import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/forms.dart';
import '../../widgets/sheets.dart';
import 'plan_section.dart';

class PremiumPage extends ConsumerWidget {
  const PremiumPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 132),
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 14), child: Text('Premium', style: display(22))),
            const _PremiumHero(),
            if (s.prem) const Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 0), child: PlanSection()),
            Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 10), child: Text('Plans', style: display(18))),
            for (final option in s.prices.premium)
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: _plan(context, s, option)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Panel(
                pad: 0,
                child: Column(children: [
                  const _FeatureRow(icon: Icons.download_outlined, title: 'Keep any song on your phone', subtitle: 'It plays with no connection, for as long as Premium runs.'),
                  const Divider(height: 1, indent: 58),
                  _FeatureRow(icon: Icons.favorite_border, title: 'Your listening pays artists', subtitle: '${pct(s.prices.streamSharePct)} of what Premium brings in is shared between artists, by plays.'),
                  const Divider(height: 1, indent: 58),
                  const _FeatureRow(icon: Icons.event_repeat, title: 'Nothing renews by itself', subtitle: 'You pay for 30 days with MTN MoMo or Orange Money, and again only if you choose to.'),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _plan(BuildContext context, AppStore s, PremiumOption o) {
    final mine = s.prem && s.premium!.mine, same = mine && s.premium!.tier == o.id;
    final student = o.id == 'student' && !s.demo ? s.student?.state ?? 'none' : 'approved';
    final guest = s.user?.guest ?? true;
    void buy() {
      final why = s.addPlan(o.id);
      why == null ? showCart(context) : toast(context, why, bad: true);
    }

    final (String words, VoidCallback? tap) = mine && !same
        ? ('You have another plan', null)
        : switch (student) {
            'approved' => (same ? 'Add 30 days' : 'Choose ${o.name}', buy),
            'waiting' => ('We are checking your school', null),
            _ => ('Ask for the student price', guest ? s.leaveGuest : () => _askStudent(context, s)),
          };
    return Panel(
      pad: 20,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(o.name, style: display(20, color: C.lime)),
        const SizedBox(height: 4),
        Text('${s.money(o.price)} for 30 days', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(o.accounts, style: const TextStyle(color: C.mute)),
        if (student == 'declined') Padding(padding: const EdgeInsets.only(top: 8), child: Text('Not approved: ${s.student!.note}', style: const TextStyle(color: C.warn))),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: tap, child: Text(words, textAlign: TextAlign.center))),
      ]),
    );
  }

  Future<void> _askStudent(BuildContext context, AppStore s) async {
    final school = TextEditingController(), number = TextEditingController();
    final sent = await formSheet(context,
        title: 'Student price', intro: 'We check with your school, then you can buy it. It holds for a year.', button: 'Send',
        fields: (_) => [
              TextField(controller: school, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'School or university', counterText: '')),
              const SizedBox(height: 14),
              TextField(controller: number, maxLength: 60, decoration: const InputDecoration(labelText: 'Student number', counterText: '')),
            ],
        onSave: () async {
          if (school.text.trim().isEmpty || number.text.trim().isEmpty) return 'Fill in both.';
          await s.askStudent(school.text.trim(), number.text.trim());
          return null;
        });
    if (sent && context.mounted) toast(context, 'Sent. We will check it.');
  }
}

class _PremiumHero extends StatelessWidget {
  const _PremiumHero();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 300,
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: C.s1),
              Positioned(top: -38, right: -18, child: Transform.rotate(angle: .20, child: const CoverArt('r3', size: 178, radius: 18))),
              Positioned(top: 18, right: 105, child: Transform.rotate(angle: -.14, child: const CoverArt('r5', size: 142, radius: 16))),
              Positioned(top: 98, right: -24, child: Transform.rotate(angle: -.24, child: const CoverArt('r1', size: 132, radius: 16))),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x22000000), Color(0xBB000000), C.s1],
                    stops: [.1, .55, 1],
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your music, even with no connection', style: display(25)),
                  const SizedBox(height: 6),
                  const Text('Keep what you like on your phone and save your data.', style: TextStyle(color: C.mute)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: C.lime, size: 23),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(color: C.mute, fontSize: 12, height: 1.4)),
          ])),
        ]),
      );
}
