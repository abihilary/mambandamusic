import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/theme.dart';
import 'features/auth/welcome_page.dart';
import 'features/detail/album_page.dart';
import 'features/detail/artist_page.dart';
import 'features/detail/event_page.dart';
import 'features/home/home_page.dart';
import 'features/library/library_page.dart';
import 'features/market/market_page.dart';
import 'features/profile/profile_page.dart';
import 'features/premium/premium_page.dart';
import 'features/search/search_page.dart';
import 'features/splash/splash_page.dart';
import 'features/shell/app_shell.dart';
import 'features/studio/studio_page.dart';
import 'state/store.dart';
import 'widgets/common.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(storeProvider.select((s) => (s.loggedIn, s.sessionReady)), (_, __) => refresh.value++);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (ctx, st) {
      final store = ref.read(storeProvider);
      final ok = store.loggedIn;
      if (!store.sessionReady && st.matchedLocation != '/splash') return '/splash';
      if (!store.sessionReady) return null;
      if (st.matchedLocation == '/splash') return ok ? '/home' : '/welcome';
      if (!ok && st.matchedLocation != '/welcome') return '/welcome';
      // Someone who signed up to make music starts with their artist profile.
      if (ok && st.matchedLocation == '/welcome') return store.wantsArtist && store.profile == null ? '/studio' : '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomePage()),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, __) => const HomePage())]),
          StatefulShellBranch(routes: [GoRoute(path: '/search', builder: (_, __) => const SearchPage())]),
          StatefulShellBranch(routes: [GoRoute(path: '/market', builder: (_, __) => const MarketPage())]),
          StatefulShellBranch(routes: [GoRoute(path: '/library', builder: (_, __) => const LibraryPage())]),
          StatefulShellBranch(routes: [GoRoute(path: '/premium', builder: (_, __) => const PremiumPage())]),
          StatefulShellBranch(routes: [GoRoute(path: '/studio', builder: (_, __) => const StudioPage())]),
        ],
      ),
      GoRoute(path: '/album/:id', builder: (_, s) => AlbumPage(s.pathParameters['id']!)),
      GoRoute(path: '/artist/:id', builder: (_, s) => ArtistPage(s.pathParameters['id']!)),
      GoRoute(path: '/event/:id', builder: (_, s) => EventPage(s.pathParameters['id']!)),
      GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
    ],
  );
});

final messenger = GlobalKey<ScaffoldMessengerState>();

class MambandaApp extends ConsumerWidget {
  const MambandaApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(storeProvider.select((s) => s.notice), (_, notice) {
      if (notice == null) return;
      final store = ref.read(storeProvider)..notice = null;
      messenger.currentState?..hideCurrentSnackBar()..showSnackBar(notification(notice, bad: !store.goodNotice));
    });
    return MaterialApp.router(
        title: 'Mambanda Music', debugShowCheckedModeBanner: false, scaffoldMessengerKey: messenger, theme: buildTheme(), routerConfig: ref.watch(routerProvider),
      );
  }
}
