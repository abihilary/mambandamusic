import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/sheets.dart';
import '../../state/player_service.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final u = s.user;
    if (u == null) return const SizedBox.shrink();
    final premium = s.prices.option(s.premiumTier);
    Widget sw(String k, String title, String sub) => SwitchListTile(
          value: s.set[k] ?? false, onChanged: (_) => s.toggleSet(k), activeThumbColor: C.lime,
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(sub, style: const TextStyle(color: C.mute, fontSize: 12)),
        );
    return Scaffold(
      extendBody: true,
      appBar: AppBar(title: Text('Profile and settings', style: display(17))),
      body: ListView(padding: const EdgeInsets.only(bottom: 112), children: [
        ListTile(
          leading: CoverArt('av${u.name}', size: 56, round: true),
          title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          subtitle: Text('${u.phone.isEmpty ? 'Guest' : '+237 ${u.phone}'} - ${u.role == 'artist' ? 'Artist' : 'Listener'}'),
        ),
        const SectionHead('Plan'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(child: _plan('Free', '0 FCFA', ['Ad every 3rd song', 'Up to 128 kbps', 'Artists earn 1 FCFA a stream'], !s.prem)),
            const SizedBox(width: 12),
            Expanded(child: _plan(s.prem ? premium.name : 'Premium', '${s.money(s.prem ? premium.price : s.prices.premium.first.price)} / month', ['No ads', 'Up to 320 kbps', 'Artists earn 3 FCFA a stream'], s.prem)),
          ]),
        ),
        if (!s.prem) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: FilledButton(onPressed: () => context.go('/premium'), child: const Text('Explore Premium plans'))),
        const SectionHead('Playback'),
        ListTile(title: const Text('Streaming quality', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${s.kbps} kbps now'), trailing: const Icon(Icons.chevron_right), onTap: () => showQuality(context, ref)),
        sw('autoplay', 'Autoplay similar songs', 'Keep the music going when your queue ends'),
        sw('saver', 'Data saver', 'Streams at 64 kbps to save mobile data'),
        sw('normalize', 'Same volume for all songs', 'Smooths loud and quiet tracks'),
        const SectionHead('Money'),
        ListTile(title: const Text('Currency', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(s.cur == 'XAF' ? 'FCFA (XAF)' : 'US dollars'), trailing: TextButton(onPressed: s.toggleCur, child: Text(s.cur == 'XAF' ? 'Show in USD' : 'Show in FCFA'))),
        const SectionHead('Notifications'),
        sw('nNew', 'New releases', 'From artists you follow'),
        sw('nTix', 'Ticket reminders', 'The day before your show'),
        sw('nSms', 'SMS receipts', 'Payment confirmations by text'),
        const SectionHead('Privacy'),
        sw('priv', 'Private listening', 'Hide what you play from followers'),
        const SectionHead('Account'),
        if (u.role != 'artist') ListTile(leading: const Icon(Icons.mic, color: C.lime), title: const Text('Become an artist', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: const Text('Open the Studio to distribute, boost and get paid'), onTap: () { s.signIn(AppUser(u.name, u.phone, 'artist')); toast(context, 'Studio unlocked'); }),
        ListTile(leading: const Icon(Icons.logout, color: C.bad), title: const Text('Sign out', style: TextStyle(color: C.bad, fontWeight: FontWeight.w800)), onTap: () async { await ref.read(playerProvider).close(); await s.signOut(); }),
      ]),
      bottomNavigationBar: AppBottomArea(selectedIndex: AppBottomArea.lastSelectedIndex, onDestinationSelected: (i) => context.go(appTabRoutes[i])),
    );
  }

  Widget _plan(String n, String p, List<String> f, bool on) => Panel(
        color: on ? C.lime.withAlpha(22) : C.s1, border: on ? C.lime : C.line,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Text(n, style: display(15)), const Spacer(), if (on) const Pill('Current', color: C.lime)]),
          const SizedBox(height: 4),
          Text(p, style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 12)),
          const SizedBox(height: 8),
          for (final x in f) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('- $x', style: const TextStyle(color: C.mute, fontSize: 12))),
        ]),
      );
}
