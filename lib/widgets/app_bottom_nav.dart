import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme.dart';
import '../state/store.dart';
import 'mini_player.dart';

/// In the order of the router's branches.
const _tabs = [
  ('/home', 'Home', Icons.home_outlined, Icons.home),
  ('/search', 'Search', Icons.search, Icons.search),
  ('/market', 'Market', Icons.storefront_outlined, Icons.storefront),
  ('/library', 'Library', Icons.library_music_outlined, Icons.library_music),
  ('/premium', 'Premium', Icons.workspace_premium_outlined, Icons.workspace_premium),
  ('/studio', 'Create', Icons.graphic_eq, Icons.graphic_eq),
];

/// The player and the tabs. A page above the tabs leaves [shell] out and shows
/// the tab it was opened from. Where no music is sold, Market holds only shows
/// and Premium has no tab.
class AppBottomArea extends ConsumerWidget {
  const AppBottomArea({super.key, this.shell});
  final StatefulNavigationShell? shell;
  static int _last = 0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(storeProvider.select((s) => s.sellsMusic)), shell = this.shell;
    final shown = [for (var i = 0; i < _tabs.length; i++) if (music || _tabs[i].$1 != '/premium') i];
    if (shell != null) _last = shell.currentIndex;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const MiniPlayer(),
      ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: C.bg.withAlpha(96),
              border: Border(top: BorderSide(color: C.text.withAlpha(18))),
            ),
            child: NavigationBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              indicatorColor: C.lime.withAlpha(220),
              height: 68,
              selectedIndex: max(0, shown.indexOf(_last)),
              onDestinationSelected: (n) {
                final i = shown[n];
                shell == null ? context.go(_tabs[i].$1) : shell.goBranch(i, initialLocation: i == shell.currentIndex);
              },
              destinations: [
                for (final (path, label, icon, active) in shown.map((i) => _tabs[i]))
                  if (path == '/market' && !music)
                    const NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number, color: C.limeInk), label: 'Shows')
                  else
                    NavigationDestination(icon: Icon(icon), selectedIcon: Icon(active, color: C.limeInk), label: label),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}
