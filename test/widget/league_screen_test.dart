import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screw_out/router/routes.dart';
import 'package:screw_out/screens/leaderboard/board_widgets.dart';
import 'package:screw_out/screens/leaderboard/leaderboard_screen.dart';
import 'package:screw_out/screens/league/league_result_sheet.dart';
import 'package:screw_out/screens/league/league_screen.dart';
import 'package:screw_out/screens/league/league_strip.dart';
import 'package:screw_out/screens/league/league_tier_mark.dart';
import 'package:screw_out/services/league_service.dart';
import 'package:screw_out/services/ports.dart';
import 'package:screw_out/widgets/bp/bp_tablet_scale.dart';

import '../helpers/fake_auth.dart';
import '../helpers/harness.dart';
import '../helpers/screen_harness.dart';

class _Recorder implements AnalyticsPort {
  final events = <(String, Map<String, Object?>)>[];
  @override
  void track(String event, [Map<String, Object?> params = const {}]) => events.add((event, params));
  @override
  void setUserProperty(String name, String? value) {}
  @override
  void screen(String name) {}
}

void main() {
  setUpAll(loadAppFonts);

  Future<(ScreenEnv, FakeLeague, _Recorder)> pump(
    WidgetTester tester,
    LeagueFetch fetch, {
    int? collects = 0,
    bool boards = false,
    FakeAuth? auth,
    Locale? locale,
  }) async {
    useDesignFrame(tester);
    final env = (await tester.runAsync(() => ScreenEnv.create(auth: auth)))!;
    addTearDown(() => tester.runAsync(env.dispose));
    final league = FakeLeague(fetch, collects: collects);
    final events = _Recorder();
    env
      ..league = league
      ..analytics = events;
    final router = GoRouter(
      initialLocation: boards ? AppRoutes.leaderboard : AppRoutes.league,
      routes: [
        GoRoute(path: AppRoutes.leaderboard, builder: (_, _) => LeaderboardScreen(today: DateTime(2026, 10, 16))),
        GoRoute(path: AppRoutes.league, builder: (_, _) => const LeagueScreen()),
        GoRoute(path: AppRoutes.campaign, builder: (_, _) => const Text('campaign')),
      ],
    );
    await tester.pumpWidget(BpTabletScale(child: env.wrap(const SizedBox(), router: router, locale: locale)));
    await settle(tester);
    return (env, league, events);
  }

  LeagueFetch ready(League l) => LeagueFetch(LeagueAccess.ready, l);
  double top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  testWidgets('group: zones sit between the right rows, own place and time left show', (tester) async {
    final (_, _, events) = await pump(tester, ready(sampleLeague(size: 6)));
    // Six players: one up, one down.
    expect(find.text('Blueprint'), findsOneWidget);
    expect(find.text('3D 4H LEFT'), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);
    expect(find.text('OF 6'), findsOneWidget);
    expect(top(tester, 'Keen_Washer_1904'), lessThan(top(tester, 'MOVES UP')));
    expect(top(tester, 'MOVES UP'), lessThan(top(tester, 'Steady_Rivet_4821')));
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    expect(top(tester, 'Quiet_Shim_5560'), lessThan(top(tester, 'MOVES DOWN')));
    expect(top(tester, 'MOVES DOWN'), lessThan(top(tester, 'Swift_Bracket_9031')));
    expect(events.events.single.$1, 'league_viewed');
    expect(events.events.single.$2, {'status': 'active', 'tier': 3, 'rank': 3, 'group_size': 6});
  });

  testWidgets('tiny groups: two players have no way down, one has no zones', (tester) async {
    await pump(tester, ready(sampleLeague(size: 2, me: 2)));
    expect(find.text('MOVES UP'), findsOneWidget);
    expect(find.text('MOVES DOWN'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await pump(tester, ready(sampleLeague(size: 1, me: 1)));
    expect(find.text('MOVES UP'), findsNothing);
    expect(find.textContaining("You're the first one here"), findsOneWidget);
  });

  testWidgets('a mixed group marks the members of another tier', (tester) async {
    final g = sampleLeague(size: 3).group!;
    final other = LeagueEntry(rank: 1, username: 'Other', isMe: false, sheets: 50, tier: LeagueTier.draft, prizeCoins: 110);
    await pump(
      tester,
      ready(League(
        status: LeagueStatus.active,
        tier: LeagueTier.blueprint,
        timeLeft: const Duration(days: 1),
        group: LeagueGroup(entries: [other, ...g.entries.skip(1)], promotedPlaces: 1),
      )),
    );
    expect(find.descendant(of: find.byType(BoardRow), matching: find.byType(LeagueTierMark)), findsOneWidget);
  });

  testWidgets('no group yet leads to the sheets', (tester) async {
    await pump(
      tester,
      ready(const League(status: LeagueStatus.notJoined, tier: LeagueTier.sketch, timeLeft: Duration(hours: 5, minutes: 20))),
    );
    expect(find.text('5H 20M LEFT'), findsOneWidget);
    await tester.tap(find.text('PLAY A SHEET'));
    await tester.pumpAndSettle();
    expect(find.text('campaign'), findsOneWidget);
  });

  testWidgets('settling explains itself', (tester) async {
    await pump(tester, ready(const League(status: LeagueStatus.settling, tier: LeagueTier.draft, timeLeft: Duration(days: 6))));
    expect(find.textContaining('Last week is being checked'), findsOneWidget);
  });

  testWidgets('offline offers a retry, which fills the screen', (tester) async {
    final (_, league, _) = await pump(tester, const LeagueFetch(LeagueAccess.offline));
    league.fetched = ready(sampleLeague());
    await tester.tap(find.text('TRY AGAIN'));
    await settle(tester);
    expect(find.byType(BoardRow), findsWidgets);
  });

  testWidgets('signed out: signing in here loads the league', (tester) async {
    final auth = FakeAuth();
    final (env, league, _) = await pump(tester, const LeagueFetch(LeagueAccess.signedOut), auth: auth);
    expect(find.textContaining('Sign in to join a weekly group'), findsOneWidget);
    league.fetched = ready(sampleLeague());
    await env.auth.signInWithGoogle();
    await settle(tester);
    expect(find.byType(BoardRow), findsWidgets);
    expect(find.textContaining('Sign in to join a weekly group'), findsNothing);
  });

  testWidgets('a finished week opens its result; collecting closes it and says so', (tester) async {
    final (_, league, events) = await pump(tester, ready(sampleLeague(result: sampleLeagueResult)), collects: 150);
    expect(find.byType(LeagueResultSheet), findsOneWidget);
    expect(find.text('Up to Blueprint'), findsOneWidget);
    expect(find.text('+150'), findsOneWidget);

    league.fetched = ready(sampleLeague());
    await tester.tap(find.text('COLLECT'));
    await settle(tester);
    expect(league.collected, ['2026-10-05']);
    expect(find.byType(LeagueResultSheet), findsNothing);
    expect(find.text('+150 coins'), findsOneWidget);
    expect(events.events.map((e) => e.$1), ['league_viewed', 'league_result_shown', 'league_result_collected']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a collect that fails stays open and can be tried again', (tester) async {
    final (_, league, _) = await pump(tester, ready(sampleLeague(result: sampleLeagueResult)), collects: null);
    await tester.tap(find.text('COLLECT'));
    await settle(tester);
    expect(find.textContaining("Couldn't collect"), findsOneWidget);
    await tester.tap(find.text('COLLECT'));
    await settle(tester);
    expect(league.collected, hasLength(2));
  });

  testWidgets('a result closed without collecting can be opened again', (tester) async {
    await pump(tester, ready(sampleLeague(result: sampleLeagueResult)));
    await tester.tapAt(const Offset(180, 20));
    await settle(tester);
    expect(find.byType(LeagueResultSheet), findsNothing);
    await tester.tap(find.byType(LeagueStrip));
    await settle(tester);
    expect(find.byType(LeagueResultSheet), findsOneWidget);
  });

  testWidgets('leaderboards: hidden for an older API or offline, else the way in', (tester) async {
    for (final access in [LeagueAccess.unsupported, LeagueAccess.offline]) {
      await pump(tester, LeagueFetch(access), boards: true);
      expect(find.byType(LeagueStrip), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
    await pump(tester, const LeagueFetch(LeagueAccess.signedOut), boards: true);
    expect(find.text('SIGN IN TO JOIN'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    final (_, league, _) = await pump(tester, ready(sampleLeague()), boards: true);
    expect(find.text('#3 OF 10'), findsOneWidget);
    await tester.tap(find.byType(LeagueStrip));
    await settle(tester);
    expect(find.byType(LeagueScreen), findsOneWidget);
    expect(league.fetches, 2);
  });

  for (final (name, size, ratio) in [('phone', const Size(1080, 2340), 3.0), ('tablet', const Size(1200, 2000), 1.5), ('landscape tablet', const Size(2000, 1200), 1.5)]) {
    for (final code in ['en', 'ar', 'ru', 'de']) {
      testWidgets('text scale 1.3 on $name in $code lays out', (tester) async {
        for (final screen in [
          sampleLeague(result: sampleLeagueResult),
          sampleLeague(size: 1, me: 1),
          const League(status: LeagueStatus.notJoined, tier: LeagueTier.sketch, timeLeft: Duration(days: 6, hours: 23)),
        ]) {
          for (final boards in [false, true]) {
            tester.platformDispatcher.textScaleFactorTestValue = 1.3;
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
            await pump(tester, ready(screen), boards: boards, locale: Locale(code));
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = ratio;
            await settle(tester);
            expect(tester.takeException(), isNull, reason: '$screen boards: $boards');
            await tester.pumpWidget(const SizedBox());
          }
        }
      });
    }
  }
}
