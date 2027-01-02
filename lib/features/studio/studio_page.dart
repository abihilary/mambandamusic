import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../state/store.dart';
import '../../widgets/cover.dart';
import 'analytics_page.dart';
import 'artist_form.dart';
import 'boost_page.dart';
import 'distribute_page.dart';
import 'overview_page.dart';
import 'releases_page.dart';
import 'shows_page.dart';
import 'wallet_page.dart';
import 'rights_page.dart';
import '../reels/create_reel_page.dart';

final studioTabProvider = StateProvider<String>((ref) => 'overview');

const _tabs = {'overview': 'Overview', 'releases': 'Releases', 'shows': 'Shows', 'wallet': 'Wallet', 'analytics': 'Analytics'};

/// Ideas that only the demo shows. Nothing stands behind them yet.
const _demoTabs = {'reels': 'Create Reel', 'distribute': 'Distribute', 'boost': 'Boost', 'rights': 'Rights'};

class StudioPage extends ConsumerWidget {
  const StudioPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final tabs = {..._tabs, if (s.demo) ..._demoTabs}, chosen = ref.watch(studioTabProvider), tab = tabs.containsKey(chosen) ? chosen : 'overview';
    if (!(s.profile?.state == 'approved' || s.profile?.state == 'pending')) return const Scaffold(body: SafeArea(child: StudioDoor()));
    final body = switch (tab) {
      'releases' => const ReleasesPage(),
      'distribute' => const DistributePage(),
      'wallet' => const WalletPage(),
      'boost' => const BoostPage(),
      'shows' => const ShowsPage(),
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
              IconButton(tooltip: 'Profile and settings', onPressed: () => context.push('/profile'), icon: CoverArt('av${s.user!.name}', size: 32, round: true)),
            ]),
          ),
          _StudioTabs(items: tabs, value: tab, onChanged: (v) {
            ref.read(studioTabProvider.notifier).state = v;
            if (v == 'wallet') s.loadWallet();
            if (v == 'shows') s.loadShows();
          }),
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
                    style: display(12, w: active ? FontWeight.w800 : FontWeight.w700, color: active ? C.text : C.mute),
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
