/// Pure interstitial / app-open decisions (snake-classic's GameOverAdGate,
/// adapted). Unit-tested; AdService only feeds it facts.
abstract final class AdGate {
  /// Never before this many clears in an install, and never on the first
  /// [firstAdSheet] − 1 sheets (they teach the game).
  static const minClearsBeforeInterstitial = 15;
  static const firstAdSheet = 16;

  /// Never in the install's first session, however fast someone plays:
  /// day-0 players who get several calm rounds in come back far more.
  /// A session starts at a cold launch or a resume after [sessionGapMs].
  static const firstAdSession = 2;
  static const sessionGapMs = 30 * 60 * 1000;

  /// Show at most every Nth level completion…
  static const everyNCompletions = 6;

  /// …and never more often than this, whatever the pace of play.
  static const minGapMs = 6 * 60 * 1000;

  /// Gap between any two full-screen ads (interstitial or app-open).
  static const minFullScreenGapMs = 3 * 60 * 1000;

  /// Interstitial after a level-complete card is dismissed?
  static bool interstitial({
    required bool noAds,
    required bool adsEnabled,
    required bool loaded,
    required bool isDaily,
    required int levelId,
    required int clearsThisInstall,
    required int sessionNumber,
    required int completionsSinceLastAd,
    required int msSinceLastInterstitial,
    required int msSinceAnyFullScreenAd,
  }) =>
      interstitialDecision(
        noAds: noAds,
        adsEnabled: adsEnabled,
        loaded: loaded,
        isDaily: isDaily,
        levelId: levelId,
        clearsThisInstall: clearsThisInstall,
        sessionNumber: sessionNumber,
        completionsSinceLastAd: completionsSinceLastAd,
        msSinceLastInterstitial: msSinceLastInterstitial,
        msSinceAnyFullScreenAd: msSinceAnyFullScreenAd,
      ) ==
      InterstitialOutcome.shown;

  /// The same decision with its reason (GA4 `interstitial_decision`): the
  /// first rule that keeps the slot empty, checked in this order. Not
  /// loaded comes last, so it only counts ads every rule allowed.
  static InterstitialOutcome interstitialDecision({
    required bool noAds,
    required bool adsEnabled,
    required bool loaded,
    required bool isDaily,
    required int levelId,
    required int clearsThisInstall,
    required int sessionNumber,
    required int completionsSinceLastAd,
    required int msSinceLastInterstitial,
    required int msSinceAnyFullScreenAd,
  }) {
    if (noAds || !adsEnabled) return InterstitialOutcome.adsOff;
    if (isDaily) return InterstitialOutcome.daily;
    if (levelId < firstAdSheet || clearsThisInstall < minClearsBeforeInterstitial) {
      return InterstitialOutcome.tooFewClears;
    }
    if (sessionNumber < firstAdSession) return InterstitialOutcome.firstSession;
    if (completionsSinceLastAd + 1 < everyNCompletions) return InterstitialOutcome.cadence;
    if (msSinceLastInterstitial < minGapMs || msSinceAnyFullScreenAd < minFullScreenGapMs) {
      return InterstitialOutcome.gap;
    }
    if (!loaded) return InterstitialOutcome.notLoaded;
    return InterstitialOutcome.shown;
  }

  static const appOpenMinAwayMs = 30 * 60 * 1000;
  static const appOpenMinGapMs = 30 * 60 * 1000;

  /// A resume after this long away starts a new session.
  static bool startsNewSession({required int msAway}) => msAway >= sessionGapMs;

  /// App-open ad on resume?
  static bool appOpen({
    required bool noAds,
    required bool adsEnabled,
    required bool loaded,
    required bool coldStart,
    required bool suppressed,
    required int msAway,
    required int msSinceLastAppOpen,
    required int msSinceAnyFullScreenAd,
  }) {
    if (noAds || !adsEnabled || !loaded || coldStart || suppressed) return false;
    if (msAway < appOpenMinAwayMs) return false;
    if (msSinceLastAppOpen < appOpenMinGapMs) return false;
    if (msSinceAnyFullScreenAd < minFullScreenGapMs) return false;
    return true;
  }
}

/// Why an interstitial slot was or wasn't filled; [wire] is the GA4
/// `outcome` value.
enum InterstitialOutcome {
  shown('shown'),
  adsOff('ads_off'),
  daily('daily'),
  tooFewClears('too_few_clears'),
  firstSession('first_session'),
  cadence('cadence'),
  gap('gap'),
  notLoaded('not_loaded');

  const InterstitialOutcome(this.wire);
  final String wire;
}
