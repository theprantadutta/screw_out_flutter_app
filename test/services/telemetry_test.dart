import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/core/network/api_service.dart';
import 'package:screw_out/core/network/connectivity_service.dart';
import 'package:screw_out/core/network/install_identity.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/services/analytics/telemetry.dart';

class _FakeApi extends ApiService {
  _FakeApi() : super(ConnectivityService());

  final batches = <Map<String, dynamic>>[];
  ApiResult<Map<String, dynamic>> reply = ApiResult.success(const {});

  @override
  Future<ApiResult<Map<String, dynamic>>> telemetryBatch(Map<String, dynamic> body) async {
    batches.add(jsonDecode(jsonEncode(body)) as Map<String, dynamic>);
    return reply;
  }
}

void main() {
  late AppDatabase db;
  late DateTime now;
  DateTime clock() => now;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    now = DateTime(2026, 12, 10, 18);
    InstallIdentity.current = InstallIdentity(
      installId: '8f3c0d4e-1111-4222-8333-444455556666',
      appVersion: '1.2.0',
      build: 30,
      platform: 'android',
      installedAt: DateTime.utc(2026, 12, 1),
    );
  });

  tearDown(() async {
    InstallIdentity.resetForTest();
    await db.close();
  });

  group('session counters', () {
    test('count fresh starts only, split campaign and daily, and track campaign progress', () {
      final r = TelemetryRecorder(db, clock: clock);
      r.track('level_started', {'level_id': 4, 'resumed': false});
      r.track('level_completed', {'level_id': 4, 'daily': false, 'moves': 9, 'time_ms': 40000});
      r.track('level_started', {'level_id': 5, 'resumed': true}); // a resumed save
      r.track('level_started', {'level_id': 20261210, 'resumed': false}); // daily (date key)
      r.track('stuck', {'level_id': 20261210, 'daily': true});
      r.track('undo_used', {'level_id': 20261210, 'daily': true});
      r.track('hint_used', {'level_id': 20261210, 'daily': true});

      expect(r.counters['levels_started'], 1);
      expect(r.counters['daily_started'], 1);
      expect(r.counters['levels_completed'], 1);
      expect(r.counters['play_ms'], 40000);
      expect(r.counters['stuck_count'], 1);
      expect(r.counters['undos_used'], 1);
      expect(r.counters['hints_used'], 1);
      // Highest campaign sheet started; daily date keys never count.
      expect(r.counters['max_level_reached'], 5);
    });

    test('an attempt left open when another sheet starts is abandoned', () {
      final r = TelemetryRecorder(db, clock: clock);
      r.track('level_started', {'level_id': 7, 'resumed': false});
      r.track('level_started', {'level_id': 8, 'resumed': false}); // 7 left unfinished
      r.track('level_completed', {'level_id': 8, 'daily': false});
      r.track('level_started', {'level_id': 9, 'resumed': false}); // 8 finished: not abandoned
      r.track('level_restarted', {'level_id': 9, 'daily': false});
      r.track('level_started', {'level_id': 10, 'resumed': false}); // restart closed 9's attempt

      expect(r.counters['levels_abandoned'], 1);
      expect(r.counters['levels_started'], 4);
    });

    test('tutorial, ads, purchases and store views', () {
      final r = TelemetryRecorder(db, clock: clock);
      r.track('tutorial_started', {});
      r.track('tutorial_completed', {});
      r.track('ad_impression', {'format': 'interstitial'});
      r.track('ad_impression', {'format': 'banner'});
      r.track('ad_impression', {'format': 'native'}); // unknown format: ignored
      r.track('purchase_started', {'product_id': 'pro_monthly'});
      r.track('remove_ads_purchase', {'product_id': 'remove_ads'});
      r.screen('themes');
      r.screen('home');

      expect(r.counters['tutorial_started'], 1);
      expect(r.counters['tutorial_completed'], 1);
      expect(r.counters['ad_impressions_interstitial'], 1);
      expect(r.counters['ad_impressions_banner'], 1);
      expect(r.counters.containsKey('ad_impressions_native'), isFalse);
      expect(r.counters['purchases_started'], 1);
      expect(r.counters['purchases_completed'], 1);
      expect(r.counters['store_views'], 1);
    });

    test('the session json carries local day, foreground time and counters', () {
      final r = TelemetryRecorder(db, clock: clock);
      r.track('level_started', {'level_id': 3, 'resumed': false});
      now = now.add(const Duration(minutes: 4));
      final j = r.sessionJson();
      expect(j['local_day'], '2026-12-10');
      expect(j['foreground_ms'], 240000);
      expect(j['levels_started'], 1);
      expect(j['app_version'], '1.2.0');
      expect(j['abnormal_end'], isFalse);
    });
  });

  group('sessions', () {
    test('a short break continues the session, a long one or a new day starts another', () {
      final r = TelemetryRecorder(db, clock: clock);
      final first = r.sessionId;
      r.onBackground();
      now = now.add(const Duration(minutes: 10));
      r.onForeground();
      expect(r.sessionId, first);

      r.onBackground();
      now = now.add(const Duration(minutes: 31));
      r.onForeground();
      final second = r.sessionId;
      expect(second, isNot(first));

      // 23:50 -> 00:05: only 15 minutes away, but a new local day.
      now = DateTime(2026, 12, 10, 23, 50);
      r.onBackground();
      now = DateTime(2026, 12, 11, 0, 5);
      r.onForeground();
      expect(r.sessionId, isNot(second));
      expect(r.sessionJson()['local_day'], '2026-12-11');
    });
  });

  test('upgrading a version 2 database adds the session table', () async {
    final dir = await Directory.systemTemp.createTemp('telemetry_migration');
    final file = File('${dir.path}/v2.db');
    final v3 = AppDatabase.forTesting(NativeDatabase(file));
    await v3.select(v3.telemetryEvents).get(); // creates the current schema
    await v3.customStatement('DROP TABLE telemetry_sessions');
    await v3.customStatement('PRAGMA user_version = 2');
    await v3.close();

    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    await upgraded.into(upgraded.telemetrySessions).insert(TelemetrySessionsCompanion.insert(sessionId: 's', json: '{}'));
    expect(await upgraded.select(upgraded.telemetrySessions).get(), hasLength(1));
    await upgraded.close();
    await dir.delete(recursive: true);
  });

  group('uploader', () {
    test('resends earlier sessions until accepted and flags one that never ended', () async {
      final api = _FakeApi();
      // A previous process: one session ended normally, one was cut off.
      await db.into(db.telemetrySessions).insert(
        TelemetrySessionsCompanion.insert(
          sessionId: 'old-ended',
          json: jsonEncode({'session_id': 'old-ended', 'ended_at': '2026-12-09T10:00:00.000Z', 'levels_started': 3}),
        ),
      );
      await db.into(db.telemetrySessions).insert(
        TelemetrySessionsCompanion.insert(
          sessionId: 'old-killed',
          json: jsonEncode({'session_id': 'old-killed', 'levels_started': 2, 'abnormal_end': false}),
        ),
      );
      final r = TelemetryRecorder(db, clock: clock);
      r.track('level_started', {'level_id': 1, 'resumed': false});
      final up = TelemetryUploader(db, api, r);

      api.reply = ApiResult.failed(ApiFailure.offlineOrTransport);
      await up.upload();
      expect(await db.select(db.telemetrySessions).get(), hasLength(3)); // nothing lost

      api.reply = ApiResult.success(const {});
      await up.upload();
      final sent = (api.batches.last['sessions'] as List).cast<Map<String, dynamic>>();
      expect(sent.map((s) => s['session_id']), containsAll(['old-ended', 'old-killed', r.sessionId]));
      expect(sent.firstWhere((s) => s['session_id'] == 'old-killed')['abnormal_end'], isTrue);
      expect(sent.firstWhere((s) => s['session_id'] == 'old-ended')['abnormal_end'], isNull);
      expect(api.batches.last['level_events'], hasLength(1));
      expect(api.batches.last['install_id'], '8f3c0d4e-1111-4222-8333-444455556666');

      // Earlier sessions are gone; the current one stays and keeps growing.
      final left = await db.select(db.telemetrySessions).get();
      expect(left.map((s) => s.sessionId), [r.sessionId]);
      expect(await db.select(db.telemetryEvents).get(), isEmpty);

      // A resend of the same session carries the same cumulative counters.
      await up.upload();
      final again = (api.batches.last['sessions'] as List).single as Map<String, dynamic>;
      expect(again['session_id'], r.sessionId);
      expect(again['levels_started'], 1);
    });

    test('every batch carries the install source, unknown when nobody set one', () async {
      final api = _FakeApi();
      final r = TelemetryRecorder(db, clock: clock);
      await TelemetryUploader(db, api, r, installSource: 'sideload').upload();
      await TelemetryUploader(db, api, r).upload();
      expect(api.batches.map((b) => b['install_source']), ['sideload', 'unknown']);
    });

    test('a Test Lab device records and uploads nothing', () async {
      final api = _FakeApi();
      final r = TelemetryRecorder(db, clock: clock, enabled: false);
      r.track('level_started', {'level_id': 1, 'resumed': false});
      r.screen('themes');
      r.onBackground();
      await TelemetryUploader(db, api, r).upload();

      expect(r.counters, isEmpty);
      expect(api.batches, isEmpty);
      expect(await db.select(db.telemetryEvents).get(), isEmpty);
      expect(await db.select(db.telemetrySessions).get(), isEmpty);
    });
  });
}
