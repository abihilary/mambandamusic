import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mambanda_music/app.dart';
import 'package:mambanda_music/core/theme.dart';
import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/features/studio/analytics_page.dart';
import 'package:mambanda_music/state/store.dart';

import 'fakes.dart';
import 'live_catalogue_test.dart' show serving;

Widget app(MemoryAccount account, {CatalogueRepository catalogue = const DemoCatalogueRepository()}) => ProviderScope(
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        catalogueRepositoryProvider.overrideWithValue(catalogue),
      ],
      child: const MambandaApp(),
    );

/// The app has endless animations, so pumpAndSettle would never return.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

/// Ends the app and lets its remaining one-off timers run out.
Future<void> finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 1));
  await t.pump();
}

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

/// Opens every main tab and every Studio page, and fails on any error.
Future<void> tour(WidgetTester t) async {
  for (final tab in ['Search', 'Market', 'Library', 'Premium', 'Create', 'Home']) {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
    await settle(t);
    expect(t.takeException(), isNull, reason: tab);
  }
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Create')));
  await settle(t);
  for (final page in ['Create Reel', 'Releases', 'Distribute', 'Wallet', 'Boost', 'Events', 'Analytics', 'Rights']) {
    final tab = find.text(page).first;
    await t.ensureVisible(tab);
    await t.tap(tab);
    await settle(t);
    expect(t.takeException(), isNull, reason: page);
  }
}

void main() {
  // Fonts are loaded first: one that arrives during a test asks for another
  // frame after the app has gone, which fails the test.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    await GoogleFonts.pendingFonts([for (final w in [FontWeight.w400, FontWeight.w500, FontWeight.w700, FontWeight.w800]) GoogleFonts.poppins(fontWeight: w)]);
  });

  testWidgets('a new person lands on the welcome screen', (t) async {
    phone(t);
    await t.pumpWidget(app(MemoryAccount()));
    expect(find.text('Music from home, for everywhere.'), findsOneWidget);
    await settle(t);
    expect(find.text('Create an account'), findsOneWidget);
    await finish(t);
  });

  testWidgets('with no connection the app says so, and Try again works', (t) async {
    phone(t);
    final source = FlakyCatalogue(const OfflineException());
    await t.pumpWidget(app(MemoryAccount(), catalogue: source));
    await settle(t);
    expect(find.textContaining('You are offline'), findsOneWidget);
    source.error = null;
    await t.tap(find.text('Try again'));
    await settle(t);
    expect(find.text('Create an account'), findsOneWidget);
    await finish(t);
  });

  testWidgets('an artist can open every main tab and every Studio page', (t) async {
    phone(t);
    await t.pumpWidget(app(MemoryAccount(artist())));
    await settle(t);
    await tour(t);
    await finish(t);
  });

  for (final withMusic in [false, true]) {
    testWidgets('live app ${withMusic ? 'with music' : 'before the first release'} opens every page', (t) async {
      phone(t);
      await t.pumpWidget(app(MemoryAccount(artist()), catalogue: serving(withMusic: withMusic)));
      await settle(t);
      expect(find.text('Music is on its way'), withMusic ? findsNothing : findsOneWidget);
      if (withMusic) expect(find.text('Sponsored · Awa Ngo'), findsOneWidget);
      await tour(t);
      await finish(t);
    });
  }

  group('accounts', () {
    Future<void> type(WidgetTester t, String label, String text) => t.enterText(find.widgetWithText(TextField, label), text);
    Future<void> press(WidgetTester t, String label) async {
      final f = find.text(label).last;
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await settle(t);
    }

    testWidgets('signing in checks the form, then opens Home; every step fits a small phone', (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(MemoryAccount(), catalogue: serving()));
      await settle(t);
      await press(t, 'Create an account');
      await press(t, 'Create account');
      expect(find.text('Enter your name.'), findsOneWidget);
      await type(t, 'Your name', 'Awa');
      await type(t, 'Email', 'awa@example.com');
      await type(t, 'Password, at least 8 characters', 'long enough');
      await press(t, 'Create account');
      expect(find.textContaining('awa@example.com'), findsOneWidget);
      await press(t, 'I opened the link in the email');
      await press(t, 'I forgot my password, or I use Google');
      await press(t, 'Send code');
      await type(t, 'Code', '123456');
      await press(t, 'Continue');
      expect(find.text('Choose a new password'), findsOneWidget);
      await press(t, 'Back');
      await press(t, 'Sign in');
      await type(t, 'Password', 'x');
      await press(t, 'Sign in');
      expect(find.text('Featured for you'), findsOneWidget);
      await finish(t);
    });

    testWidgets('someone who makes music sets up a profile, which then waits', (t) async {
      phone(t);
      final account = MemoryAccount(null, Account(name: 'Awa', email: 'awa@example.com', wantsArtist: true));
      await t.pumpWidget(app(account, catalogue: serving()));
      await settle(t);
      await press(t, 'Sign in');
      await type(t, 'Email', 'awa@example.com');
      await type(t, 'Password', 'x');
      await press(t, 'Sign in');
      expect(find.text('Set up your artist profile'), findsOneWidget);
      await press(t, 'Send for approval');
      expect(find.text('Enter your artist name.'), findsOneWidget);
      await type(t, 'Artist name', 'Awa Ngo');
      await type(t, 'City', 'Buea');
      await t.tap(find.text('Genre'));
      await settle(t);
      await press(t, 'Makossa');
      account.nextState = 'pending';
      await press(t, 'Send for approval');
      expect(find.text('We are checking your artist profile'), findsOneWidget);
      await finish(t);
    });

    testWidgets('a guest is asked to sign in, and an account can be deleted', (t) async {
      phone(t);
      final account = MemoryAccount(Account.guest(), artist());
      await t.pumpWidget(app(account, catalogue: serving()));
      await settle(t);
      await press(t, 'Create');
      expect(find.text('Sign in or create an account'), findsOneWidget);
      await press(t, 'Sign in or create an account');
      await press(t, 'Sign in');
      await type(t, 'Email', 'awa@example.com');
      await type(t, 'Password', 'x');
      await press(t, 'Sign in');
      await t.tap(find.byType(IconButton).at(1));
      await settle(t);
      await t.scrollUntilVisible(find.text('Delete account'), 300, scrollable: find.byType(Scrollable).last);
      await press(t, 'Delete account');
      await press(t, 'Delete my Music data');
      await press(t, 'Delete');
      expect(find.text('Create an account'), findsOneWidget);
      expect(account.account, isNull);
      await finish(t);
    });
  });

  testWidgets('analytics shows real totals and fits a small phone', (t) async {
    t.view.physicalSize = const Size(320, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await t.runAsync(readyStore);
    await t.pumpWidget(ProviderScope(
      overrides: [storeProvider.overrideWith((ref) => s!)],
      child: MaterialApp(theme: buildTheme(), home: const Scaffold(body: AnalyticsPage())),
    ));
    await settle(t);
    expect(find.text('Most played songs'), findsOneWidget);
    expect(find.text('Mont Cameroun Echo'), findsOneWidget);
    expect(find.text('265 of 400'), findsOneWidget);
    await finish(t);
  });
}
