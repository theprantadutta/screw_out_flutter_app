import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screw_out/core/di/injection.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/presentation/bloc/game/game_cubit.dart';
import 'package:screw_out/router/app_router.dart';
import 'package:screw_out/router/routes.dart';
import 'package:screw_out/screens/gameplay/gameplay_screen.dart';
import 'package:screw_out/screens/gameplay/widgets/gift_promise.dart';
import 'package:screw_out/screens/home/home_screen.dart';
import 'package:screw_out/services/ports.dart';
import 'package:screw_out/services/sync/pull_merger.dart';
import 'package:screw_out/services/welcome_gift.dart';
import 'package:screw_out/widgets/bp/bp_daily_strip.dart';
import 'package:screw_out/widgets/bp/bp_gift_strip.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/harness.dart';
import '../helpers/pseudo_text.dart';
import '../helpers/screen_harness.dart';

/// The first-week gift: promised on day one, collected once on a later day.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    if (getIt.isRegistered<ReminderAsk>()) await getIt.unregister<ReminderAsk>();
  });

  Future<void> idle(WidgetTester tester, [int ms = 600]) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(Duration(milliseconds: ms));
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// [cleared] sheets, the first one [daysAgo] days ago.
  Future<ScreenEnv> player({required int cleared, required DateTime firstClear, Set<int> dailyDone = const {}}) async {
    final env = await ScreenEnv.create(cleared: cleared, mastered: 0, coins: 100, dailyDone: dailyDone);
    await env.db.update(env.db.levelClears).write(LevelClearsCompanion(firstClearedAt: Value(firstClear.toUtc())));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    return env;
  }

  group('when it is waiting', () {
    late ScreenEnv env;
    final first = DateTime(2026, 11, 24, 21);
    tearDown(() => env.dispose());

    test('from the next calendar day, for a week, then never', () async {
      env = await player(cleared: 1, firstClear: first);
      final p = await env.progress.snapshot();
      expect(WelcomeGift.readyAt(p, DateTime(2026, 11, 24, 23, 59)), isFalse);
      expect(WelcomeGift.readyAt(p, DateTime(2026, 11, 25, 0, 1)), isTrue);
      expect(WelcomeGift.readyAt(p, DateTime(2026, 12, 1, 23)), isTrue);
      expect(WelcomeGift.readyAt(p, DateTime(2026, 12, 2)), isFalse);
      expect(WelcomeGift.readyAt(p, DateTime(2026, 11, 20)), isFalse, reason: 'clock set back');
    });

    test('pays 50 once, and queues the item and the coins for sync', () async {
      env = await player(cleared: 4, firstClear: first);
      final day2 = DateTime(2026, 11, 25, 9);
      final both = await Future.wait([env.progress.claimWelcomeGift(day2), env.progress.claimWelcomeGift(day2)]);
      expect(both.where((ok) => ok), hasLength(1));
      final p = await env.progress.snapshot();
      expect(p.coins, 150);
      expect(p.welcomeGiftTaken, isTrue);
      final queued = await env.db.select(env.db.syncQueue).get();
      expect(queued.where((q) => q.entityKey == 'welcome_gift:1'), hasLength(1));
      expect(await env.progress.claimWelcomeGift(DateTime(2026, 11, 26)), isFalse);
    });

    test('an account that collected it elsewhere is not paid twice', () async {
      env = await player(cleared: 4, firstClear: first);
      await env.progress.claimWelcomeGift(DateTime(2026, 11, 25, 9));
      await PullMerger(env.db).apply({
        'unlocked_items': [
          {'item_type': 'welcome_gift', 'item_id': '1', 'unlocked_by': 'reward', 'unlocked_at': '2026-10-02T08:00:00Z'},
        ],
        'coins': {'balance': 300, 'updated_at': '2026-10-02T08:00:00Z'},
      });
      expect((await env.progress.snapshot()).coins, 300);
      final ledger = await env.db.select(env.db.coinTransactions).get();
      expect(ledger.where((t) => t.reason == WelcomeGift.reason), isEmpty);
    });

    test("this device's own claim coming back keeps its coins", () async {
      env = await player(cleared: 4, firstClear: first);
      await env.progress.claimWelcomeGift(DateTime(2026, 11, 25, 9));
      final mine = (await env.db.select(env.db.unlockedItems).get()).singleWhere((i) => i.itemType == WelcomeGift.itemType);
      await PullMerger(env.db).apply({
        'unlocked_items': [
          {
            'item_type': 'welcome_gift',
            'item_id': '1',
            'unlocked_by': 'reward',
            'unlocked_at': mine.unlockedAt.toUtc().toIso8601String(),
          },
        ],
        'coins': {'balance': 300, 'updated_at': '2026-10-02T08:00:00Z'},
      });
      expect((await env.progress.snapshot()).coins, 350);
    });
  });

  group('result card', () {
    Future<void> winSheet(WidgetTester tester, int id, {DateTime? firstClear}) async {
      useDesignFrame(tester);
      final env = (await tester.runAsync(() => player(cleared: id - 1, firstClear: firstClear ?? DateTime.now())))!;
      addTearDown(() => tester.runAsync(env.dispose));
      final router = createAppRouter(ready: Future.value(), initialLocation: AppRoutes.playPath(id));
      addTearDown(router.dispose);
      await tester.pumpWidget(env.wrap(const SizedBox(), router: router));
      await idle(tester);
      await idle(tester);
      final cubit = tester.element(find.byType(GameplayScreen)).read<GameCubit>();
      cubit.level.solution!.forEach(cubit.tapScrew);
      for (var i = 0; i < 4; i++) {
        await idle(tester, 20);
      }
      await idle(tester, 2000);
      await idle(tester, 1500);
      expect(cubit.state.overlay, GameOverlay.won);
    }

    testWidgets('sheet 3 promises it and offers the reminder; yes asks the phone once', (tester) async {
      final ask = _FakeAsk();
      getIt.registerSingleton<ReminderAsk>(ask);
      await winSheet(tester, 3);
      expect(find.byType(GiftPromise), findsOneWidget);
      expect(ask.shown, 1);
      await tester.tap(find.text('Tap for one quiet reminder.'));
      await idle(tester);
      expect(find.text('Reminder set.'), findsOneWidget);
      await tester.tap(find.byType(GiftPromise));
      await idle(tester);
      expect(ask.accepted, 1);
    });

    testWidgets('a no from the phone still leaves the promise', (tester) async {
      getIt.registerSingleton<ReminderAsk>(_FakeAsk(allow: false));
      await winSheet(tester, 3);
      await tester.tap(find.text('Tap for one quiet reminder.'));
      await idle(tester);
      expect(find.text('Come back any day this week to collect them.'), findsOneWidget);
    });

    testWidgets('nothing to ask: the promise alone', (tester) async {
      final ask = _FakeAsk(can: false);
      getIt.registerSingleton<ReminderAsk>(ask);
      await winSheet(tester, 3);
      expect(find.text('Come back any day this week to collect them.'), findsOneWidget);
      expect(ask.shown, 0);
    });

    testWidgets('not on sheet 2', (tester) async {
      await winSheet(tester, 2);
      expect(find.byType(GiftPromise), findsNothing);
    });

    testWidgets('not twice', (tester) async {
      await WelcomeGift.markPromised();
      await winSheet(tester, 4);
      expect(find.byType(GiftPromise), findsNothing);
    });

    testWidgets('not after day one', (tester) async {
      await winSheet(tester, 4, firstClear: DateTime.now().subtract(const Duration(days: 2)));
      expect(find.byType(GiftPromise), findsNothing);
    });

    testWidgets('fits every frame, long text, LTR and RTL', (tester) async {
      for (final size in _frames.values) {
        for (final locale in const [Locale('en'), Locale('ar')]) {
          _frame(tester, size);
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
                    extraRow: GiftPromise(onRemind: () async => true),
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
          expect(tester.getRect(find.byType(BpGiftStrip)).top, greaterThan(0));
          await cubit.close();
        }
      }
    });
  });

  group('home', () {
    testWidgets('one tap collects it, then the daily row is back', (tester) async {
      useDesignFrame(tester);
      final env = (await tester.runAsync(() => player(cleared: 4, firstClear: DateTime(2026, 11, 24, 12))))!;
      addTearDown(() => tester.runAsync(env.dispose));
      await tester.pumpWidget(env.wrap(HomeScreen(today: DateTime(2026, 11, 25, 9))));
      await settle(tester);
      expect(find.text('50 coins on the bench'), findsOneWidget);
      expect(find.byType(BpDayTile), findsOneWidget, reason: 'the daily keeps an entry');
      await tester.tap(find.byType(BpGiftStrip));
      await idle(tester);
      await idle(tester);
      expect(find.byType(BpGiftStrip), findsNothing);
      expect(find.text('+50 coins. DWG 005 is next.'), findsOneWidget);
      expect(env.progressCubit.state.coins, 150);
      await idle(tester, 6000); // let the toast go
    });

    for (final MapEntry(key: name, value: size) in _frames.entries) {
      for (final banner in [false, true]) {
        for (final locale in const [Locale('en'), Locale('ar')]) {
          testWidgets('$name, $locale${banner ? ', banner' : ''}: the gift fits with long text', (tester) async {
            _frame(tester, size);
            final env = (await tester.runAsync(() => player(cleared: 4, firstClear: DateTime(2026, 11, 24, 12))))!;
            if (banner) env.ads = const _BannerAds();
            addTearDown(() => tester.runAsync(env.dispose));
            await tester.pumpWidget(
              env.wrap(HomeScreen(today: DateTime(2026, 11, 25)), strings: const PseudoL10nDelegate(), locale: locale),
            );
            await settle(tester);
            expect(tester.takeException(), isNull);
            // A small phone has no room for the row: a button collects it.
            final small = size.height - (banner ? 60 : 0) < 700;
            expect(find.byType(BpGiftStrip), small ? findsNothing : findsOneWidget);
            expect(find.byType(BpDayTile), small ? findsNothing : findsOneWidget);
            expect(find.byIcon(Symbols.redeem_sharp), findsOneWidget);
          });
        }
      }
    }
  });
}

const _frames = {
  'small phone': Size(360, 640),
  'phone': Size(360, 780),
  'tall phone': Size(360, 800),
  'tablet': Size(800, 1280),
};

void _frame(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.padding = const FakeViewPadding(top: 76, bottom: 40);
  addTearDown(tester.view.reset);
}

class _FakeAsk implements ReminderAsk {
  _FakeAsk({this.can = true, this.allow = true});
  final bool can;
  final bool allow;
  int shown = 0;
  int accepted = 0;
  @override
  Future<bool> canAsk() async => can;
  @override
  Future<void> offerShown() async => shown++;
  @override
  Future<bool> accept() async {
    accepted++;
    return allow;
  }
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
