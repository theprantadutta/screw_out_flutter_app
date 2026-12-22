import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/l10n/app_localizations.dart';
import 'package:refresh_rate/refresh_rate.dart' show DisplayInfo;
import 'package:screw_out/presentation/bloc/auth/auth_cubit.dart';
import 'package:screw_out/presentation/bloc/display/display_cubit.dart';
import 'package:screw_out/presentation/bloc/premium/premium_cubit.dart';
import 'package:screw_out/presentation/bloc/progress/progress_cubit.dart';
import 'package:screw_out/presentation/bloc/settings/settings_cubit.dart';
import 'package:screw_out/services/leaderboard_service.dart';
import 'package:screw_out/services/league_service.dart';
import 'package:screw_out/services/level_repository.dart';
import 'package:screw_out/services/ports.dart';
import 'package:screw_out/services/progress_service.dart';

/// Everything a screen needs, backed by an in-memory database.
class ScreenEnv {
  ScreenEnv._(this.db, this.repo, this.progress, this.progressCubit, this.premium, this.settings, this.auth);

  final AppDatabase db;
  final LevelRepository repo;
  final ProgressService progress;
  final ProgressCubit progressCubit;
  final PremiumCubit premium;
  final SettingsCubit settings;
  final AuthCubit auth;
  late final DisplayCubit display = DisplayCubit(DriftDisplayPreferenceStore(db), backend: const NoRefreshRate());
  AdsPort ads = const NoAds();
  LeaderboardPort leaderboard = FakeLeaderboard();
  LeaguePort league = FakeLeague(const LeagueFetch(LeagueAccess.unsupported));
  AnalyticsPort analytics = const NoAnalytics();
  PurchasesPort purchases = const FakePurchases();

  /// Creates the env. Must run inside `tester.runAsync`.
  static Future<ScreenEnv> create({
    int cleared = 23,
    int mastered = 14,
    int coins = 860,
    bool tutorialDone = true,
    Set<int> dailyDone = const {},
    Set<String> themes = const {'walnut'},
    bool pro = false,
    AuthPort? auth,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
    final now = DateTime.utc(2026, 10, 1);
    for (var id = 1; id <= cleared; id++) {
      await db.into(db.levelClears).insert(
        LevelClearsCompanion.insert(
          levelId: Value(id),
          bestMoves: 9,
          bestTimeMs: 48000,
          mastered: Value(id % 20 < mastered % 20 || id <= mastered),
          firstClearedAt: now,
          lastClearedAt: now,
        ),
      );
    }
    await db.customUpdate('UPDATE player_profile SET coins = ?', variables: [Variable.withInt(coins)]);
    for (final t in themes) {
      await db.into(db.unlockedItems).insert(
        UnlockedItemsCompanion.insert(itemType: 'theme', itemId: t, source: 'chapter', unlockedAt: now),
        mode: InsertMode.insertOrIgnore,
      );
    }
    for (final d in dailyDone) {
      await db.into(db.dailyCompletions).insert(
        DailyCompletionsCompanion.insert(dateKey: Value(d), moves: 10, timeMs: 60000, completedAt: now),
      );
    }
    final repo = LevelRepository(db);
    await repo.load();
    final service = ProgressService(db);
    final progressCubit = ProgressCubit(service);
    await progressCubit.initialize();
    final premium = PremiumCubit(db);
    await premium.initialize();
    if (pro) await premium.apply(isPro: true, proExpiresAt: DateTime.utc(2099), proPlan: 'yearly', adsRemoved: false);
    // English picked explicitly, so the settings golden reads "English"
    // (the default, null, reads "System default").
    final store = MemorySettingsStore()..value = SettingsState(tutorialDone: tutorialDone, localeCode: 'en');
    final settings = SettingsCubit(store);
    await settings.load(osReducedMotion: false);
    return ScreenEnv._(db, repo, service, progressCubit, premium, settings, AuthCubit(auth ?? GuestAuth()));
  }

  /// [strings] replaces the app's localizations (e.g. stretched pseudo
  /// text) and [locale] the app locale (e.g. ar for right-to-left).
  Widget wrap(Widget child, {GoRouter? router, LocalizationsDelegate<AppLocalizations>? strings, Locale? locale}) => MultiRepositoryProvider(
    providers: [
      RepositoryProvider<LevelRepository>.value(value: repo),
      RepositoryProvider<ProgressService>.value(value: progress),
      RepositoryProvider<AdsPort>.value(value: ads),
      RepositoryProvider<AnalyticsPort>.value(value: analytics),
      RepositoryProvider<PurchasesPort>.value(value: purchases),
      RepositoryProvider<SoundPort>.value(value: const SilentSound()),
      RepositoryProvider<LeaderboardPort>.value(value: leaderboard),
      RepositoryProvider<LeaguePort>.value(value: league),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider<SettingsCubit>.value(value: settings),
        BlocProvider<ProgressCubit>.value(value: progressCubit),
        BlocProvider<PremiumCubit>.value(value: premium),
        BlocProvider<AuthCubit>.value(value: auth),
        BlocProvider<DisplayCubit>.value(value: display),
      ],
      child: router != null
          ? MaterialApp.router(
              debugShowCheckedModeBanner: false,
              localizationsDelegates: _delegatesFor(strings),
              supportedLocales: locale == null ? AppLocalizations.supportedLocales : [locale],
              locale: locale,
              routerConfig: router,
            )
          : MaterialApp(
              debugShowCheckedModeBanner: false,
              localizationsDelegates: _delegatesFor(strings),
              supportedLocales: locale == null ? AppLocalizations.supportedLocales : [locale],
              locale: locale,
              home: child,
            ),
    ),
  );

  Future<void> dispose() async {
    await progressCubit.close();
    await db.close();
  }
}

List<LocalizationsDelegate<dynamic>> _delegatesFor(LocalizationsDelegate<AppLocalizations>? strings) => [
  strings ?? AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

final class FakePurchases implements PurchasesPort {
  const FakePurchases({this.starterPrice, this.lateStarterPrice});
  final String? starterPrice;

  /// A starter pack price that arrives later, as it does from the store.
  final ValueNotifier<String?>? lateStarterPrice;
  @override
  Listenable get pricesChanged => lateStarterPrice ?? Listenable.merge(const []);
  @override
  String? priceOf(String productId) => switch (productId) {
    Products.removeAds => r'$2.99',
    Products.proMonthly => r'$3.99',
    Products.proYearly => r'$24.99',
    Products.coinsSmall => r'$0.99',
    Products.coinsMedium => r'$2.99',
    Products.coinsLarge => r'$6.99',
    Products.starterPack => lateStarterPrice?.value ?? starterPrice,
    _ => null,
  };
  @override
  String? perMonthOf(String productId) => productId == Products.proYearly ? r'$2.08' : null;
  @override
  int? trialDaysOf(String productId) => null;
  @override
  Future<PurchaseOutcome> buy(String productId) async => PurchaseOutcome.granted;
  @override
  Future<PurchaseOutcome> restore() async => PurchaseOutcome.granted;
}

/// Golden helper: settle frames with real async (drift streams) then compare.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump(const Duration(milliseconds: 100));
}

/// Refresh-rate backend for tests: no platform channel, no display info.
class NoRefreshRate implements RefreshRateBackend {
  const NoRefreshRate();
  @override
  Future<void> preferMax() async {}
  @override
  Future<void> preferDefault() async {}
  @override
  Future<DisplayInfo?> read() async => null;
  @override
  Stream<DisplayInfo> get changes => const Stream.empty();
}

/// Scripted league: answers [fetched]; collecting answers [collects].
class FakeLeague implements LeaguePort {
  FakeLeague(this.fetched, {this.collects = 0});

  LeagueFetch fetched;
  int? collects;
  int fetches = 0;
  final collected = <String>[];

  @override
  Future<LeagueFetch> fetch() async {
    fetches++;
    return fetched;
  }

  @override
  Future<int?> collect(LeagueResult result) async {
    collected.add(result.weekStart);
    return collects;
  }
}

/// A group of [size] in the Blueprint tier with the player at [me], moving
/// up and down by the server's rules.
League sampleLeague({int size = 10, int me = 3, LeagueTier tier = LeagueTier.blueprint, LeagueResult? result}) {
  final up = size < 2 || tier == LeagueTier.masterPlan ? 0 : (size ~/ 4).clamp(1, 5);
  final down = size < 5 || tier == LeagueTier.sketch ? 0 : size ~/ 5;
  const prizes = [200, 120, 80];
  return League(
    status: LeagueStatus.active,
    tier: tier,
    timeLeft: const Duration(days: 3, hours: 4),
    result: result,
    group: LeagueGroup(
      promotedPlaces: up,
      relegatedPlaces: down,
      entries: [
        for (var i = 0; i < size; i++)
          LeagueEntry(
            rank: i + 1,
            username: FakeLeaderboard._names[i % FakeLeaderboard._names.length],
            isMe: i + 1 == me,
            sheets: 40 - i,
            mastered: 20 - i ~/ 2,
            tier: tier,
            outcome: i < up
                ? LeagueOutcome.promoted
                : i >= size - down
                ? LeagueOutcome.relegated
                : LeagueOutcome.stayed,
            prizeCoins: size > 5 && i < 3 ? prizes[i] : 0,
          ),
      ],
    ),
  );
}

const sampleLeagueResult = LeagueResult(
  weekStart: '2026-10-05',
  rank: 1,
  groupSize: 7,
  sheets: 12,
  outcome: LeagueOutcome.promoted,
  tierAfter: LeagueTier.blueprint,
  prizeCoins: 150,
);

/// Deterministic boards for goldens; [offline] simulates no connection.
class FakeLeaderboard implements LeaderboardPort {
  FakeLeaderboard({this.offline = false, this.empty = false});

  final bool offline;
  final bool empty;

  static const _names = [
    'Keen_Washer_1904', 'Steady_Rivet_4821', 'Calm_Gasket_0377', 'Bright_Flange_2210', 'Quiet_Shim_5560',
    'Swift_Bracket_9031', 'Neat_Gusset_1188', 'Brave_Spacer_7402', 'Kind_Collar_3345', 'True_Clevis_6620',
  ];

  @override
  Future<BoardPage?> fetch(Board board, {required DateTime today, bool signedIn = false}) async {
    if (offline) return null;
    if (empty) return BoardPage(board: board, entries: const [], totalPlayers: 0);
    final entries = [
      for (var i = 0; i < _names.length; i++)
        BoardEntry(
          rank: i + 1,
          username: _names[i],
          isMe: signedIn && i == 3,
          levelsCleared: 96 - i * 7,
          mastered: 40 - i * 3,
          moves: 14 + i * 2,
          timeMs: 52000 + i * 9000,
          currentStreak: 21 - i * 2,
          bestStreak: 30 - i,
        ),
    ];
    return BoardPage(board: board, entries: entries, totalPlayers: 1234, me: signedIn ? entries[3] : null);
  }
}
