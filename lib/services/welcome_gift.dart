import 'package:shared_preferences/shared_preferences.dart';

import '../presentation/bloc/game/game_host.dart';
import 'app_log.dart';
import 'progress_service.dart';

/// Coins waiting for a new player on any later day of their first week.
/// Promised once on the result card on day one, collected once from Home.
///
/// Day one is the day of the player's first clear, which syncs, so someone
/// restoring an old account on a new phone is not a new player.
abstract final class WelcomeGift {
  static const coins = 50;
  static const windowDays = 7;

  /// Sheets cleared before the promise: the player knows the game by then.
  static const minClears = 3;

  /// Synced unlocked item that marks the gift as collected.
  static const itemType = 'welcome_gift';
  static const itemId = '1';
  static const reason = 'welcome_gift';

  static const _shownKey = 'welcome_gift_shown';

  /// Calendar days since the first clear (0 = the same day); null before it.
  static int? dayOf(ProgressSnapshot p, DateTime at) {
    DateTime? first;
    for (final c in p.clears.values) {
      if (first == null || c.firstClearedAt.isBefore(first)) first = c.firstClearedAt;
    }
    if (first == null) return null;
    final a = first.toLocal();
    final b = at.toLocal();
    // UTC dates: a day with a clock change still counts as one day.
    return DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  }

  /// Can be collected at [at].
  static bool readyAt(ProgressSnapshot p, DateTime at) {
    if (p.welcomeGiftTaken) return false;
    final day = dayOf(p, at);
    return day != null && day >= 1 && day <= windowDays;
  }

  /// Whether the result card may promise it: a new campaign sheet on day
  /// one, from [minClears] sheets on. [progress] may or may not include the
  /// clear just made.
  static bool promiseOn({
    required LevelResult result,
    required LevelReward reward,
    required ProgressSnapshot progress,
    required DateTime today,
  }) =>
      !result.isDaily &&
      result.special == null &&
      reward.firstClear &&
      reward.chapterCompleted == null &&
      !progress.welcomeGiftTaken &&
      {...progress.clears.keys, result.level.id}.length >= minClears &&
      dayOf(progress, today) == 0;

  static Future<bool> promiseUnused() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_shownKey) != true;
    } on Object catch (e) {
      AppLog.warn('Welcome gift check failed: $e');
      return false; // never risk a second one
    }
  }

  static Future<void> markPromised() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_shownKey, true);
    } on Object catch (e) {
      AppLog.warn('Welcome gift mark failed: $e');
    }
  }
}
