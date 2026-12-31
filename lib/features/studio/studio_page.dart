import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import 'analytics_page.dart';
import 'boost_page.dart';
import 'distribute_page.dart';
import 'events_page.dart';
import 'overview_page.dart';
import 'releases_page.dart';
import 'wallet_page.dart';
import 'rights_page.dart';
import '../reels/create_reel_page.dart';

final studioTabProvider = StateProvider<String>((ref) => 'overview');

const _tabs = {
  'overview': 'Overview', 'reels': 'Create Reel', 'releases': 'Releases', 'distribute': 'Distribute', 'wallet': 'Wallet',
  'boost': 'Boost', 'events': 'Events', 'analytics': 'Analytics', 'rights': 'Rights',
};

class StudioPage extends ConsumerWidget {
  const StudioPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final tab = ref.watch(studioTabProvider);
    if (s.user?.role != 'artist') {
      return Scaffold(
        body: SafeArea(
          child: Empty(Icons.graphic_eq, 'Mambanda Studio', 'Release music to every store, boost your albums, sell tickets and get paid in FCFA.',
              action: 'Become an artist', onAction: () { final u = s.user!; s.signIn(AppUser(u.name, u.phone, 'artist')); }),
        ),
      );
    }
    final body = switch (tab) {
      'releases' => const ReleasesPage(),
      'distribute' => const DistributePage(),
      'wallet' => const WalletPage(),
      'boost' => const BoostPage(),
      'events' => const EventsPage(),
      'analytics' => const AnalyticsPage(),
      'rights' => const RightsPage(),
      'reels' => const CreateReelPage(),
      _ => const OverviewPage(),
    };
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
            child: Row(children: [
              Expanded(child: Text('Studio', style: display(24))),
              IconButton(onPressed: () => context.push('/profile'), icon: CoverArt('av${s.user!.name}', size: 32, round: true)),
            ]),
          ),
          _StudioTabs(items: _tabs, value: tab, onChanged: (v) => ref.read(studioTabProvider.notifier).state = v),
          const SizedBox(height: 6),
          Expanded(child: body),
        ]),
      ),
    );
  }
}

class _StudioTabs extends StatelessWidget {
  const _StudioTabs({required this.items, required this.value, required this.onChanged});
  final Map<String, String> items;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 45,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 20),
          itemBuilder: (_, index) {
            final entry = items.entries.elementAt(index);
            final active = entry.key == value;
            return InkWell(
              onTap: () => onChanged(entry.key),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: TextStyle(color: active ? C.text : C.mute, fontWeight: active ? FontWeight.w900 : FontWeight.w700, fontSize: 12),
                    child: Text(entry.value),
                  ),
                  const SizedBox(height: 8),
                  AnimatedContainer(duration: const Duration(milliseconds: 180), curve: Curves.easeOut, width: active ? 22 : 4, height: 2, decoration: BoxDecoration(color: active ? C.lime : Colors.transparent, borderRadius: BorderRadius.circular(4))),
                ]),
              ),
            );
          },
        ),
      );
}
