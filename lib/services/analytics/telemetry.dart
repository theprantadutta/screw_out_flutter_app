import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/network/api_service.dart';
import '../../core/network/install_identity.dart';
import '../../data/database/app_database.dart';
import '../app_log.dart';
import '../install_source.dart';
import '../sync/wire_ids.dart';
import 'analytics.dart';

/// Design-metrics and retention telemetry (API_CONTRACT §9).
///
/// Level events are queued in Drift `TelemetryEvents`; the per-session
/// counters live in memory and are snapshotted to `TelemetrySessions` so a
/// session that never got uploaded (offline, process killed) still reaches
/// the server on a later launch. Every counter is cumulative within its
/// session and the server keeps the MAX across resends, so uploading the
/// same session again is harmless.
///
/// Anonymous and device-scoped: the install id (InstallIdentity) is a
/// device-local UUID that is never synced, so guests count too. Nothing
/// personal is recorded. Off entirely on Firebase Test Lab robots
/// ([enabled] false) so they never count as installs.
class TelemetryRecorder implements AnalyticsClient {
  TelemetryRecorder(this._db, {DateTime Function()? clock, this.enabled = true}) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// False on a Firebase Test Lab / Play pre-launch device: nothing is
  /// recorded, stored or uploaded.
  final bool enabled;

  static const _uuid = Uuid();

  /// A new session starts after this long in the background.
  static const sessionGap = Duration(minutes: 30);

  /// Contract level event types and the analytics names they come from.
  static const levelEvents = {
    'level_started',
    'level_completed',
    'level_restarted',
    'hint_used',
    'undo_used',
    'blocked_tap',
    'stuck',
    'rescue_used',
  };

  /// Explicit "left this sheet" events, if the game ever sends one. Without
  /// them an attempt counts as abandoned when another sheet is started
  /// while it is still open.
  static const abandonEvents = {'level_abandoned', 'level_quit'};

  /// Screens that are a store view: the theme shop, plus Settings where
  /// Pro and Remove Ads are sold.
  static const storeScreens = {'themes', 'store', 'shop', 'settings'};

  /// Open attempt per level id (attempt id), until completed or restarted.
  final Map<int, String> _attempts = {};
  late _Session _session = _Session.start(_clock());

  String get sessionId => _session.id;

  @visibleForTesting
  Map<String, int> get counters => Map.unmodifiable(_session.counters);

  @override
  void screen(String name) {
    if (!enabled) return;
    if (storeScreens.any(name.contains)) _bump('store_views');
  }

  @override
  void track(String event, Map<String, Object?> params) {
    if (!enabled) return;
    // Past dailies and weekend sheets are neither campaign levels nor today's
    // daily: counting them would skew both. GA4 still gets them.
    if (params['special'] != null) return;
    final levelId = (params['level_id'] as num?)?.toInt();
    // Daily sheets use date keys (yyyyMMdd) as level ids.
    final daily = params['daily'] == true || (levelId != null && levelId > 19000000);
    final fresh = event == 'level_started' && params['resumed'] != true;

    if (fresh && levelId != null) {
      // Every attempt still open when a new sheet starts was left unfinished.
      if (_attempts.isNotEmpty) _bump('levels_abandoned', _attempts.length);
      _attempts.clear();
    }
    if (abandonEvents.contains(event)) {
      _bump('levels_abandoned');
      if (levelId != null) _attempts.remove(levelId);
      return;
    }

    _count(event, params, daily: daily, fresh: fresh, levelId: levelId);
    if (!levelEvents.contains(event) || levelId == null) return;

    final attempt = _attempts.putIfAbsent(levelId, () => _uuid.v4());
    final row = {
      'kind': 'level',
      'event_id': _uuid.v4(),
      'event_type': event,
      if (daily) 'daily_date': WireIds.dateFromKey(levelId) else 'level_id': levelId,
      'attempt_id': attempt,
      if (params['moves'] is num) 'moves': (params['moves'] as num).toInt(),
      if (params['time_ms'] is num) 'time_ms': (params['time_ms'] as num).toInt(),
      'occurred_at': WireIds.iso(_clock()),
    };
    if (event == 'level_completed' || event == 'level_restarted') _attempts.remove(levelId);
    unawaited(_db.into(_db.telemetryEvents).insert(TelemetryEventsCompanion.insert(json: jsonEncode(row))));
  }

  void _count(String event, Map<String, Object?> params, {required bool daily, required bool fresh, int? levelId}) {
    String? key = switch (event) {
      // A resumed save is the same attempt, not a new start.
      'level_started' when fresh => daily ? 'daily_started' : 'levels_started',
      'level_completed' => daily ? 'daily_completed' : 'levels_completed',
      'level_restarted' => 'levels_restarted',
      'hint_used' => 'hints_used',
      'undo_used' => 'undos_used',
      'rescue_used' => 'rescues_used',
      'stuck' => 'stuck_count',
      'tutorial_started' => 'tutorial_started',
      'tutorial_completed' => 'tutorial_completed',
      'rewarded_ad_completed' => 'rewarded_completed',
      'rewarded_ad_abandoned' => 'rewarded_abandoned',
      'purchase_started' => 'purchases_started',
      'purchase_completed' || 'remove_ads_purchase' => 'purchases_completed',
      _ => null,
    };
    if (event == 'ad_impression') {
      final format = params['format'];
      if (format is String && _adFormats.contains(format)) key = 'ad_impressions_$format';
    }
    if (key != null) _bump(key);
    if (event == 'level_completed' && params['time_ms'] is num) {
      _bump('play_ms', (params['time_ms'] as num).toInt());
    }
    // Campaign progress: the furthest sheet this session reached.
    if (event == 'level_started' && !daily && levelId != null && levelId > (_session.counters['max_level_reached'] ?? 0)) {
      _session.counters['max_level_reached'] = levelId;
    }
  }

  static const _adFormats = {'banner', 'interstitial', 'rewarded', 'app_open'};

  void _bump(String key, [int by = 1]) => _session.counters[key] = (_session.counters[key] ?? 0) + by;

  void onForeground() {
    final ended = _session.endedAt;
    if (ended == null) return;
    final now = _clock();
    // A new session after a long break, or on a new local day (each local
    // day an install is active must show up as its own activity day).
    if (now.difference(ended) > sessionGap || _localDay(now) != _localDay(_session.startedAt)) {
      _session = _Session.start(now);
      _attempts.clear();
    } else {
      _session.resumedAt = now;
      _session.endedAt = null;
    }
  }

  void onBackground() {
    final now = _clock();
    _session.foregroundMs += now.difference(_session.resumedAt).inMilliseconds;
    _session.resumedAt = now;
    _session.endedAt = now;
    unawaited(persist());
  }

  /// Snapshots the current session, so it survives the process.
  Future<void> persist() async {
    if (!enabled) return;
    try {
      await _db
          .into(_db.telemetrySessions)
          .insertOnConflictUpdate(
            TelemetrySessionsCompanion.insert(
              sessionId: _session.id,
              json: jsonEncode(sessionJson()),
              updatedAt: Value(_clock().toUtc()),
            ),
          );
    } on Object catch (e) {
      AppLog.warn('Telemetry session snapshot failed: $e');
    }
  }

  /// Current session as a contract session object.
  Map<String, dynamic> sessionJson() {
    final id = InstallIdentity.current;
    final fg =
        _session.foregroundMs + (_session.endedAt == null ? _clock().difference(_session.resumedAt).inMilliseconds : 0);
    return {
      'session_id': _session.id,
      if (id != null) 'app_version': id.appVersion,
      if (id != null) 'build': id.build,
      'started_at': WireIds.iso(_session.startedAt),
      if (_session.endedAt != null) 'ended_at': WireIds.iso(_session.endedAt!),
      'local_day': _localDay(_session.startedAt),
      'foreground_ms': fg,
      ..._session.counters,
      'abnormal_end': false,
    };
  }

  static String _localDay(DateTime t) {
    final local = t.toLocal();
    return WireIds.dateFromKey(local.year * 10000 + local.month * 100 + local.day);
  }
}

class _Session {
  _Session(this.id, this.startedAt) : resumedAt = startedAt;

  factory _Session.start(DateTime now) => _Session(const Uuid().v4(), now.toUtc());

  final String id;
  final DateTime startedAt;
  DateTime resumedAt;
  DateTime? endedAt;
  int foregroundMs = 0;
  final Map<String, int> counters = {};
}

/// Uploads queued telemetry: up to 500 level events plus the current
/// session and up to [maxStoredSessions] earlier ones per batch. Runs on
/// background and every few minutes; failures just wait for the next try.
class TelemetryUploader {
  TelemetryUploader(this._db, this._api, this._recorder, {this.installSource = InstallSource.unknown});

  final AppDatabase _db;
  final ApiService _api;
  final TelemetryRecorder _recorder;

  /// Tag only ([InstallSource]): the server stores it with the install.
  final String installSource;
  Future<void>? _inFlight;
  Timer? _timer;

  /// The contract allows 50 sessions per batch; one slot is the current one.
  static const maxStoredSessions = 49;

  void start() {
    if (!_recorder.enabled) return;
    _timer ??= Timer.periodic(const Duration(minutes: 5), (_) => unawaited(upload()));
  }

  Future<void> upload() => _inFlight ??= _upload().whenComplete(() => _inFlight = null);

  Future<void> _upload() async {
    if (!_recorder.enabled) return;
    final id = InstallIdentity.current;
    if (id == null) return;
    try {
      await _recorder.persist();
      final current = _recorder.sessionId;
      final rows = await (_db.select(_db.telemetryEvents)
            ..orderBy([(t) => OrderingTerm.asc(t.id)])
            ..limit(500))
          .get();
      final events = <Map<String, dynamic>>[];
      for (final r in rows) {
        final j = (jsonDecode(r.json) as Map).cast<String, dynamic>()..remove('kind');
        events.add(j);
      }

      // Earlier sessions this install never got confirmed. One that never
      // recorded an end was cut off (process killed while in front).
      final stored = await (_db.select(_db.telemetrySessions)
            ..where((t) => t.sessionId.equals(current).not())
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)])
            ..limit(maxStoredSessions))
          .get();
      final sessions = <Map<String, dynamic>>[for (final s in stored) _earlier(s.json), _recorder.sessionJson()];

      final result = await _api.telemetryBatch({
        'install_id': id.installId,
        'app_version': id.appVersion,
        'build': id.build,
        'platform': id.platform,
        'locale': PlatformDispatcher.instance.locale.languageCode,
        'installed_at': WireIds.iso(id.installedAt),
        'install_source': installSource,
        'sessions': sessions,
        'level_events': events,
      });
      if (result.isSuccess || result.failure == ApiFailure.validation) {
        // Accepted, or permanently refused (never retry unchanged). The
        // current session stays stored: it keeps growing and is resent.
        if (rows.isNotEmpty) {
          await (_db.delete(_db.telemetryEvents)..where((t) => t.id.isSmallerOrEqualValue(rows.last.id))).go();
        }
        if (stored.isNotEmpty) {
          await (_db.delete(_db.telemetrySessions)..where((t) => t.sessionId.isIn(stored.map((s) => s.sessionId)))).go();
        }
      }
    } on Object catch (e) {
      AppLog.warn('Telemetry upload failed: $e');
    }
  }

  static Map<String, dynamic> _earlier(String raw) {
    final j = (jsonDecode(raw) as Map).cast<String, dynamic>();
    if (!j.containsKey('ended_at')) j['abnormal_end'] = true;
    return j;
  }

  void dispose() => _timer?.cancel();
}
