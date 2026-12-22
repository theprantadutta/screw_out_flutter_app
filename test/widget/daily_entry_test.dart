import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screw_out/l10n/app_localizations.dart';
import 'package:screw_out/presentation/bloc/game/game_cubit.dart';
import 'package:screw_out/router/app_router.dart';
import 'package:screw_out/router/routes.dart';
import 'package:screw_out/screens/daily/daily_screen.dart';
import 'package:screw_out/screens/gameplay/gameplay_screen.dart';
import 'package:screw_out/screens/home/home_screen.dart';
import 'package:screw_out/services/ports.dart';
import 'package:screw_out/game/generator/daily.dart';
import 'package:screw_out/services/daily_invite.dart';
import 'package:screw_out/widgets/bp/bp_daily_strip.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/harness.dart';
import '../helpers/pseudo_text.dart';
import '../helpers/screen_harness.dart';

/// The daily sheet's entry points: the Home row and the once-a-day row on
/// the result card.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> idle(WidgetTester tester, [int ms = 600]) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(Duration(milliseconds: ms));
    await tester.pump(const Duration(milliseconds: 50));
  }

  void frame(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    tester.view.padding = const FakeViewPadding(top: 76, bottom: 40);
    addTearDown(tester.view.reset);
  }

  Future<GoRouter> open(WidgetTester tester, {required int cleared, required String at, Set<int> dailyDone = const {}}) async {
    useDesignFrame(tester);
    final env = (await tester.runAsync(() => ScreenEnv.create(cleared: cleared, mastered: 0, dailyDone: dailyDone)))!;
    addTearDown(() => tester.runAsync(env.dispose));
    final router = createAppRouter(ready: Future.value(), initialLocation: at);
    await tester.pumpWidget(env.wrap(const SizedBox(), router: router));
    await idle(tester);
    await idle(tester);
    return router;
  }

  Future<void> win(WidgetTester tester) async {
    final cubit = tester.element(find.byType(GameplayScreen)).read<GameCubit>();
    expect(find.byType(BpDailyStrip), findsNothing, reason: 'nothing during play');
    for (final id in cubit.level.solution!) {
      cubit.tapScrew(id);
    }
    // The win is recorded (real async) well before the card rises.
    for (var i = 0; i < 4; i++) {
      await idle(tester, 20);
    }
    await idle(tester, 2000);
    await idle(tester, 1500);
    expect(cubit.state.overlay, GameOverlay.won);
  }

  testWidgets('sheet 10 introduces the daily on the result card, once a day', (tester) async {
    final router = await open(tester, cleared: 9, at: AppRoutes.playPath(10));
    await win(tester);
    expect(find.byType(BpDailyStrip), findsOneWidget);

    // The next sheet the same day: no second prompt.
    await tester.tap(find.textContaining('Next sheet'));
    await idle(tester, 800);
    await idle(tester, 800);
    await win(tester);
    expect(find.byType(BpDailyStrip), findsNothing);
    router.dispose();
  });

  testWidgets('tapping the row opens the daily screen; back goes home', (tester) async {
    final router = await open(tester, cleared: 9, at: AppRoutes.playPath(10));
    await win(tester);
    await tester.tap(find.byType(BpDailyStrip));
    await idle(tester);
    expect(find.byType(DailyScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await idle(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    router.dispose();
  });

  testWidgets('not before sheet 10', (tester) async {
    await open(tester, cleared: 5, at: AppRoutes.playPath(6));
    await win(tester);
    expect(find.byType(BpDailyStrip), findsNothing);
  });

  testWidgets('not once today\'s daily is done, and the day is not used up', (tester) async {
    await open(tester, cleared: 9, at: AppRoutes.playPath(10), dailyDone: {DailySheets.dateKey(DateTime.now())});
    await win(tester);
    expect(find.byType(BpDailyStrip), findsNothing);
    expect(await DailyInvite.availableOn(DateTime.now()), isTrue);
  });

  test('the invite is back the next day', () async {
    final day = DateTime(2026, 12, 31, 22);
    expect(await DailyInvite.availableOn(day), isTrue);
    await DailyInvite.markShown(day);
    expect(await DailyInvite.availableOn(DateTime(2026, 12, 31, 23, 59)), isFalse);
    expect(await DailyInvite.availableOn(DateTime(2027, 1, 1)), isTrue);
  });

  const frames = {
    'small phone': Size(360, 640),
    'phone': Size(360, 780),
    'tall phone': Size(360, 800),
    'tablet': Size(800, 1280),
  };
  for (final MapEntry(key: name, value: size) in frames.entries) {
    for (final banner in [false, true]) {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        testWidgets('home, $name, $locale${banner ? ', banner' : ''}: one daily entry, long text fits', (tester) async {
          frame(tester, size);
          final today = DateTime(2026, 10, 15);
          final env = (await tester.runAsync(() => ScreenEnv.create(dailyDone: {20261013, 20261014})))!;
          if (banner) env.ads = const _BannerAds();
          addTearDown(() => tester.runAsync(env.dispose));
          await tester.pumpWidget(env.wrap(HomeScreen(today: today), strings: const PseudoL10nDelegate(), locale: locale));
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect(find.byType(BpDayTile), findsOneWidget);
          expect(find.text('15'), findsOneWidget, reason: "today's date on the tile");
          expect(find.text('2'), findsOneWidget, reason: 'the streak');
        });
      }
    }
  }

  testWidgets('result card with the daily row fits every frame, long text, LTR and RTL', (tester) async {
    for (final size in frames.values) {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        frame(tester, size);
        final cubit = GameCubit(level: sampleLevel(24), host: FakeHost());
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          appShell(
            strings: const PseudoL10nDelegate(),
            locale: locale,
            child: BlocProvider.value(
              value: cubit,
              child: GameplayScreen(
                coins: 860,
                callbacks: GameplayCallbacks(
                  onExit: () {},
                  onNext: (_) {},
                  onReplay: () {},
                  nextLabel: stretch('Next sheet · DWG 025'),
                  dailyInvite: BpDailyStrip(date: DateTime(2026, 10, 15), streak: 0, done: false, showBody: true, onPressed: () {}),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        cubit.level.solution!.forEach(cubit.tapScrew);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size $locale');
        final strip = tester.getRect(find.byType(BpDailyStrip));
        expect(strip.height, greaterThanOrEqualTo(48));
        expect(strip.top, greaterThan(0));
        await cubit.close();
      }
    }
  });

  testWidgets('screen readers hear the sheet and the streak', (tester) async {
    useDesignFrame(tester);
    await tester.pumpWidget(
      appShell(child: Scaffold(body: BpDailyStrip(date: DateTime(2026, 10, 15), streak: 3, done: false, onPressed: () {}))),
    );
    final l = AppLocalizations.of(tester.element(find.byType(BpDailyStrip)));
    expect(find.bySemanticsLabel('${l.dailySheet}, D-288, Saddle, 3-day streak'), findsOneWidget);
  });
}

class _BannerAds implements AdsPort {
  const _BannerAds();
  @override
  bool get rewardedAvailable => false;
  @override
  Future<bool> showRewarded({required String placement}) async => false;
  @override
  Future<void> maybeShowInterstitial({required int levelId}) async {}
  @override
  Widget? menuBanner() => const SizedBox(height: 60);
  @override
  bool get privacyOptionsRequired => false;
  @override
  Future<void> showPrivacyOptions() async {}
}
