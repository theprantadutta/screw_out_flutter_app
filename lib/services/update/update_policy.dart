/// What to do about the Play Store's answer this session (Android).
enum UpdateFlow {
  /// Nothing this session.
  none,

  /// A download from an earlier session (an older build's flexible flow, or
  /// the fallback below) is waiting. Installed on Home at launch, before a
  /// sheet starts: Play restarts into the new version.
  installDownloaded,

  /// Play's blocking full-screen flow straight away, without asking first.
  /// Only for releases published as urgent (update priority >= 4).
  immediate,

  /// Our own "Update now / Later" sheet on Home. "Update now" runs Play's
  /// blocking flow (download with progress, then Play installs and restarts
  /// the app itself); "Later" snoozes. The default for a routine release.
  offer,

  /// Play downloads in the background and the update installs at the next
  /// launch (or from Home's update chip). Only a fallback for when Play
  /// will not run the blocking flow: players accepted background downloads
  /// and then never tapped Restart, so most stayed on the old build
  /// (Snake Classic, 2026-11).
  flexible,
}

/// Which flow to run, kept pure so it can be tested (Snake Classic's
/// policy). Google Play never installs an update without the player
/// accepting first; what we control is which flow and how often we ask.
///
/// A routine release is OFFERED: Play's blocking screen only appears once
/// the player chose "Update now", so it is consent rather than a wall in
/// front of someone who opened the game for one quick sheet. The emergency
/// path is the release's update priority (set when publishing through the
/// Play Developer API; a console upload is priority 0). The dashboard's
/// minimum supported version is handled by AppReleasePolicy, not here.
///
/// Cross-app write-up: D:\Desktop\self-improvements\Recommendations\
/// in-app-update-flow.md.
abstract final class UpdatePolicy {
  /// Priority at or above which a release is an emergency (Play: 0 to 5).
  static const immediatePriorityThreshold = 4;

  /// How long "Later" (or backing out of Play's screen) is left alone.
  static const snooze = Duration(hours: 24);

  static UpdateFlow decide({
    required bool updateAvailable,
    required int priority,
    required bool immediateAllowed,
    required bool flexibleAllowed,
    required Duration? sinceDeclined,
    bool downloaded = false,
  }) {
    if (downloaded) return UpdateFlow.installDownloaded;
    if (!updateAvailable) return UpdateFlow.none;

    // An emergency cuts through a snooze: the whole point of the priority
    // is that this release can't wait for a better moment.
    if (priority >= immediatePriorityThreshold && immediateAllowed) return UpdateFlow.immediate;

    if (sinceDeclined != null && !sinceDeclined.isNegative && sinceDeclined < snooze) return UpdateFlow.none;

    if (immediateAllowed) return UpdateFlow.offer;

    // Play sometimes allows only the background download (for example while
    // one is already running). Better than nothing.
    if (flexibleAllowed) return UpdateFlow.flexible;

    return UpdateFlow.none;
  }
}
