import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/sheets.dart';

class PremiumPage extends ConsumerWidget {
  const PremiumPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 132),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Row(children: [
                const Icon(Icons.workspace_premium, color: C.lime, size: 25),
                const SizedBox(width: 10),
                Expanded(child: Text('Premium', style: display(20))),
                Pill(store.prem ? 'ACTIVE' : 'LISTENER PLAN', color: C.lime),
              ]),
            ),
            const _PremiumHero(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Text('Example plans · demo pricing', style: display(18)),
            ),
            for (final option in premiumOptions)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: _PlanCard(
                  option: option,
                  price: store.money(option.price),
                  active: store.prem && store.premiumTier == option.id,
                  premiumActive: store.prem,
                  onChoose: () { store.addPlan(option.id); showCart(context); },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
              child: Text('Why join Premium?', style: display(18)),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Panel(
                pad: 0,
                child: Column(children: [
                  _FeatureRow(icon: Icons.volume_off_outlined, title: 'No ad breaks', subtitle: 'Stay with the music from one song to the next.'),
                  Divider(height: 1, indent: 58),
                  _FeatureRow(icon: Icons.graphic_eq, title: 'Clearer sound', subtitle: 'Choose audio quality up to 320 kbps.'),
                  Divider(height: 1, indent: 58),
                  _FeatureRow(icon: Icons.favorite_border, title: 'Support local artists', subtitle: 'Your listening helps artists earn from their streams.'),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text(
                'Your current plan: ${store.prem ? 'Mambanda Premium' : 'Free'}. Premium removes the free-tier ad breaks and unlocks the highest audio quality.',
                style: const TextStyle(color: C.dim, fontSize: 12, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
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
              Positioned(top: -38, right: -18, child: Transform.rotate(angle: .20, child: CoverArt('r3', size: 178, radius: 18))),
              Positioned(top: 18, right: 105, child: Transform.rotate(angle: -.14, child: CoverArt('r5', size: 142, radius: 16))),
              Positioned(top: 98, right: -24, child: Transform.rotate(angle: -.24, child: CoverArt('r1', size: 132, radius: 16))),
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
                  const Row(children: [Icon(Icons.workspace_premium, size: 20, color: C.lime), SizedBox(width: 7), Text('MAMBANDA PREMIUM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1))]),
                  const SizedBox(height: 12),
                  Text('Listen without limits.', style: display(25)),
                  const SizedBox(height: 6),
                  const Text('More music. No ad breaks. Better sound.', style: TextStyle(color: C.mute)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.option, required this.price, required this.active, required this.premiumActive, required this.onChoose});
  final PremiumOption option;
  final String price;
  final bool active, premiumActive;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) => Panel(
        pad: 20,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.workspace_premium, color: C.lime),
            const SizedBox(width: 8),
            Text('Mambanda Premium', style: display(15)),
            if (active) ...[const Spacer(), const Pill('ACTIVE', color: C.lime)],
          ]),
          const SizedBox(height: 16),
          Text(option.name, style: display(23, color: C.lime)),
          const SizedBox(height: 4),
          Text('$price / month', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider(height: 1)),
          _BenefitLine(option.accounts, icon: Icons.people_outline),
          const _BenefitLine('Ad-free listening', icon: Icons.volume_off_outlined),
          const _BenefitLine('High-quality audio up to 320 kbps', icon: Icons.graphic_eq),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: premiumActive ? null : onChoose,
              child: Text(active ? 'Current plan' : premiumActive ? 'Premium is active' : 'Choose ${option.name}'),
            ),
          ),
          const SizedBox(height: 8),
          const Center(child: Text('Sample monthly price for this proposal demo', style: TextStyle(color: C.mute, fontSize: 12))),
        ]),
      );
}

class _BenefitLine extends StatelessWidget {
  const _BenefitLine(this.label, {required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Icon(icon, size: 19, color: C.lime),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
        ]),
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
