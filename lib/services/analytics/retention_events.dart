import '../ports.dart';

/// Typed Firebase Analytics (GA4) events: one method per event, so a call
/// site can't misspell a name or a param. Everything goes through the one
/// generic [AnalyticsPort.track] (snake-classic's retention_events.dart).
/// Every event, param and user property is listed in
/// docs/ANALYTICS_EVENTS.md; add new ones here and there.
///
/// GA4 limits, checked in debug builds: event names up to 40 characters,
/// up to 25 params, string values up to 100 characters. Booleans reach GA4
/// as 1 / 0 (FirebaseAnalyticsClient). Nothing personal is ever sent.
///
/// The level events keep the params backend telemetry reads (`level_id`,
/// `daily`, `moves`, `time_ms`, `resumed`), unchanged.
class RetentionEvents {
  RetentionEvents(this._track, [this._setUserProperty]);

  RetentionEvents.of(AnalyticsPort port) : this(port.track, port.setUserProperty);

  final void Function(String event, Map<String, Object?> params) _track;
  final void Function(String name, String? value)? _setUserProperty;

  static const maxNameLength = 40;
  static const maxParams = 25;
  static const maxStringLength = 100;

  void _send(String event, Map<String, Object?> params) {
    assert(event.length <= maxNameLength, 'GA4 event name too long: $event');
    assert(params.length <= maxParams, 'GA4 allows $maxParams params: $event');
    assert(
      params.values.every((v) => v is! String || v.length <= maxStringLength),
      'GA4 string param over $maxStringLength chars: $event',
    );
    _track(event, params);
  }

  // ------------------------------------------------------- level lifecycle

  /// A sheet is on screen (a fresh start, a replay or a resumed position).
  /// Every one ends in exactly one `level_completed` or `level_abandoned`.
  void levelStarted(LevelFacts f, {required bool resumed}) => _send('level_started', {
    'level_id': f.levelId,
    'resumed': resumed,
    'chapter': f.chapter,
    'is_daily': f.isDaily,
    'special': ?f.special,
    'sheet_number': f.sheetNumber,
    'onboarding': f.onboarding,
    'moves': f.moves,
    'duration_seconds': f.durationSeconds,
  });

  /// The sheet was cleared. [timeMs] and [mastered] are the original params.
  void levelCompleted(
    LevelFacts f, {
    required int timeMs,
    required bool mastered,
    required bool usedRescue,
    required bool resumed,
  }) => _send('level_completed', {
    'level_id': f.levelId,
    'daily': f.isDaily,
    'moves': f.moves,
    'time_ms': timeMs,
    'mastered': mastered,
    'chapter': f.chapter,
    'is_daily': f.isDaily,
    'special': ?f.special,
    'sheet_number': f.sheetNumber,
    'onboarding': f.onboarding,
    'duration_seconds': f.durationSeconds,
    'hints_used': f.hintsUsed,
    'undos': f.undos,
    'restarts': f.restarts,
    'used_rescue': usedRescue,
    'resumed': resumed,
  });

  /// The sheet was left unfinished. [reason]: [AbandonReason].
  void levelAbandoned(LevelFacts f, {required AbandonReason reason}) => _send('level_abandoned', {
    'reason': reason.wire,
    'level_id': f.levelId,
    'chapter': f.chapter,
    'is_daily': f.isDaily,
    'special': ?f.special,
    'sheet_number': f.sheetNumber,
    'onboarding': f.onboarding,
    'moves': f.moves,
    'duration_seconds': f.durationSeconds,
    'hints_used': f.hintsUsed,
    'undos': f.undos,
    'restarts': f.restarts,
  });

  /// The first screw tap of one of the player's first three sheets.
  /// [result]: `removed`, `blocked` or `tray_full`.
  void firstInput({
    required int levelId,
    required int sheetNumber,
    required double secondsSinceStart,
    required String result,
  }) => _send('first_input', {
    'level_id': levelId,
    'sheet_number': sheetNumber,
    'seconds_since_start': double.parse(secondsSinceStart.toStringAsFixed(1)),
    'result': result,
  });

  // ------------------------------------------- in-level events (unchanged)

  void levelRestarted(Map<String, Object?> level) => _send('level_restarted', level);

  void stuck(Map<String, Object?> level) => _send('stuck', level);

  void blockedTap(Map<String, Object?> level, {required String screw}) =>
      _send('blocked_tap', {...level, 'screw': screw});

  void undoUsed(Map<String, Object?> level) => _send('undo_used', level);

  void hintUsed(Map<String, Object?> level, {required int rewind}) =>
      _send('hint_used', {...level, 'rewind': rewind});

  /// [via]: `pro`, `ad` or `coins`.
  void rescueUsed(Map<String, Object?> level, {required String via}) =>
      _send('rescue_used', {...level, 'via': via});

  // -------------------------------------------------------------- tutorial

  void tutorialStarted() => _send('tutorial_started', const {});

  /// [reason]: null when the player made the first move, `skipped`, or
  /// `spotlight_unavailable`.
  void tutorialCompleted({String? reason}) => _send('tutorial_completed', {'reason': ?reason});

  // ------------------------------------------------------------------- ads

  /// Once per level-complete card dismissed, when an interstitial could be
  /// considered: what the slot did, or the rule that kept it empty.
  void interstitialDecision({required String outcome, required int levelId}) =>
      _send('interstitial_decision', {'outcome': outcome, 'level_id': levelId});

  /// One per ad format per app session (sent on the way to the
  /// background): load requests, fills, failures and the commonest error.
  void adLoadStats({
    required String format,
    required int requests,
    required int filled,
    required int failed,
    int? topErrorCode,
  }) => _send('ad_load_stats', {
    'format': format,
    'requests': requests,
    'filled': filled,
    'failed': failed,
    'top_error_code': ?topErrorCode,
  });

  // --------------------------------------------------------- notifications

  /// Notification permission funnel. [stage]: `soft_shown`,
  /// `soft_accepted`, `soft_declined`, `os_granted`, `os_denied`.
  void notificationPermission({required String stage, required String placement}) =>
      _send('notification_permission', {'stage': stage, 'placement': placement});

  /// A tapped notification. [pushType]: the payload's `type`.
  void pushOpened({required String pushType, required bool coldStart, int? ageMinutes}) =>
      _send('push_opened', {'push_type': pushType, 'cold_start': coldStart, 'age_minutes': ?ageMinutes});

  // --------------------------------------------------------------- economy

  void themeBoughtWithCoins({required String themeId, required int price}) =>
      _send('theme_bought_with_coins', {'theme_id': themeId, 'price': price});

  /// The player finished a daily sheet after missing a day or more:
  /// [previousStreak] is how long the streak that ended was.
  void streakBroken({required int previousStreak}) =>
      _send('streak_broken', {'previous_streak': previousStreak});

  /// The first-week gift. [stage]: `promised` (result card, day one) or
  /// `claimed` (Home).
  void welcomeGift({required String stage}) => _send('welcome_gift', {'stage': stage});

  /// The daily sheet's entry points. [stage]: `shown` or `opened`;
  /// [placement]: `home` (opened only) or `result_card`.
  void dailyEntry({required String stage, required String placement, required int streak}) =>
      _send('daily_entry', {'stage': stage, 'placement': placement, 'streak': streak});

  /// A lost streak could be saved ([stage] `offered`, once per visit) or was
  /// (`used`). [via]: `pro` or `coins`.
  void streakSaver({required String stage, required int streak, required String via}) =>
      _send('streak_saver', {'stage': stage, 'streak': streak, 'via': via});

  /// The archive of past dailies. [stage]: `opened` or `locked_tap`.
  void dailyArchive({required String stage}) => _send('daily_archive', {'stage': stage});

  /// The weekend job. [stage]: `opened` or `finished`; [sheets] done so far.
  void weekendJob({required String stage, required int sheets}) =>
      _send('weekend_job', {'stage': stage, 'sheets': sheets});

  /// The Pro screen opened from [source].
  void proViewed({required String source}) => _send('pro_viewed', {'source': source});

  /// The starter pack offer was on screen. Buying it shows up in the
  /// purchase events as `starter_pack`.
  void starterPackShown() => _send('starter_pack_shown', const {});

  // --------------------------------------------------------------- league

  /// The league screen loaded. [status]: `active`, `notJoined`, `settling`,
  /// `signedOut`, `offline` or `unsupported`; tier and place when known.
  void leagueViewed({required String status, int? tier, int? rank, int? groupSize}) =>
      _send('league_viewed', {'status': status, 'tier': ?tier, 'rank': ?rank, 'group_size': ?groupSize});

  /// A finished week's result is on screen. [outcome]: `promoted`, `stayed`
  /// or `relegated`; [tier] is the tier after it.
  void leagueResultShown({
    required String outcome,
    required int tier,
    required int rank,
    required int groupSize,
    required int prizeCoins,
  }) => _send('league_result_shown', {
    'outcome': outcome,
    'tier': tier,
    'rank': rank,
    'group_size': groupSize,
    'prize_coins': prizeCoins,
  });

  /// The result was collected; [prizeCoins] is what the server paid.
  void leagueResultCollected({required String outcome, required int prizeCoins}) =>
      _send('league_result_collected', {'outcome': outcome, 'prize_coins': prizeCoins});

  // --------------------------------------------------------------- updates

  /// Android update funnel (Play in-app updates plus the dashboard's
  /// minimum supported version). [result]: for `immediate_result`, Play's
  /// `success` / `userDeniedUpdate` / `inAppUpdateFailed`, or `error`; for
  /// `auto_completed`, `home`; for `required`, see [PlayUpdateStage.required].
  /// Never named `app_update`: Firebase reserves it and drops it silently.
  void playUpdate(PlayUpdateStage stage, {String? result}) =>
      _send('play_update', {'stage': stage.wire, 'result': ?result});

  /// iOS update prompts (the dashboard's release row; no in-app update API).
  void iosUpdate(IosUpdateStage stage) => _send('ios_update', {'stage': stage.wire});

  // ------------------------------------------------------- user properties

  /// ISO week of the install, e.g. `2026-W50`.
  void setInstallWeek(String week) => _setUserProperty?.call('install_week', week);

  /// `1` once the player's first three sheets are behind them.
  void setOnboardingDone(bool done) => _setUserProperty?.call('onboarding_done', done ? '1' : '0');

  /// `granted`, `denied` or `unknown` (never asked and not allowed).
  void setNotificationPermission(String state) => _setUserProperty?.call('notif_permission', state);

  /// Where the app was installed from, an `InstallSource` value.
  void setInstallSource(String source) => _setUserProperty?.call('install_source', source);
}

/// `play_update.stage`.
enum PlayUpdateStage {
  /// Our "Update now / Later" sheet is on screen.
  offered('offered'),

  /// "Update now" on that sheet.
  accepted('accepted'),

  /// "Later", the scrim or back on that sheet.
  snoozed('snoozed'),

  /// An urgent release (priority >= 4): Play's blocking flow without asking.
  urgent('urgent'),

  /// Play would only run the background download.
  flexibleFallback('flexible_fallback'),

  /// Play's blocking screen returned (`result` says how).
  immediateResult('immediate_result'),

  /// A finished background download installed on Home at launch.
  autoCompleted('auto_completed'),

  /// The dashboard's minimum supported version. `result`: `shown` (the
  /// blocking sheet is up), `play` (its button ran Play's blocking flow),
  /// `downloaded` (a waiting download was installed), `unavailable` (Play
  /// can't run it, the store listing opens instead), `error`.
  required('required');

  const PlayUpdateStage(this.wire);
  final String wire;
}

/// `ios_update.stage`.
enum IosUpdateStage {
  noticeShown('notice_shown'),
  noticeSnoozed('notice_snoozed'),
  noticeStore('notice_store'),
  requiredShown('required_shown'),
  requiredStore('required_store');

  const IosUpdateStage(this.wire);
  final String wire;
}

/// How a sheet was left unfinished. `quit_to_menu`: the player left the
/// sheet (back, exit, another route). `background_kill`: the app was killed
/// mid-sheet, found at the next launch.
enum AbandonReason {
  quitToMenu('quit_to_menu'),
  backgroundKill('background_kill');

  const AbandonReason(this.wire);
  final String wire;
}

/// What every level lifecycle event says about the sheet visit.
final class LevelFacts {
  const LevelFacts({
    required this.levelId,
    required this.chapter,
    required this.isDaily,
    this.special,
    required this.sheetNumber,
    required this.moves,
    required this.durationSeconds,
    this.hintsUsed = 0,
    this.undos = 0,
    this.restarts = 0,
  });

  final int levelId;
  final int chapter;
  final bool isDaily;

  /// `archive` or `weekend`; null for the campaign and today's daily.
  final String? special;

  /// Lifetime count of sheets started on this install; 1 = the first ever.
  final int sheetNumber;
  final int moves;
  final int durationSeconds;
  final int hintsUsed;
  final int undos;
  final int restarts;

  /// One of the player's first [onboardingSheets] sheets.
  bool get onboarding => isOnboardingSheet(sheetNumber);

  static const onboardingSheets = 3;
  static bool isOnboardingSheet(int sheetNumber) => sheetNumber >= 1 && sheetNumber <= onboardingSheets;

  Map<String, Object?> toJson() => {
    'level_id': levelId,
    'chapter': chapter,
    'is_daily': isDaily,
    'special': ?special,
    'sheet_number': sheetNumber,
    'moves': moves,
    'duration_seconds': durationSeconds,
    'hints_used': hintsUsed,
    'undos': undos,
    'restarts': restarts,
  };

  static LevelFacts? fromJson(Map<String, Object?> j) {
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    final id = (j['level_id'] as num?)?.toInt();
    if (id == null) return null;
    return LevelFacts(
      levelId: id,
      chapter: i('chapter'),
      isDaily: j['is_daily'] == true,
      special: j['special'] as String?,
      sheetNumber: i('sheet_number'),
      moves: i('moves'),
      durationSeconds: i('duration_seconds'),
      hintsUsed: i('hints_used'),
      undos: i('undos'),
      restarts: i('restarts'),
    );
  }
}

/// ISO-8601 week label (`2026-W50`) for [date].
String isoWeekLabel(DateTime date) {
  // UTC dates so DST never shifts the day arithmetic.
  final d = DateTime.utc(date.year, date.month, date.day);
  // The Thursday of this ISO week (Monday = 1) decides the ISO year.
  final thursday = d.add(Duration(days: DateTime.thursday - d.weekday));
  final dayOfYear = thursday.difference(DateTime.utc(thursday.year)).inDays;
  final week = dayOfYear ~/ 7 + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}
