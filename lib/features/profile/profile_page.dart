import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_info.dart';
import '../../core/theme.dart';
import '../../data/server.dart';
import '../../state/store.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/sheets.dart';
import '../library/tickets_tab.dart' show enterCode;
import '../premium/plan_section.dart';
import 'account_section.dart';
import 'orders_page.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider), u = s.user;
    if (u == null) return const SizedBox.shrink();
    Widget row(IconData icon, String title, VoidCallback onTap, {String? sub}) => ListTile(
          leading: Icon(icon, color: C.lime), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: sub == null ? null : Text(sub), onTap: onTap,
        );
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
          subtitle: Text(u.guest ? 'Nothing is saved until you sign in' : u.email),
        ),
        if (s.prem) const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 0), child: PlanSection()),
        if (!u.guest) ...[
          const SectionHead('What you bought'),
          if (s.sellsMusic && !s.prem) row(Icons.workspace_premium_outlined, 'See Premium plans', () => context.go('/premium')),
          row(Icons.receipt_long_outlined, 'Your orders', () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OrdersPage()))),
          row(Icons.keyboard_outlined, 'Enter a code', () => enterCode(context, s), sub: 'A ticket from a friend, a place in a Premium plan, or a door to work at'),
        ],
        if (s.demo) ...[
          const SectionHead('Demo settings'),
          ListTile(title: const Text('Streaming quality', style: TextStyle(fontWeight: FontWeight.w700)), trailing: const Icon(Icons.chevron_right), onTap: () => showQuality(context, ref)),
          sw('autoplay', 'Autoplay similar songs', 'Keep the music going when your queue ends'),
          sw('saver', 'Data saver', 'Streams at 64 kbps to save mobile data'),
          sw('normalize', 'Same volume for all songs', 'Smooths loud and quiet tracks'),
          sw('nNew', 'New releases', 'From artists you follow'),
          sw('nTix', 'Ticket reminders', 'The day before your show'),
          sw('priv', 'Private listening', 'Hide what you play from followers'),
          ListTile(title: const Text('Currency', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(s.cur == 'XAF' ? 'FCFA (XAF)' : 'US dollars'), trailing: TextButton(onPressed: s.toggleCur, child: Text(s.cur == 'XAF' ? 'Show in USD' : 'Show in FCFA'))),
        ],
        const SectionHead('Account'),
        const AccountSection(),
        const SectionHead('About'),
        row(Icons.mail_outline, 'Get help', () => openPage(context, 'mailto:$supportEmail?subject=${Uri.encodeComponent('Mambanda Music $appVersion')}'), sub: supportEmail),
        row(Icons.lock_outline, 'Privacy', () => openPage(context, '${Server.site}/privacy')),
        row(Icons.description_outlined, 'Terms', () => openPage(context, '${Server.site}/terms')),
        row(Icons.copyright_outlined, 'Open-source licences', () => showLicensePage(context: context, applicationName: 'Mambanda Music', applicationVersion: appVersion)),
        const Padding(padding: EdgeInsets.fromLTRB(16, 10, 16, 20), child: Text('Version $appVersion', style: TextStyle(color: C.dim, fontSize: 13))),
      ]),
      bottomNavigationBar: const AppBottomArea(),
    );
  }
}
