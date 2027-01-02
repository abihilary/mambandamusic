import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:mambanda_music/app.dart';
import 'package:mambanda_music/core/theme.dart';
import 'package:mambanda_music/data/models.dart';
import 'package:mambanda_music/data/repositories/account_repository.dart';
import 'package:mambanda_music/data/repositories/catalogue_repository.dart';
import 'package:mambanda_music/data/repositories/shop_repository.dart';
import 'package:mambanda_music/data/repositories/studio_repository.dart';
import 'package:mambanda_music/features/studio/analytics_page.dart';
import 'package:mambanda_music/features/studio/door_page.dart';
import 'package:mambanda_music/features/studio/release_editor.dart';
import 'package:mambanda_music/features/studio/show_editor.dart';
import 'package:mambanda_music/state/store.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'studio_test.dart' show MemoryStudio;
import 'live_catalogue_test.dart' show answer, catalogueFrom, reply, serving;

Widget app(MemoryAccount account, {CatalogueRepository catalogue = const DemoCatalogueRepository(), StudioRepository? studio, ShopRepository? shop, bool digital = true}) => ProviderScope(
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        catalogueRepositoryProvider.overrideWithValue(catalogue),
        studioRepositoryProvider.overrideWithValue(studio),
        shopRepositoryProvider.overrideWithValue(shop ?? DemoShopRepository(account)),
        digitalProvider.overrideWithValue(digital),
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
Future<void> tour(WidgetTester t, {bool demo = false, bool digital = true}) async {
  for (final tab in ['Search', digital ? 'Market' : 'Shows', 'Library', if (digital) 'Premium', 'Create', 'Home']) {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
    await settle(t);
    expect(t.takeException(), isNull, reason: tab);
  }
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Create')));
  await settle(t);
  for (final page in ['Releases', 'Shows', 'Wallet', 'Analytics', if (demo) ...['Create Reel', 'Distribute', 'Boost', 'Rights']]) {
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
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in ['dev.steenbakker.mobile_scanner/scanner/method', 'plugins.flutter.io/path_provider']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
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
    await tour(t, demo: true);
    await finish(t);
  });

  for (final (withMusic, digital) in [(false, true), (true, true), (true, false)]) {
    testWidgets('live app ${withMusic ? 'with music' : 'before the first release'}${digital ? '' : ', from Google Play,'} opens every page', (t) async {
      phone(t);
      await t.pumpWidget(app(MemoryAccount(artist()), catalogue: serving(withMusic: withMusic), digital: digital));
      await settle(t);
      expect(find.text('Music is on its way'), withMusic ? findsNothing : findsOneWidget);
      if (withMusic) expect(find.text('Sponsored · Awa Ngo'), findsOneWidget);
      await tour(t, digital: digital);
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

  testWidgets('a new artist can check whether they were approved', (t) async {
    phone(t);
    var offline = false;
    final account = MemoryAccount(artist(state: 'pending'));
    final catalogue = catalogueFrom((_) async => offline ? throw http.ClientException('offline') : reply(answer()));
    await t.pumpWidget(app(account, catalogue: catalogue, studio: MemoryStudio()));
    await settle(t);
    await t.tap(find.text('Create'));
    await settle(t);
    await t.tap(find.text('Releases'));
    await settle(t);
    expect(find.text('New release'), findsNothing);
    Future<void> check() async {
      await t.tap(find.text('Check again'));
      await settle(t);
    }
    await check();
    expect(find.text('We have not approved it yet.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    offline = true;
    await check();
    expect(find.text('Could not refresh. Check your connection.'), findsOneWidget);
    offline = false;
    account.account = artist();
    await check();
    expect(find.text('New release'), findsOneWidget);
    await finish(t);
  });

  testWidgets('a song that waits for a connection says so', (t) async {
    phone(t);
    final studio = MemoryStudio()..offline = Completer<void>();
    final draft = Release(id: 'd1', artistId: 'ar1', title: 'Buea Nights', type: RType.single, genre: 'Makossa', year: 2027, tracks: [], status: 'Draft', note: '');
    studio.releases.add(draft);
    await t.pumpWidget(app(MemoryAccount(artist()), catalogue: serving(), studio: studio));
    await settle(t);
    for (final label in ['Create', 'Releases', 'Buea Nights']) {
      await t.tap(find.text(label).last);
      await settle(t);
    }
    ProviderScope.containerOf(t.element(find.text('Add songs'))).read(storeProvider).addSong(draft, file: File('one.mp3'), title: 'One', seconds: 90);
    await settle(t);
    expect(find.text('Waiting for a connection'), findsOneWidget);
    studio.offline!.complete();
    await settle(t);
    expect(find.text('Waiting for a connection'), findsNothing);
    expect(find.text('One'), findsOneWidget);
    await finish(t);
  });

  testWidgets('an artist makes a release, reads why it came back, and sends it again', (t) async {
    phone(t);
    final studio = MemoryStudio();
    await t.pumpWidget(app(MemoryAccount(artist()), catalogue: serving(), studio: studio));
    await settle(t);
    Future<void> press(String label) async {
      final f = find.text(label).last;
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await settle(t);
    }
    await press('Create');
    await press('Releases');
    await press('New release');
    await press('Save and add songs');
    expect(find.text('Give your release a title.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Title'), 'Buea Nights');
    await settle(t);
    await press('Save and add songs');
    expect(find.text('Add songs'), findsOneWidget);
    studio.releases.single
      ..tracks.add(Track('11111111-1111-4111-8111-111111111111', 'One', 90, 0, streamed: true, file: 'a/b.mp3'))
      ..status = 'Needs changes'
      ..note = 'The cover has a web address on it';
    await t.pageBack();
    await settle(t);
    await t.fling(find.text('New release'), const Offset(0, 400), 1500);
    await settle(t);
    await press('Buea Nights');
    expect(find.text('The cover has a web address on it'), findsOneWidget);
    await t.drag(find.byType(ReleaseEditor), const Offset(0, -900));
    await settle(t);
    await press('Send for review');
    await press('Send');
    expect(find.text('We are checking it'), findsOneWidget);
    await press('Take back');
    expect(studio.releases.single.status, 'Draft');
    await finish(t);
  });

  testWidgets('analytics shows real totals and fits a small phone', (t) async {
    t.view.physicalSize = const Size(320, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await t.runAsync(() async {
      final s = await readyStore();
      await s.loadShows();
      await s.loadWallet();
      return s;
    });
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

  Future<void> press(WidgetTester t, String label) async {
    final f = find.text(label).last;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  testWidgets('the Google Play version sells tickets and nothing digital', (t) async {
    phone(t);
    final account = MemoryAccount(artist()), shop = MemoryShop(account)..answers.addAll(['open', 'paid']);
    await t.pumpWidget(app(account, catalogue: serving(), shop: shop, digital: false));
    await settle(t);
    void nothingForSale(String where) {
      for (final word in ['FCFA', 'Premium', 'Buy', 'Market']) {
        expect(find.textContaining(word), findsNothing, reason: '$word on $where');
      }
      expect(find.byTooltip('Tip this artist'), findsNothing);
    }

    await t.tap(find.byIcon(Icons.search).first);
    await settle(t);
    nothingForSale('Search');
    await press(t, 'Home');
    GoRouter.of(t.element(find.byType(NavigationBar))).push('/album/r-1');
    await settle(t);
    nothingForSale('a release');
    await t.tap(find.byTooltip('More').first);
    await settle(t);
    nothingForSale('a menu');
    await t.tapAt(const Offset(20, 20));
    await settle(t);
    GoRouter.of(t.element(find.byType(NavigationBar))).push('/artist/a1');
    await settle(t);
    nothingForSale('an artist');
    await t.tap(find.byTooltip('More').last);
    await settle(t);
    await press(t, 'Report this artist');
    await press(t, 'Send report');
    expect(find.text('Say what is wrong.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'What is wrong'), 'Not them');
    await press(t, 'Send report');
    expect(shop.reports.single, ('a1', 'copyright', 'Not them'));
    GoRouter.of(t.element(find.byType(NavigationBar))).push('/profile');
    await settle(t);
    expect(find.textContaining('See Premium'), findsNothing);
    await t.pageBack();
    await settle(t);

    await press(t, 'Shows');
    await press(t, 'Night in Buea');
    await t.tap(find.byTooltip('One more'));
    await t.tap(find.byTooltip('One more'));
    await settle(t);
    await press(t, 'Buy, 6,450 FCFA');
    expect(find.text('2 × Night in Buea'), findsOneWidget);
    await press(t, 'Pay 6,450 FCFA');
    expect(find.text('Waiting for MTN or Orange'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await settle(t);
    expect(find.text('Paid. Thank you'), findsOneWidget);
    await press(t, 'Show my tickets');
    expect(find.byType(QrImageView), findsWidgets);
    await press(t, 'Send to a friend');
    expect(find.text('Cancel it'), findsOneWidget);
    await finish(t);
  });

  testWidgets('a payment that is refused says so, and a guest is asked to sign in first', (t) async {
    phone(t);
    final account = MemoryAccount(Account.guest(), listener()), shop = MemoryShop(account)..answers.add('failed');
    await t.pumpWidget(app(account, catalogue: serving(), shop: shop));
    await settle(t);
    Future<void> buy() async {
      GoRouter.of(t.element(find.byType(NavigationBar))).push('/album/r-1');
      await settle(t);
      await press(t, 'Buy');
    }

    await buy();
    await press(t, 'Sign in or create an account');
    await press(t, 'Sign in');
    await t.enterText(find.widgetWithText(TextField, 'Email'), 'awa@example.com');
    await t.enterText(find.widgetWithText(TextField, 'Password'), 'x');
    await press(t, 'Sign in');
    await buy();
    await press(t, 'Pay 1,000 FCFA');
    expect(find.textContaining('nothing was bought'), findsOneWidget);
    expect(find.text('Pay 1,000 FCFA'), findsOneWidget);
    await finish(t);
  });

  testWidgets('an artist puts on a show, and lets people in', (t) async {
    phone(t);
    final account = MemoryAccount(artist()), shop = MemoryShop(account);
    account.account!.tickets.add(TicketItem(id: 'k', code: 'ABCD2345WXYZ', evId: 'e-1', type: 'VIP', title: 'Night', date: DateTime(2030)));
    await t.pumpWidget(app(account, catalogue: serving(), shop: shop, studio: MemoryStudio()));
    await settle(t);
    await press(t, 'Create');
    await press(t, 'Shows');
    await press(t, 'New show');
    await t.drag(find.byType(ShowEditor), const Offset(0, -1500));
    await settle(t);
    await press(t, 'Send for review');
    expect(find.text('Give the show a name.'), findsOneWidget);
    Future<void> type(String label, String text) async {
      await t.ensureVisible(find.widgetWithText(TextField, label));
      await t.enterText(find.widgetWithText(TextField, label), text);
    }

    await t.drag(find.byType(ShowEditor), const Offset(0, 1500));
    await settle(t);
    await type('Name of the show', 'Unplugged');
    await type('Venue', 'Alliance');
    await type('City', 'Buea');
    await t.drag(find.byType(ShowEditor), const Offset(0, -1500));
    await settle(t);
    await type('Type', 'Standard');
    await type('Price, FCFA', '50');
    await type('Seats', '120');
    await press(t, 'Send for review');
    expect(find.textContaining('at least 100 FCFA'), findsOneWidget);
    await type('Price, FCFA', '2000');
    await press(t, 'Send for review');
    final made = (await shop.shows()).firstWhere((e) => e.title == 'Unplugged');
    expect([made.venue, made.cap, made.tiers.single.price, made.status], ['Alliance', 120, 2000, 'review']);
    expect(find.textContaining('We are checking it'), findsOneWidget);

    Navigator.of(t.element(find.byType(NavigationBar))).push(MaterialPageRoute<void>(builder: (_) => const DoorPage(event: 'e-1', code: '', title: 'Night')));
    await settle(t);
    expect(find.text('0 of 1 ticket let in'), findsOneWidget);
    Future<void> check(String code, String answer) async {
      await t.enterText(find.widgetWithText(TextField, 'Or type the code'), code);
      await press(t, 'Check');
      expect(find.text(answer), findsWidgets);
    }

    await check('abcd 2345 wxyz', 'Let them in');
    await check('ABCD2345WXYZ', 'Already used');
    await check('QQQQ', 'Not a ticket for this show');
    expect(find.text('1 of 1 ticket let in'), findsOneWidget);
    await finish(t);
  });

  testWidgets('an artist adds their number and withdraws', (t) async {
    phone(t);
    final account = MemoryAccount(artist()), shop = MemoryShop(account);
    await t.pumpWidget(app(account, catalogue: serving(), shop: shop, studio: MemoryStudio()));
    await settle(t);
    await press(t, 'Create');
    await press(t, 'Wallet');
    await press(t, 'Add your number');
    await t.enterText(find.widgetWithText(TextField, 'Phone number'), '655 12 34 56');
    await t.enterText(find.widgetWithText(TextField, 'Name on the account'), 'Awa Ngo');
    await press(t, 'Save');
    expect(find.textContaining('Enter a full MTN number'), findsOneWidget);
    await press(t, 'Orange Money');
    await press(t, 'Save');
    await press(t, 'Withdraw');
    await t.enterText(find.widgetWithText(TextField, 'Amount, FCFA'), '10000');
    await settle(t);
    expect(find.text('9,850 FCFA'), findsOneWidget);
    await press(t, 'Withdraw');
    expect((await shop.wallet()).available, 73700 - 10000);
    await finish(t);
  });
}
