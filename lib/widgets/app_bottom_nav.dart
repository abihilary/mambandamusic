import 'dart:ui';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import 'mini_player.dart';

const appTabRoutes = ['/home', '/search', '/market', '/library', '/premium', '/studio'];

class AppBottomArea extends StatelessWidget {
  const AppBottomArea({super.key, required this.selectedIndex, required this.onDestinationSelected, this.showPlayer = true});
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool showPlayer;

  static int lastSelectedIndex = 0;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        if (showPlayer) const MiniPlayer(),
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
                selectedIndex: selectedIndex,
                onDestinationSelected: (index) {
                  lastSelectedIndex = index;
                  onDestinationSelected(index);
                },
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: C.limeInk), label: 'Home'),
                  NavigationDestination(icon: Icon(Icons.search), selectedIcon: Icon(Icons.search, color: C.limeInk), label: 'Search'),
                  NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront, color: C.limeInk), label: 'Market'),
                  NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music, color: C.limeInk), label: 'Library'),
                  NavigationDestination(icon: Icon(Icons.workspace_premium_outlined), selectedIcon: Icon(Icons.workspace_premium, color: C.limeInk), label: 'Premium'),
                  NavigationDestination(icon: Icon(Icons.graphic_eq), selectedIcon: Icon(Icons.graphic_eq, color: C.limeInk), label: 'Create'),
                ],
              ),
            ),
          ),
        ),
      ]);
}
