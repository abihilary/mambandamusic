import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../data/problem.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../studio/artist_form.dart';

/// Name, artist profile, sign-out and account deletion.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  static const _bold = TextStyle(fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    if (s.user?.guest ?? true) {
      return ListTile(
        leading: const Icon(Icons.login, color: C.lime), title: const Text('Sign in or create an account', style: _bold),
        subtitle: const Text('Keep your likes and playlists on every phone you use'), onTap: s.leaveGuest,
      );
    }
    final p = s.profile;
    return Column(children: [
      ListTile(leading: const Icon(Icons.badge_outlined, color: C.lime), title: const Text('Change your name', style: _bold), onTap: () => _rename(context, s)),
      if (p == null || p.state == 'declined')
        ListTile(leading: const Icon(Icons.mic, color: C.lime), title: Text(p == null ? 'Become an artist' : 'Artist request not approved', style: _bold), subtitle: Text(p?.note ?? 'Set up an artist profile in the Studio'), onTap: () => context.go('/studio'))
      else if (p.state != 'suspended')
        ListTile(
          leading: const Icon(Icons.mic, color: C.lime), title: const Text('Edit artist profile', style: _bold), subtitle: Text(p.state == 'pending' ? '${p.name}, waiting for approval' : p.name),
          onTap: () => sheet(context, (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [Text('Artist profile', style: display(18)), const SizedBox(height: 16), ArtistForm(button: 'Save', done: 'Artist profile saved', onDone: () => Navigator.pop(ctx))])),
        ),
      ListTile(leading: const Icon(Icons.logout, color: C.mute), title: const Text('Sign out', style: _bold), onTap: () async { await ref.read(playerProvider).close(); await s.signOut(); }),
      ListTile(leading: const Icon(Icons.delete_outline, color: C.bad), title: const Text('Delete account', style: TextStyle(color: C.bad, fontWeight: FontWeight.w800)), onTap: () => _delete(context, ref, s)),
    ]);
  }

  void _rename(BuildContext context, AppStore s) {
    final c = TextEditingController(text: s.user!.name);
    String? error;
    var busy = false;
    sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
          Text('Your name', style: display(18)),
          const SizedBox(height: 16),
          TextField(controller: c, autofocus: true, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name', counterText: '')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : () async {
              if (c.text.trim().isEmpty) return set(() => error = 'Enter your name.');
              set(() { busy = true; error = null; });
              try {
                await s.rename(c.text.trim());
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (ctx.mounted) set(() { busy = false; error = problem(e); });
              }
            },
            child: const Text('Save'),
          ),
        ])));
  }

  void _delete(BuildContext context, WidgetRef ref, AppStore s) {
    Future<void> music(BuildContext ctx) async {
      final sure = await confirm(ctx, 'Delete your Music data?', 'Your likes, follows and playlists are deleted for good${s.profile == null ? '' : ', and your artist profile and music are removed from the app, with anything left in your wallet below ${s.money(s.prices.minWithdrawal)}'}. Songs, Premium and tickets you bought are lost too. This cannot be undone.', ok: 'Delete');
      if (!sure) return;
      try {
        await ref.read(playerProvider).close();
        await s.deleteMusicData();
      } catch (e) {
        if (ctx.mounted) toast(ctx, problem(e), bad: true);
      }
    }

    Future<void> everything(BuildContext ctx) async {
      final sure = await confirm(ctx, 'Delete your whole Mambanda account?', 'This covers Mambanda Music and Mambanda Market. We will email ${s.user!.email} a link, and nothing is deleted until you open it.', ok: 'Email me the link');
      if (!sure) return;
      try {
        await s.requestAccountDeletion();
        if (ctx.mounted) { Navigator.pop(ctx); toast(context, 'Check ${s.user!.email} for the link.'); }
      } catch (e) {
        if (ctx.mounted) toast(ctx, problem(e), bad: true);
      }
    }

    sheet(context, (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
          Text('Delete account', style: display(18)),
          const SizedBox(height: 16),
          Panel(border: C.line, onTap: () => music(ctx), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Delete my Music data', style: _bold), SizedBox(height: 4),
            Text('Removes your library and artist profile. Your Mambanda Market account stays.', style: TextStyle(color: C.mute)),
          ])),
          const SizedBox(height: 10),
          Panel(border: C.line, onTap: () => everything(ctx), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Delete my whole Mambanda account', style: _bold), SizedBox(height: 4),
            Text('Removes your account in both Music and Market.', style: TextStyle(color: C.mute)),
          ])),
        ]));
  }
}
