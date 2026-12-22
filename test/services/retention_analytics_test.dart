import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/presentation/bloc/game/game_cubit.dart';
import 'package:screw_out/services/ads/ad_gate.dart';
import 'package:screw_out/services/ads/ad_load_stats.dart';
import 'package:screw_out/services/analytics/analytics.dart';
import 'package:screw_out/services/analytics/player_journey.dart';
import 'package:screw_out/services/analytics/retention_events.dart';
import 'package:screw_out/services/notifications/notification_service.dart';
import 'package:screw_out/services/ports.dart';
import 'package:screw_out/services/progress_service.dart';

import '../helpers/harness.dart';

/// Records what the app sends to GA4.
class RecordingAnalytics implements AnalyticsPort {
  final events = <({String name, Map<String, Object?> params})>[];
  final userProperties = <String, String?>{};

  Iterable<Map<String, Object?>> named(String name) => events.where((e) => e.name == name).map((e) => e.params);

  @override
  void track(String event, [Map<String, Object?> params = const {}]) => events.add((name: event, params: params));

  @override
  void screen(String name) {}

  @override
  void setUserProperty(String name, String? value) => userProperties[name] = value;
}

class _PlainClient implements AnalyticsClient {
  @override
  void track(String event, Map<String, Object?> params) {}
  @override
  void screen(String name) {}
}

class _PropsClient extends _PlainClient implements UserPropertyClient {
  final props = <String, String?>{};
  @override
  void setUserProperty(String name, String? value) => props[name] = value;
}

Iterable<Map<String, Object?>> _named(FakeHost host, String name) =>
    host.tracked.where((e) => e.name == name).map((e) => e.params);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('RetentionEvents', () {
    test('every event and param stays inside GA4 limits and off reserved names', () {
      final rec = RecordingAnalytics();
      final e = RetentionEvents.of(rec);
      const facts = LevelFacts(levelId: 1, chapter: 1, isDaily: false, sheetNumber: 1, moves: 0, durationSeconds: 0);
      e
        ..levelStarted(facts, resumed: false)
        ..levelCompleted(facts, timeMs: 1, mastered: true, usedRescue: false, resumed: false)
        ..levelAbandoned(facts, reason: AbandonReason.quitToMenu)
        ..firstInput(levelId: 1, sheetNumber: 1, secondsSinceStart: 1.25, result: 'removed')
        ..levelRestarted(const {'level_id': 1})
        ..stuck(const {'level_id': 1})
        ..blockedTap(const {'level_id': 1}, screw: 'A-1')
        ..undoUsed(const {'level_id': 1})
        ..hintUsed(const {'level_id': 1}, rewind: 0)
        ..rescueUsed(const {'level_id': 1}, via: 'ad')
        ..tutorialStarted()
        ..tutorialCompleted(reason: 'skipped')
        ..interstitialDecision(outcome: 'cadence', levelId: 20)
        ..adLoadStats(format: 'interstitial', requests: 2, filled: 1, failed: 1, topErrorCode: 3)
        ..notificationPermission(stage: 'soft_shown', placement: 'third_clear')
        ..pushOpened(pushType: 'daily_reminder', coldStart: true, ageMinutes: 5)
        ..themeBoughtWithCoins(themeId: 'graphite', price: 500)
        ..streakBroken(previousStreak: 4)
        ..leagueViewed(status: 'active', tier: 2, rank: 3, groupSize: 7)
        ..leagueResultShown(outcome: 'promoted', tier: 3, rank: 1, groupSize: 7, prizeCoins: 150)
        ..leagueResultCollected(outcome: 'promoted', prizeCoins: 150)
        ..playUpdate(PlayUpdateStage.immediateResult, result: 'inAppUpdateFailed')
        ..iosUpdate(IosUpdateStage.requiredStore);
      const reserved = {
        'ad_activeview', 'ad_click', 'ad_exposure', 'ad_query', 'ad_reward', 'adunit_exposure', 'app_background',
        'app_clear_data', 'app_exception', 'app_remove', 'app_store_refund', 'app_store_subscription_cancel',
        'app_store_subscription_convert', 'app_store_subscription_renew', 'app_update', 'app_upgrade',
        'dynamic_link_app_open', 'dynamic_link_app_update', 'dynamic_link_first_open', 'error', 'first_open',
        'first_visit', 'in_app_purchase', 'notification_dismiss', 'notification_foreground', 'notification_open',
        'notification_receive', 'os_update', 'session_start', 'session_start_with_rollout', 'user_engagement',
        'screen_view',
      };
      expect(rec.events, hasLength(23));
      for (final ev in rec.events) {
        expect(ev.name.length, lessThanOrEqualTo(40), reason: ev.name);
        expect(RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(ev.name), isTrue, reason: ev.name);
        expect(reserved, isNot(contains(ev.name)));
        expect(ev.name.startsWith(RegExp('firebase_|google_|ga_')), isFalse);
        expect(ev.params.length, lessThanOrEqualTo(25), reason: ev.name);
        for (final MapEntry(:key, :value) in ev.params.entries) {
          expect(key.length, lessThanOrEqualTo(40), reason: key);
          expect(key.startsWith(RegExp('firebase_|google_|ga_')), isFalse);
          if (value is String) expect(value.length, lessThanOrEqualTo(100));
        }
      }
      expect(rec.named('first_input').single['seconds_since_start'], 1.3);
      expect(rec.named('play_update').single, {'stage': 'immediate_result', 'result': 'inAppUpdateFailed'});
      expect(rec.named('ios_update').single, {'stage': 'required_store'});
    });

    test('user properties: install week, onboarding, notification permission', () {
      final rec = RecordingAnalytics();
      RetentionEvents.of(rec)
        ..setInstallWeek('2026-W50')
        ..setOnboardingDone(true)
        ..setNotificationPermission('granted')
        ..setInstallSource('play');
      expect(rec.userProperties, {
        'install_week': '2026-W50',
        'onboarding_done': '1',
        'notif_permission': 'granted',
        'install_source': 'play',
      });
      for (final name in rec.userProperties.keys) {
        expect(name.length, lessThanOrEqualTo(24));
      }
    });

    test('the facade sends user properties only to clients that keep them', () {
      final props = _PropsClient();
      AnalyticsFacade([_PlainClient(), props]).setUserProperty('onboarding_done', '1');
      expect(props.props, {'onboarding_done': '1'});
    });

    test('ISO week labels', () {
      expect(isoWeekLabel(DateTime(2026, 12, 11)), '2026-W50');
      expect(isoWeekLabel(DateTime(2021, 1, 1)), '2020-W53');
      expect(isoWeekLabel(DateTime(2024, 12, 30)), '2025-W01');
    });
  });

  group('level funnel', () {
    test('started = completed + abandoned, with lifetime sheet numbers', () async {
      final journey = PlayerJourney.memory();
      final host = FakeHost();

      // Sheet 1: cleared.
      final one = sampleLevel(1);
      final a = GameCubit(level: one, host: host, journey: journey)..tapScrew(one.screws.first.id);
      await _settle();
      await a.close();

      // Sheet 2: one tap, then back to the menu.
      final twelve = sampleLevel(12);
      final b = GameCubit(level: twelve, host: host, journey: journey)..tapScrew(twelve.screws.first.id);
      await b.close();

      // Sheet 3: restarted in place, then left. Still one visit.
      final c = GameCubit(level: sampleLevel(24), host: host, journey: journey)
        ..tapScrew(sampleLevel(24).screws.first.id)
        ..restart();
      await c.close();

      final started = _named(host, 'level_started').toList();
      final completed = _named(host, 'level_completed').toList();
      final abandoned = _named(host, 'level_abandoned').toList();
      expect(started, hasLength(3));
      expect(completed.length + abandoned.length, started.length);
      expect([for (final s in started) s['sheet_number']], [1, 2, 3]);
      expect(started.every((s) => s['onboarding'] == true), isTrue);
      expect(started.first, containsPair('level_id', 1));
      expect(started.first, containsPair('resumed', false));
      expect(started.first, containsPair('chapter', one.chapter));
      expect(started.first, containsPair('is_daily', false));

      final done = completed.single;
      expect(done['sheet_number'], 1);
      expect(done['moves'], 1);
      expect(done['used_rescue'], false);
      expect(done['hints_used'], 0);
      expect(done['undos'], 0);
      // Telemetry's params are still there.
      expect(done.keys, containsAll(['level_id', 'daily', 'moves', 'time_ms', 'mastered', 'duration_seconds']));

      expect(abandoned.map((x) => x['reason']), ['quit_to_menu', 'quit_to_menu']);
      expect(abandoned.first['moves'], 1);
      expect(abandoned.last['restarts'], 1);
      expect(host.events, contains('level_restarted'));
      expect(journey.onboardingDone, isTrue);
      expect(journey.takeStaleSheet(), isNull);
    });

    test('a resumed sheet keeps its number and counts as a new visit', () async {
      final journey = PlayerJourney.memory();
      final host = FakeHost();
      final level = sampleLevel(12);
      final first = GameCubit(level: level, host: host, journey: journey)..tapScrew(level.screws.first.id);
      await first.close();
      final saved = host.saved.last;
      final again = GameCubit(level: level, host: host, journey: journey, resume: saved);
      await again.close();
      final started = _named(host, 'level_started').toList();
      expect([for (final s in started) s['sheet_number']], [1, 1]);
      expect(started.last['resumed'], true);
      expect(journey.sheetsStarted, 1);
      expect(_named(host, 'level_abandoned'), hasLength(2));
    });

    test('hints and undos are counted on the completion', () async {
      final host = FakeHost();
      final level = sampleLevel(1);
      final cubit = GameCubit(level: level, host: host, journey: PlayerJourney.memory())..requestHint();
      cubit.tapScrew(level.screws.first.id);
      await _settle();
      expect(_named(host, 'level_completed').single['hints_used'], 1);
      await cubit.close();
    });

    test('a sheet the app was killed on is reported at the next launch', () async {
      final store = MemoryJourneyStore();
      final host = FakeHost();
      final level = sampleLevel(12);
      // Never closed: the app is killed with the sheet open.
      GameCubit(level: level, host: host, journey: PlayerJourney(store))
        ..tapScrew(level.screws.first.id)
        ..onBackground();

      final rec = RecordingAnalytics();
      reportRetentionLaunch(
        journey: PlayerJourney(store),
        events: RetentionEvents.of(rec),
        installedAt: DateTime(2026, 12, 11),
        sheetsCleared: 0,
      );
      final killed = rec.named('level_abandoned').single;
      expect(killed['reason'], 'background_kill');
      expect(killed['level_id'], 12);
      expect(killed['sheet_number'], 1);
      expect(killed['moves'], 1);
      expect(rec.userProperties['install_week'], '2026-W50');
      expect(rec.userProperties['onboarding_done'], '0');

      // Reported once only.
      final again = RecordingAnalytics();
      reportRetentionLaunch(
        journey: PlayerJourney(store),
        events: RetentionEvents.of(again),
        installedAt: DateTime(2026, 12, 11),
        sheetsCleared: 0,
      );
      expect(again.named('level_abandoned'), isEmpty);
    });

    test('the next sheet opening before the old one closes keeps its marker', () async {
      final journey = PlayerJourney.memory();
      final host = FakeHost();
      final old = GameCubit(level: sampleLevel(12), host: host, journey: journey);
      final next = GameCubit(level: sampleLevel(24), host: host, journey: journey);
      await old.close();
      final stale = journey.takeStaleSheet();
      expect(stale?.levelId, 24);
      await next.close();
    });

    test('existing players are seeded from their clears, not counted as new', () {
      final store = MemoryJourneyStore();
      final rec = RecordingAnalytics();
      reportRetentionLaunch(
        journey: PlayerJourney(store),
        events: RetentionEvents.of(rec),
        installedAt: DateTime(2026, 12, 11),
        sheetsCleared: 10,
        firstClearAt: DateTime(2026, 11, 2),
      );
      expect(rec.userProperties['onboarding_done'], '1');
      expect(rec.userProperties['install_week'], '2026-W45');
      final host = FakeHost();
      final cubit = GameCubit(level: sampleLevel(12), host: host, journey: PlayerJourney(store));
      expect(_named(host, 'level_started').single['sheet_number'], 11);
      expect(_named(host, 'level_started').single['onboarding'], false);
      cubit.close();
    });

    test('onboarding_done is set once the third sheet ends', () async {
      final rec = RecordingAnalytics();
      final journey = PlayerJourney.memory();
      reportRetentionLaunch(
        journey: journey,
        events: RetentionEvents.of(rec),
        installedAt: DateTime(2026, 12, 11),
        sheetsCleared: 0,
      );
      final host = FakeHost();
      for (var i = 0; i < 2; i++) {
        await GameCubit(level: sampleLevel(12), host: host, journey: journey).close();
      }
      expect(rec.userProperties['onboarding_done'], '0');
      await GameCubit(level: sampleLevel(12), host: host, journey: journey).close();
      expect(rec.userProperties['onboarding_done'], '1');
    });
  });

  group('first_input', () {
    test('only on the first tap of each of the first three sheets', () async {
      final journey = PlayerJourney.memory();
      final host = FakeHost();
      final level = sampleLevel(12);
      for (var sheet = 1; sheet <= 4; sheet++) {
        final cubit = GameCubit(level: level, host: host, journey: journey)
          ..tapScrew(level.screws.first.id)
          ..tapScrew(level.screws.last.id);
        await cubit.close();
      }
      final inputs = _named(host, 'first_input').toList();
      expect([for (final i in inputs) i['sheet_number']], [1, 2, 3]);
      for (final i in inputs) {
        expect(i['seconds_since_start'], isA<double>());
        expect(i['result'], isIn(['removed', 'blocked', 'tray_full']));
        expect(i['level_id'], 12);
      }
    });

    test('not for a resumed sheet that already has moves', () async {
      final journey = PlayerJourney.memory();
      final host = FakeHost();
      final level = sampleLevel(12);
      final first = GameCubit(level: level, host: host, journey: journey)..tapScrew(level.screws.first.id);
      await first.close();
      final resumed = GameCubit(level: level, host: host, journey: journey, resume: host.saved.last)
        ..tapScrew(level.screws.last.id);
      await resumed.close();
      expect(_named(host, 'first_input'), hasLength(1));
    });
  });

  group('interstitial_decision', () {
    InterstitialOutcome decide({
      bool noAds = false,
      bool adsEnabled = true,
      bool loaded = true,
      bool daily = false,
      int level = 20,
      int clears = 20,
      int session = 2,
      int since = 5,
      int msLast = 1 << 30,
      int msAny = 1 << 30,
    }) => AdGate.interstitialDecision(
      noAds: noAds,
      adsEnabled: adsEnabled,
      loaded: loaded,
      isDaily: daily,
      levelId: level,
      clearsThisInstall: clears,
      sessionNumber: session,
      completionsSinceLastAd: since,
      msSinceLastInterstitial: msLast,
      msSinceAnyFullScreenAd: msAny,
    );

    test('names the rule that kept the slot empty', () {
      expect(decide(), InterstitialOutcome.shown);
      expect(decide(noAds: true), InterstitialOutcome.adsOff);
      expect(decide(adsEnabled: false), InterstitialOutcome.adsOff);
      expect(decide(daily: true), InterstitialOutcome.daily);
      expect(decide(level: 15), InterstitialOutcome.tooFewClears);
      expect(decide(clears: 14), InterstitialOutcome.tooFewClears);
      expect(decide(session: 1), InterstitialOutcome.firstSession);
      expect(decide(since: 4), InterstitialOutcome.cadence);
      expect(decide(msLast: 60 * 1000), InterstitialOutcome.gap);
      expect(decide(msAny: 60 * 1000), InterstitialOutcome.gap);
      expect(decide(loaded: false), InterstitialOutcome.notLoaded);
      // Not loaded only counts ads every other rule allowed.
      expect(decide(loaded: false, since: 1), InterstitialOutcome.cadence);
    });

    test('the boolean gate agrees with the decision', () {
      expect(
        AdGate.interstitial(
          noAds: false,
          adsEnabled: true,
          loaded: false,
          isDaily: false,
          levelId: 20,
          clearsThisInstall: 20,
          sessionNumber: 2,
          completionsSinceLastAd: 5,
          msSinceLastInterstitial: 1 << 30,
          msSinceAnyFullScreenAd: 1 << 30,
        ),
        isFalse,
      );
    });

    test('wire values', () {
      expect(InterstitialOutcome.values.map((o) => o.wire), [
        'shown', 'ads_off', 'daily', 'too_few_clears', 'first_session', 'cadence', 'gap', 'not_loaded',
      ]);
    });
  });

  group('ad_load_stats', () {
    test('one aggregated event per format per session', () {
      final rec = RecordingAnalytics();
      final events = RetentionEvents.of(rec);
      final stats = AdLoadStats()
        ..requested('interstitial')
        ..failed('interstitial', 3)
        ..requested('interstitial')
        ..failed('interstitial', 3)
        ..requested('interstitial')
        ..failed('interstitial', 1)
        ..requested('interstitial')
        ..filled('interstitial')
        ..requested('rewarded')
        ..filled('rewarded');
      stats.flush(events);
      final sent = rec.named('ad_load_stats').toList();
      expect(sent, hasLength(2));
      expect(sent.firstWhere((e) => e['format'] == 'interstitial'), {
        'format': 'interstitial',
        'requests': 4,
        'filled': 1,
        'failed': 3,
        'top_error_code': 3,
      });
      expect(sent.firstWhere((e) => e['format'] == 'rewarded').containsKey('top_error_code'), isFalse);

      // Nothing new: nothing sent.
      stats.flush(events);
      expect(rec.named('ad_load_stats'), hasLength(2));
      stats
        ..requested('banner')
        ..failed('banner', 2)
        ..flush(events);
      expect(rec.named('ad_load_stats'), hasLength(3));
    });
  });

  group('notifications', () {
    Future<List<String>> run({required bool? soft, bool os = true}) async {
      final rec = RecordingAnalytics();
      var asked = false;
      await NotificationService.runPermissionFlow(
        events: RetentionEvents.of(rec),
        placement: 'third_clear',
        softAsk: () async => soft,
        osRequest: () async {
          asked = true;
          return os;
        },
      );
      expect(asked, soft == true);
      expect(rec.events.every((e) => e.params['placement'] == 'third_clear'), isTrue);
      return [for (final e in rec.named('notification_permission')) e['stage']! as String];
    }

    test('notification_permission stages', () async {
      expect(await run(soft: true), ['soft_shown', 'soft_accepted', 'os_granted']);
      expect(await run(soft: true, os: false), ['soft_shown', 'soft_accepted', 'os_denied']);
      expect(await run(soft: false), ['soft_shown', 'soft_declined']);
      expect(await run(soft: null), ['soft_shown', 'soft_declined']);
    });

    test('notif_permission state', () {
      expect(NotificationService.permissionState(enabled: true, asked: false), 'granted');
      expect(NotificationService.permissionState(enabled: false, asked: true), 'denied');
      expect(NotificationService.permissionState(enabled: false, asked: false), 'unknown');
    });

    test('push_opened: type, cold start and age', () {
      final rec = RecordingAnalytics();
      final events = RetentionEvents.of(rec);
      final now = DateTime(2026, 12, 11, 19, 30);
      NotificationService.reportPushOpened(
        events,
        {'type': 'daily_reminder', 'nav_route': '/daily', 'fire_at': DateTime(2026, 12, 11, 19).millisecondsSinceEpoch},
        coldStart: true,
        now: now,
      );
      NotificationService.reportPushOpened(
        events,
        {'type': 'win_back'},
        coldStart: false,
        sentAt: now.subtract(const Duration(minutes: 90)),
        now: now,
      );
      NotificationService.reportPushOpened(events, {'nav_route': '/home'}, coldStart: false, now: now);
      expect(rec.named('push_opened').toList(), [
        {'push_type': 'daily_reminder', 'cold_start': true, 'age_minutes': 30},
        {'push_type': 'win_back', 'cold_start': false, 'age_minutes': 90},
        {'push_type': 'unknown', 'cold_start': false},
      ]);
    });
  });

  group('economy', () {
    test('streak_broken knows the streak that ended', () {
      // 1st to 4th done, 5th and 6th missed, the 7th played.
      final done = {20261201, 20261202, 20261203, 20261204};
      expect(previousStreakBefore(done, 20261207), 4);
      // Yesterday done: the streak continues.
      expect(previousStreakBefore({...done, 20261206}, 20261207), isNull);
      // First daily ever: nothing broke.
      expect(previousStreakBefore({}, 20261207), isNull);
    });
  });

  test('NoAnalytics accepts user properties', () {
    expect(() => const NoAnalytics().setUserProperty('install_week', '2026-W50'), returnsNormally);
  });
}
