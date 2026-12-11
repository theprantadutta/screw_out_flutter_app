import 'app_version.dart';

/// What, if anything, to tell the player about the dashboard's release row.
enum UpdatePrompt {
  /// Say nothing this session.
  none,

  /// A dismissible notice (iOS only). "Later" snoozes it for
  /// [AppReleasePolicy.snooze].
  optional,

  /// A blocking sheet with no way past it: this build is below the
  /// dashboard's minimum supported version.
  required,
}

/// The rule for the dashboard's release row (`GET /app-release/{platform}`),
/// kept pure so it can be tested (Snake Classic's policy).
///
/// * **iOS**: the whole update prompt. The App Store has no in-app update
///   API, so the optional notice (below `latest_version`) and the forced
///   floor (below `minimum_supported_version`) both come from here.
/// * **Android** ([ignoreLatest]): only the forced floor. Routine updates
///   belong to Google Play's own flow (UpdatePolicy); reading
///   `latest_version` too would give players two offers for one release.
///
/// Every unknown resolves to [UpdatePrompt.none]: a version that won't
/// parse, a row that never arrived, a disabled row. None of those are a
/// reason to stand between a player and the game. The only path to
/// [UpdatePrompt.required] is an explicit, readable floor that the running
/// build is genuinely below.
abstract final class AppReleasePolicy {
  /// How long a declined optional notice is left alone (same as Android).
  static const snooze = Duration(hours: 24);

  static UpdatePrompt decide({
    required bool enabled,
    required String? currentVersion,
    required String? latestVersion,
    required String? minimumSupportedVersion,
    required Duration? sinceDeclined,
    bool ignoreLatest = false,
  }) {
    if (!enabled) return UpdatePrompt.none;

    // A build whose own version is unreadable is a packaging bug, not the
    // player's problem: never lock anyone out over it.
    final current = AppVersion.tryParse(currentVersion);
    if (current == null) return UpdatePrompt.none;

    final minimum = AppVersion.tryParse(minimumSupportedVersion);
    if (minimum != null && current < minimum) return UpdatePrompt.required;

    if (ignoreLatest) return UpdatePrompt.none;

    final latest = AppVersion.tryParse(latestVersion);
    if (latest == null || !(current < latest)) return UpdatePrompt.none;

    // Only the optional notice is snoozed; the floor returned above.
    if (sinceDeclined != null && !sinceDeclined.isNegative && sinceDeclined < snooze) return UpdatePrompt.none;

    return UpdatePrompt.optional;
  }
}
