import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/router/app_router.dart';
import 'package:screw_out/router/routes.dart';
import 'package:screw_out/screens/campaign/campaign_screen.dart';
import 'package:screw_out/screens/daily/archive_screen.dart';
import 'package:screw_out/screens/daily/daily_screen.dart';
import 'package:screw_out/screens/daily/streak_saver_card.dart';
import 'package:screw_out/screens/gameplay/gameplay_screen.dart';
import 'package:screw_out/screens/home/home_screen.dart';
import 'package:screw_out/screens/home/leaderboard_button.dart';
import 'package:screw_out/screens/pro/pro_screen.dart';
import 'package:screw_out/screens/themes/themes_screen.dart';
import 'package:screw_out/screens/weekend/weekend_screen.dart';
import 'package:screw_out/screens/weekend/weekend_strip.dart';
import 'package:screw_out/services/league_service.dart';
import 'package:screw_out/services/ports.dart';
import 'package:screw_out/services/progress_service.dart';
import 'package:screw_out/widgets/bp/bp_tablet_scale.dart';
import 'package:screw_out/widgets/starter_pack.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth.dart';
import '../helpers/harness.dart';
import '../helpers/pseudo_text.dart';
import '../helpers/screen_harness.dart';

/// Archive, streak saver, weekend job and Pro screen.
///
/// Set RENDER_DIR to also save a picture of every screen pumped here.
void main() {
  setUpAll(loadAppFonts);
  setUp(LeaderboardButton.reset);

  final saturday = DateTime(2026, 12, 19, 12);
  // Missed the 18th after three days: the saver is offered on the 19th.
  const streakDays = {20261215, 20261216, 20261217};
  final renderDir = Platform.environment['RENDER_DIR'];

  Future<void> addItem(ScreenEnv env, String type, Iterable<int> ids) async {
    for (final id in ids) {
      await env.db.into(env.db.unlockedItems).insert(
        UnlockedItemsCompanion.insert(itemType: type, itemId: '$id', source: 'reward', unlockedAt: DateTime.utc(2026)),
      );
    }
  }

  Future<ScreenEnv> pump(
    WidgetTester tester,
    Widget screen, {
    String? name,
    Size size = const Size(360, 780),
    Locale locale = const Locale('en'),
    bool longText = false,
    Future<ScreenEnv> Function()? env,
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    tester.view.padding = const FakeViewPadding(top: 76, bottom: 40);
    addTearDown(tester.view.reset);
    final e = (await tester.runAsync(env ?? () => ScreenEnv.create(dailyDone: streakDays)))!;
    addTearDown(() => tester.runAsync(e.dispose));
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BpTabletScale(child: e.wrap(screen, strings: longText ? const PseudoL10nDelegate() : null, locale: locale)),
      ),
    );
    await settle(tester);
    expect(tester.takeException(), isNull, reason: '$screen $locale');
    if (renderDir != null && name != null) {
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$renderDir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    return e;
  }

  final screens = <String, Widget Function()>{
    'daily': () => DailyScreen(now: saturday),
    'archive': () => ArchiveScreen(now: saturday),
    'weekend': () => WeekendScreen(now: saturday),
    'weekend-closed': () => WeekendScreen(now: DateTime(2026, 12, 22)),
    'pro': () => const ProScreen(source: 'test'),
    'themes': () => const ThemesScreen(),
    'campaign': () => const CampaignScreen(),
    'home': () => HomeScreen(today: saturday),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name lays out on phones, in long text and right to left', (tester) async {
      await pump(tester, build(), name: name);
      await pump(tester, build(), size: const Size(360, 640), longText: true);
      await pump(tester, build(), longText: true, locale: const Locale('ar'));
      for (final code in ['de', 'ru', 'ar', 'ja']) {
        await pump(tester, build(), locale: Locale(code), name: '$name-$code');
      }
    });
  }

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name lays out on tablets, both ways up', (tester) async {
      await pump(tester, build(), size: const Size(800, 1333), name: '$name-tab');
      await pump(tester, build(), size: const Size(1333, 800), name: '$name-tabl');
      await pump(tester, build(), size: const Size(800, 1333), longText: true);
      await pump(tester, build(), size: const Size(1333, 800), longText: true, locale: const Locale('ar'));
    });
  }

  testWidgets('Pro with free trials states the terms next to the button', (tester) async {
    Future<ScreenEnv> env() async => (await ScreenEnv.create())
      ..purchases = RecordingPurchases(trials: {Products.proYearly: 7, Products.proMonthly: 3});
    await pump(tester, const ProScreen(source: 'test'), env: env, name: 'pro-trial', size: const Size(360, 640));
    expect(find.text('START 7 DAYS FREE'), findsOneWidget);
    expect(find.textContaining('Renews automatically'), findsOneWidget);
    await tester.tap(find.text('MONTHLY'));
    await tester.pump();
    expect(find.text('START 3 DAYS FREE'), findsOneWidget);
    await pump(tester, const ProScreen(source: 'test'), env: env, longText: true, size: const Size(360, 640));
  });

  testWidgets('Pro buys the selected plan, yearly first', (tester) async {
    final store = RecordingPurchases();
    await pump(tester, const ProScreen(source: 'test'), env: () async => (await ScreenEnv.create())..purchases = store);
    await tester.tap(find.text('GET PRO'));
    await settle(tester);
    expect(store.bought, [Products.proYearly]);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('Pro members see their status, not a price', (tester) async {
    await pump(tester, const ProScreen(source: 'test'), env: () => ScreenEnv.create(pro: true), name: 'pro-active');
    expect(find.text('GET PRO'), findsNothing);
    expect(find.text('PRO · ACTIVE'), findsOneWidget);
  });

  testWidgets('saving a streak removes the offer and marks the day', (tester) async {
    final env = await pump(tester, DailyScreen(now: saturday));
    expect(find.byType(StreakSaverCard), findsOneWidget);
    await tester.ensureVisible(find.text('SAVE · 100 ¢'));
    await tester.tap(find.text('SAVE · 100 ¢'));
    await settle(tester);
    await settle(tester);
    expect(find.byType(StreakSaverCard), findsNothing);
    expect(env.progressCubit.state.savedDays, {20261218});
    expect(env.progressCubit.state.coins, 760);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Pro saves the first streak of the month for free', (tester) async {
    await pump(tester, DailyScreen(now: saturday), env: () => ScreenEnv.create(dailyDone: streakDays, pro: true));
    expect(find.text('SAVE · FREE WITH PRO'), findsOneWidget);
  });

  testWidgets('a finished weekend says so', (tester) async {
    await pump(
      tester,
      WeekendScreen(now: saturday),
      name: 'weekend-done',
      env: () async {
        final e = await ScreenEnv.create();
        await addItem(e, 'weekend_sheet', [for (var n = 1; n <= 5; n++) 202612180 + n]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return e;
      },
    );
    expect(find.textContaining('All five done'), findsOneWidget);
  });

  testWidgets('Home swaps the finished daily for the weekend job', (tester) async {
    await pump(tester, HomeScreen(today: saturday), size: const Size(360, 860));
    expect(find.byType(WeekendStrip), findsNothing, reason: "today's sheet comes first");
    await pump(
      tester,
      HomeScreen(today: saturday),
      size: const Size(360, 860),
      name: 'home-weekend',
      env: () => ScreenEnv.create(dailyDone: {...streakDays, 20261219}),
    );
    expect(find.byType(WeekendStrip), findsOneWidget);
  });

  testWidgets('Home marks a waiting league result', (tester) async {
    await pump(
      tester,
      HomeScreen(today: saturday),
      name: 'home-league',
      env: () async => (await ScreenEnv.create(auth: FakeAuth(signedIn: true)))
        ..league = FakeLeague(LeagueFetch(LeagueAccess.ready, sampleLeague(result: sampleLeagueResult))),
    );
    expect(find.bySemanticsLabel(RegExp('^Leaderboard.*, ')), findsOneWidget);
  });

  group('starter pack', () {
    Future<ScreenEnv> env({bool pro = false}) async =>
        (await ScreenEnv.create(pro: pro))..purchases = const FakePurchases(starterPrice: r'$1.99');

    testWidgets('is offered on the Themes screen after ten sheets', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pump(tester, const ThemesScreen(), env: env, name: 'themes-starter');
      expect(find.byType(StarterPackCard), findsOneWidget);
      expect(find.textContaining('Warm Copper theme. One time only.'), findsOneWidget);
      expect(await StarterPack.seen(), isTrue);
      await pump(tester, const ThemesScreen(), env: env, longText: true, size: const Size(360, 640));
      await pump(tester, const ThemesScreen(), env: env, longText: true, locale: const Locale('ar'));
      await pump(tester, const ThemesScreen(), env: env, size: const Size(800, 1333));
    });

    testWidgets('marks the Themes button on Home until seen', (tester) async {
      SharedPreferences.setMockInitialValues({});
      Finder mark() => find.descendant(of: find.byType(ThemesButton), matching: find.byType(ColoredBox));
      await pump(tester, HomeScreen(today: saturday), env: env, name: 'home-starter');
      final marked = mark().evaluate().length;
      await StarterPack.markSeen();
      await tester.pumpWidget(const SizedBox());
      await pump(tester, HomeScreen(today: saturday), env: env);
      expect(mark().evaluate().length, marked - 1);
    });

    testWidgets('marks the Themes button when the price arrives after Home is drawn', (tester) async {
      SharedPreferences.setMockInitialValues({});
      Finder mark() => find.descendant(of: find.byType(ThemesButton), matching: find.byType(ColoredBox));
      final price = ValueNotifier<String?>(null);
      addTearDown(price.dispose);
      await pump(
        tester,
        HomeScreen(today: saturday),
        env: () async => (await ScreenEnv.create())..purchases = FakePurchases(lateStarterPrice: price),
      );
      final before = mark().evaluate().length;
      price.value = r'$1.99';
      await tester.pump();
      expect(mark().evaluate().length, before + 1);
    });

    testWidgets('is hidden without a store price, for Pro, for new players and for owners', (tester) async {
      await pump(tester, const ThemesScreen());
      expect(find.byType(StarterPackCard), findsNothing);
      await pump(tester, const ThemesScreen(), env: () => env(pro: true));
      expect(find.byType(StarterPackCard), findsNothing);
      const store = FakePurchases(starterPrice: r'$1.99');
      expect(StarterPack.offer(ProgressSnapshot.empty, store, isPro: false), isNull);
      final owner = await pump(tester, const ThemesScreen(), env: env);
      await tester.runAsync(() => owner.progress.grantThemes(['copper'], 'purchase'));
      await settle(tester);
      expect(find.byType(StarterPackCard), findsNothing);
    });
  });

  group('navigation', () {
    Future<GoRouter> open(WidgetTester tester, String at, {bool pro = false}) async {
      useDesignFrame(tester);
      final env = (await tester.runAsync(() => ScreenEnv.create(pro: pro)))!;
      addTearDown(() => tester.runAsync(env.dispose));
      final router = createAppRouter(ready: Future.value(), initialLocation: at);
      addTearDown(router.dispose);
      await tester.pumpWidget(env.wrap(const SizedBox(), router: router));
      await settle(tester);
      await settle(tester);
      return router;
    }

    testWidgets('an old sheet needs Pro even from a link', (tester) async {
      await open(tester, AppRoutes.archivePlayPath(20260305));
      expect(find.byType(GameplayScreen), findsNothing);
      expect(find.byType(ArchiveScreen), findsOneWidget);
    });

    testWidgets('Pro plays an old sheet and comes back to the archive', (tester) async {
      final router = await open(tester, AppRoutes.archive, pro: true);
      router.push(AppRoutes.archivePlayPath(20260305));
      await settle(tester);
      await settle(tester);
      expect(find.byType(GameplayScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
    });
  });
}
