import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'retention_events.dart';

/// Device-only facts the GA4 retention events need across launches: the
/// lifetime sheet count (`sheet_number`, `onboarding`), whether onboarding
/// is over, the install week, and the sheet that is open right now (so a
/// sheet the OS killed is reported as `level_abandoned` at the next launch).
///
/// Reads are synchronous; writes go to SharedPreferences in the background.
/// Never synced, never sent anywhere except as the analytics params above.
class PlayerJourney {
  PlayerJourney(this._store);

  /// In-memory only (tests, or a sheet played before storage is ready).
  factory PlayerJourney.memory() => PlayerJourney(MemoryJourneyStore());

  static Future<PlayerJourney> load([SharedPreferences? prefs]) async =>
      PlayerJourney(PrefsJourneyStore(prefs ?? await SharedPreferences.getInstance()));

  final JourneyStore _store;

  static const _kSheets = 'ga_sheets_started';
  static const _kOnboardingDone = 'ga_onboarding_done';
  static const _kInstallWeek = 'ga_install_week';
  static const _kOpenSheet = 'ga_open_sheet';

  /// Called once, when the player's first three sheets are behind them.
  void Function()? onOnboardingDone;

  int _visitSeq = 0;

  int get sheetsStarted => _store.getInt(_kSheets) ?? 0;

  bool get onboardingDone => _store.getInt(_kOnboardingDone) == 1;

  String? get installWeek => _store.getString(_kInstallWeek);

  /// First launch with this build: installs that already cleared sheets
  /// start their count there, so a long-time player's next sheet is not
  /// reported as their first. Does nothing once a count exists.
  void seedIfNew({required int sheetsCleared}) {
    if (_store.getInt(_kSheets) != null) return;
    _store.setInt(_kSheets, sheetsCleared);
    if (sheetsCleared >= LevelFacts.onboardingSheets) _store.setInt(_kOnboardingDone, 1);
  }

  /// A fresh sheet (not a resumed one) starts: its lifetime number.
  int beginSheet() {
    final n = sheetsStarted + 1;
    _store.setInt(_kSheets, n);
    if (n > LevelFacts.onboardingSheets) markOnboardingDone();
    return n;
  }

  /// A sheet ended (cleared or left): onboarding is over after the third.
  void sheetEnded(int sheetNumber) {
    if (sheetNumber >= LevelFacts.onboardingSheets) markOnboardingDone();
  }

  void markOnboardingDone() {
    if (onboardingDone) return;
    _store.setInt(_kOnboardingDone, 1);
    onOnboardingDone?.call();
  }

  /// Keeps the first install week ever computed.
  String ensureInstallWeek(DateTime installedAt) {
    final existing = installWeek;
    if (existing != null) return existing;
    final week = isoWeekLabel(installedAt);
    _store.setString(_kInstallWeek, week);
    return week;
  }

  // ------------------------------------------------------------ open sheet

  /// Marks [facts] as the sheet on screen. Returns the visit token that
  /// [updateOpenSheet] and [closeSheet] need: a newer sheet's marker is
  /// never cleared by an older one closing late.
  int openSheet(LevelFacts facts) {
    final visit = DateTime.now().microsecondsSinceEpoch + _visitSeq++;
    _write(visit, facts);
    return visit;
  }

  /// The app is going to the background: refreshes the marker's moves and
  /// time, so a kill reports where the player was.
  void updateOpenSheet(int visit, LevelFacts facts) {
    if (_openVisit() != visit) return;
    _write(visit, facts);
  }

  /// The sheet ended normally (cleared, or left and reported).
  void closeSheet(int visit) {
    if (_openVisit() == visit) _store.remove(_kOpenSheet);
  }

  /// At launch, before any sheet opens: the sheet a previous run left open,
  /// which means the app was killed on it. Clears the marker.
  LevelFacts? takeStaleSheet() {
    final raw = _store.getString(_kOpenSheet);
    if (raw == null) return null;
    _store.remove(_kOpenSheet);
    try {
      return LevelFacts.fromJson((jsonDecode(raw) as Map).cast());
    } on Object {
      return null;
    }
  }

  void _write(int visit, LevelFacts facts) =>
      _store.setString(_kOpenSheet, jsonEncode({...facts.toJson(), 'visit': visit}));

  int? _openVisit() {
    final raw = _store.getString(_kOpenSheet);
    if (raw == null) return null;
    try {
      return ((jsonDecode(raw) as Map)['visit'] as num?)?.toInt();
    } on Object {
      return null;
    }
  }
}

/// At launch, once local progress is loaded: seeds the journey, reports a
/// sheet the OS killed last time, and sets the GA4 user properties.
void reportRetentionLaunch({
  required PlayerJourney journey,
  required RetentionEvents events,
  required DateTime installedAt,
  required int sheetsCleared,
  DateTime? firstClearAt,
}) {
  journey.seedIfNew(sheetsCleared: sheetsCleared);
  final stale = journey.takeStaleSheet();
  if (stale != null) {
    events.levelAbandoned(stale, reason: AbandonReason.backgroundKill);
    journey.sheetEnded(stale.sheetNumber);
  }
  // Installs from before InstallIdentity existed: their first clear is older.
  final first = firstClearAt != null && firstClearAt.isBefore(installedAt) ? firstClearAt : installedAt;
  events
    ..setInstallWeek(journey.ensureInstallWeek(first.toLocal()))
    ..setOnboardingDone(journey.onboardingDone);
  journey.onOnboardingDone = () => events.setOnboardingDone(true);
}

/// Minimal key-value storage behind [PlayerJourney].
abstract interface class JourneyStore {
  int? getInt(String key);
  String? getString(String key);
  void setInt(String key, int value);
  void setString(String key, String value);
  void remove(String key);
}

class MemoryJourneyStore implements JourneyStore {
  final values = <String, Object>{};

  @override
  int? getInt(String key) => values[key] as int?;
  @override
  String? getString(String key) => values[key] as String?;
  @override
  void setInt(String key, int value) => values[key] = value;
  @override
  void setString(String key, String value) => values[key] = value;
  @override
  void remove(String key) => values.remove(key);
}

/// SharedPreferences keeps an in-memory cache, so reads stay synchronous.
class PrefsJourneyStore implements JourneyStore {
  PrefsJourneyStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  int? getInt(String key) => _prefs.getInt(key);
  @override
  String? getString(String key) => _prefs.getString(key);
  @override
  void setInt(String key, int value) => unawaited(_prefs.setInt(key, value));
  @override
  void setString(String key, String value) => unawaited(_prefs.setString(key, value));
  @override
  void remove(String key) => unawaited(_prefs.remove(key));
}
